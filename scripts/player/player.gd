extends CharacterBody2D
class_name Player
## 玩家控制器：顶视移动、交互、近战、使用物品

const SPEED := 80.0              # 5 m/s（16 px = 1 m）
const VENT_SPEED := 48.0         # 3 m/s
const MELEE_COOLDOWN := 0.42
const ATTACK_ACTIVE := 0.12

# 输入映射兜底（防止工程配置被编辑器写坏后无法操作）
const DEFAULT_ACTIONS := {
	"move_up": [{"key": KEY_W}, {"key": KEY_UP}],
	"move_down": [{"key": KEY_S}, {"key": KEY_DOWN}],
	"move_left": [{"key": KEY_A}, {"key": KEY_LEFT}],
	"move_right": [{"key": KEY_D}, {"key": KEY_RIGHT}],
	"interact": [{"key": KEY_E}],
	"attack": [{"key": KEY_J}, {"mouse": MOUSE_BUTTON_LEFT}],
	"use_1": [{"key": KEY_1}],
	"use_2": [{"key": KEY_2}],
	"use_3": [{"key": KEY_3}],
	"use_4": [{"key": KEY_4}],
	"use_5": [{"key": KEY_5}],
	"use_6": [{"key": KEY_6}],
	"use_7": [{"key": KEY_7}],
	"use_8": [{"key": KEY_8}],
	"use_9": [{"key": KEY_9}],
	"pause": [{"key": KEY_ESCAPE}],
	"inventory": [{"key": KEY_TAB}, {"key": KEY_I}],
	"flashlight": [{"key": KEY_F}],
	"drop": [{"key": KEY_Q}],
}

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _shadow: Sprite2D = $Shadow
@onready var _interact_area: Area2D = $InteractArea
@onready var _attack_area: Area2D = $AttackArea
@onready var _camera: Camera2D = $Camera2D

var facing := 1
var aim_dir := Vector2.RIGHT
var in_vent := false

var _anim_time := 0.0
var _melee_cooldown := 0.0
var _attacking := false
var _nearby: Array[Node] = []
var _current_target: Node = null
var _shake := 0.0


func _ready() -> void:
	add_to_group("player")
	_ensure_actions()
	_shadow.texture = ShadowHelper.ellipse(30, 14, 0.38)
	_attack_area.monitoring = false
	_attack_area.body_entered.connect(_on_attack_body_entered)
	_interact_area.area_entered.connect(_on_interact_area_entered)
	_interact_area.area_exited.connect(_on_interact_area_exited)
	EventBus.player_respawned.connect(_on_respawned)
	EventBus.player_damaged.connect(_on_player_damaged)

func _physics_process(delta: float) -> void:
	_update_shake(delta)
	if GameState.dead:
		velocity = Vector2.ZERO
		return
	_melee_cooldown = maxf(_melee_cooldown - delta, 0.0)

	_move(delta)
	_update_target()
	_handle_actions()


func _move(delta: float) -> void:
	var game := get_tree().get_first_node_in_group("game_controller")
	if game != null and game.has_method("is_vent_at"):
		in_vent = game.is_vent_at(global_position)
	if GameState.stun_time > 0.0:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# 摇杆灵敏度可能 >1，必须限长，否则手指到底时人物会超速
	var joy := Settings.get_joystick_vector().limit_length(1.0)
	if joy.length() > 0.08:
		input_dir = joy
	var speed := (VENT_SPEED if in_vent else SPEED) * GameState.speed_multiplier
	velocity = input_dir * speed
	move_and_slide()

	if input_dir != Vector2.ZERO:
		aim_dir = input_dir.normalized()
		if not is_zero_approx(input_dir.x):
			facing = 1 if input_dir.x > 0.0 else -1
	else:
		# 静止时朝向鼠标，玩家可以用鼠标“注视”173/096，避免站着无法表达视线
		var mouse_dir := get_global_mouse_position() - global_position
		if mouse_dir.length() > 8.0:
			aim_dir = mouse_dir.normalized()
			facing = 1 if aim_dir.x >= 0.0 else -1
	_sprite.flip_h = facing < 0
	_update_walk_anim(input_dir, delta)


func _update_shake(delta: float) -> void:
	var shake := Vector2.ZERO
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		var amp := 3.0 * (_shake / 0.25)
		shake = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
	# 鼠标灵敏度 = 镜头随准星前探的距离（0.4~2.0）
	var look := Vector2.ZERO
	var sens := Settings.mouse_sensitivity
	if sens > 1.001 and not Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mouse_dir := get_global_mouse_position() - global_position
		look = (mouse_dir * 0.16 * (sens - 1.0)).limit_length(56.0)
	_camera.offset = shake + look


func _on_player_damaged(_amount: float, _cause: String) -> void:
	_shake = maxf(_shake, 0.25)


func _update_walk_anim(input_dir: Vector2, delta: float) -> void:
	if input_dir == Vector2.ZERO:
		_anim_time = 0.0
		_sprite.frame = 0
		return
	_anim_time += delta
	_sprite.frame = int(_anim_time / 0.12) % _sprite.hframes


func _update_target() -> void:
	# 直接用当前重叠区域，避免缓存列表残留已离开的目标
	var best: Node = null
	var best_dist := INF
	for area in _interact_area.get_overlapping_areas():
		if not area.has_method("interact_prompt"):
			continue
		var dist := global_position.distance_squared_to(area.global_position)
		if dist < best_dist:
			best_dist = dist
			best = area
	_current_target = best
	if best != null:
		EventBus.emit_prompt(str(best.interact_prompt(self)))
	else:
		EventBus.emit_prompt("")


func _handle_actions() -> void:
	if Input.is_action_just_pressed("interact") and _current_target != null:
		_current_target.interact(self)
	if Input.is_action_just_pressed("attack") and _melee_cooldown <= 0.0:
		_attack()
	for i in GameState.hotbar_capacity():
		if Input.is_action_just_pressed("use_%d" % (i + 1)):
			_use_slot(i)
	if Input.is_action_just_pressed("drop"):
		_drop_first_item()


func _drop_first_item() -> void:
	# Q：丢弃物品栏第一个非空格；物品栏空时丢背包第一个非空格
	var item_id := ""
	for i in GameState.hotbar_capacity():
		var id := GameState.hotbar_item(i)
		if id != "":
			item_id = id
			break
	if item_id == "":
		for i in GameState.BACKPACK_SIZE:
			var id := GameState.backpack_item(i)
			if id != "":
				item_id = id
				break
	if item_id == "":
		EventBus.emit_toast("没有可丢弃的物品")
		return
	var def := GameState.item_definition(item_id)
	GameState.drop_item(item_id, 1)
	EventBus.emit_toast("丢弃了：" + str(def.get("name", item_id)))


func _attack() -> void:
	_melee_cooldown = MELEE_COOLDOWN
	_attacking = true
	_attack_area.position = aim_dir * 16.0
	_attack_area.rotation = aim_dir.angle()
	_attack_area.monitoring = true
	AudioManager.play("sweep", -8, randf_range(0.9, 1.1))
	_spawn_slash_fx()
	await get_tree().create_timer(ATTACK_ACTIVE).timeout
	_attacking = false
	_attack_area.monitoring = false


func _spawn_slash_fx() -> void:
	var fx := Sprite2D.new()
	fx.texture = load("res://assets/textures/items/wooden_sword.png")
	fx.scale = Vector2(1.1, 1.1)
	fx.position = aim_dir * 16.0
	fx.rotation = aim_dir.angle() + PI * 0.5
	fx.flip_h = facing < 0
	add_child(fx)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(fx, "rotation", fx.rotation + 1.2 * facing, 0.15)
	tween.tween_property(fx, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(fx.queue_free)


func _on_attack_body_entered(body: Node2D) -> void:
	if not _attacking:
		return
	if body.has_method("take_damage"):
		body.take_damage(GameState.MELEE_DAMAGE * GameState.damage_multiplier, "melee", aim_dir)


func _on_interact_area_entered(area: Area2D) -> void:
	if area.has_method("interact_prompt"):
		_nearby.append(area)


func _on_interact_area_exited(area: Area2D) -> void:
	if area.has_method("interact_prompt"):
		_nearby.erase(area)


func _use_slot(slot: int) -> void:
	if slot < 0 or slot >= GameState.hotbar_capacity():
		return
	var item_id := GameState.hotbar_item(slot)
	if item_id == "":
		return
	var result := ItemUse.use(item_id, self)
	EventBus.item_used.emit(item_id, result.get("ok", false), str(result.get("message", "")))
	if not bool(result.get("ok", false)):
		EventBus.emit_toast(str(result.get("message", "无法使用")))


func take_damage(amount: float, _kind: String, _dir: Vector2) -> void:
	GameState.damage(amount, "攻击")


func _on_respawned() -> void:
	visible = true


func _ensure_actions() -> void:
	for action: String in DEFAULT_ACTIONS:
		if _action_usable(action):
			continue
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for entry: Dictionary in DEFAULT_ACTIONS[action]:
			if entry.has("key"):
				var key_event := InputEventKey.new()
				key_event.physical_keycode = int(entry["key"])
				key_event.device = -1
				InputMap.action_add_event(action, key_event)
			elif entry.has("mouse"):
				var mouse_event := InputEventMouseButton.new()
				mouse_event.button_index = int(entry["mouse"])
				mouse_event.device = -1
				InputMap.action_add_event(action, mouse_event)


func _action_usable(action: String) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.device == -1 and event.physical_keycode != KEY_NONE:
			return true
	return false
