extends CharacterBody2D
class_name EnemyBase
## 怪物基类：处理追踪、软分离防叠堆、减速/受击闪白、经验宝石合并与远距重定位

const XP_ORB_SCENE: PackedScene = preload("res://rogue/scenes/pickups/xp_orb.tscn")
const HEAL_APPLE_SCENE: PackedScene = preload("res://rogue/scenes/pickups/heal_apple.tscn")
const MAGNET_EMERALD_SCENE: PackedScene = preload("res://rogue/scenes/pickups/magnet_emerald.tscn")
const FREEZE_CLOCK_SCENE: PackedScene = preload("res://rogue/scenes/pickups/freeze_clock.tscn")
const TREASURE_CHEST_SCENE: PackedScene = preload("res://rogue/scenes/pickups/treasure_chest.tscn")
const MAX_XP_ORBS_ON_MAP: int = 130

signal died(enemy: EnemyBase, death_pos: Vector2, cause: String)

@export var max_hp: int = 22
@export var move_speed: float = 36.0
@export var contact_damage: int = 2
@export var xp_drop: int = 2
@export var hurt_sound: String = "zombie_hurt"
@export var death_sound: String = "zombie_death"
@export var is_elite: bool = false
@export var is_boss: bool = false
@export var drops_chest: bool = false
@export var burns_in_daylight: bool = false
@export var applies_poison: bool = false
@export var poison_duration: float = 4.0
@export var poison_damage: int = 1

var elite_kind: String = ""
var elite_diamond_reward: int = -1  # -1 表示随当前模式取标准2钻/快速1钻
var _sun_burn_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_tick_timer: float = 0.0
var _burn_tick_dmg: int = 4
var _elite_hp_fill: ColorRect = null

var hp: int = 22
var is_dead: bool = false
var _player: Node2D = null
var _walk_time: float = 0.0
var _knockback: Vector2 = Vector2.ZERO
var _flash_timer: float = 0.0
var _slow_timer: float = 0.0
var _slow_factor: float = 1.0
var _wander_bias: float = 0.0
var _was_frozen: bool = false
var _immune_notice_timer: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("enemy")
	hp = max_hp
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_wander_bias = randf_range(-0.22, 0.22)


func apply_wave_scaling(hp_mult: float) -> void:
	max_hp = maxi(1, roundi(float(max_hp) * hp_mult))
	hp = max_hp
	_refresh_dynamic_hp_bar()


func configure_variant(cfg: Dictionary) -> void:
	if cfg.has("sheet"):
		var tex := load(cfg["sheet"] as String) as Texture2D
		if tex != null and sprite != null:
			sprite.texture = tex
	if cfg.has("max_hp"):
		max_hp = int(cfg["max_hp"])
		hp = max_hp
	if cfg.has("move_speed"):
		move_speed = float(cfg["move_speed"])
	if cfg.has("contact_damage"):
		contact_damage = int(cfg["contact_damage"])
	if cfg.has("xp_drop"):
		xp_drop = int(cfg["xp_drop"])
	if cfg.has("burns_in_daylight"):
		burns_in_daylight = bool(cfg["burns_in_daylight"])
	if cfg.has("applies_poison"):
		applies_poison = bool(cfg["applies_poison"])
	if cfg.has("poison_duration"):
		poison_duration = float(cfg["poison_duration"])
	if cfg.has("poison_damage"):
		poison_damage = int(cfg["poison_damage"])
	if cfg.has("scale_mult"):
		var sm: float = float(cfg["scale_mult"])
		scale = Vector2(sm, sm)
	if cfg.has("is_elite"):
		is_elite = bool(cfg["is_elite"])
	if cfg.has("elite_kind"):
		elite_kind = str(cfg["elite_kind"])
	if cfg.has("drops_chest"):
		drops_chest = bool(cfg["drops_chest"])
	if cfg.has("elite_diamond_reward"):
		elite_diamond_reward = int(cfg["elite_diamond_reward"])
	if cfg.get("show_hp_bar", false):
		_ensure_dynamic_hp_bar()
	_refresh_dynamic_hp_bar()


func _ensure_dynamic_hp_bar() -> void:
	if _elite_hp_fill != null or has_node("EliteHpBar"):
		return
	var holder := Node2D.new()
	holder.name = "DynHpBar"
	holder.position = Vector2(-10.0, -18.0)
	add_child(holder)
	var bg := ColorRect.new()
	bg.size = Vector2(20.0, 3.0)
	bg.color = Color(0.12, 0.05, 0.05, 0.85)
	holder.add_child(bg)
	_elite_hp_fill = ColorRect.new()
	_elite_hp_fill.size = Vector2(20.0, 3.0)
	_elite_hp_fill.color = Color(0.95, 0.30, 0.85, 1.0)
	holder.add_child(_elite_hp_fill)


func _refresh_dynamic_hp_bar() -> void:
	if _elite_hp_fill != null and is_instance_valid(_elite_hp_fill):
		var ratio: float = clampf(float(hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)
		_elite_hp_fill.size.x = 20.0 * ratio


func _physics_process(delta: float) -> void:
	if is_dead or RogueState.is_game_over:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_restore_tint()

	if _immune_notice_timer > 0.0:
		_immune_notice_timer -= delta

	# 全屏冻结期间完全停止怪物移动、技能与动画
	var is_frozen: bool = RogueState.enemy_freeze_timer > 0.0
	if is_frozen != _was_frozen:
		_was_frozen = is_frozen
		_on_freeze_state_changed(is_frozen)
		if _flash_timer <= 0.0:
			_restore_tint()
	if is_frozen:
		velocity = Vector2.ZERO
		return

	# 远距离怪物（超出屏幕外过远且非精英）自动重定位到玩家前方环形视野外，维持尸潮密度
	var to_player: Vector2 = _player.global_position - global_position
	var dist_sq: float = to_player.length_squared()
	if not is_elite and not is_boss and dist_sq > 430.0 * 430.0:
		_reposition_near_player()
		return

	# 日光灼烧：正午时段仅对未进化、未戴头盔且非精英的普通僵尸/骷髅造成轻微燃烧
	if burns_in_daylight and not is_elite and not is_boss and RogueState.is_daylight():
		_sun_burn_timer += delta
		if _sun_burn_timer >= 1.6:
			_sun_burn_timer -= 1.6
			_apply_sun_burn(3)
			if is_dead:
				return
	else:
		_sun_burn_timer = 0.0

	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick_timer += delta
		if _burn_tick_timer >= 0.6:
			_burn_tick_timer -= 0.6
			_apply_fire_burn(_burn_tick_dmg)
			if is_dead:
				return
		if _burn_timer <= 0.0:
			_burn_tick_timer = 0.0
			if _flash_timer <= 0.0:
				_restore_tint()

	if _slow_timer > 0.0:
		_slow_timer -= delta
		if _slow_timer <= 0.0:
			_slow_factor = 1.0
			if _flash_timer <= 0.0:
				_restore_tint()

	_knockback = _knockback.move_toward(Vector2.ZERO, 260.0 * delta)
	var desired_vel: Vector2 = _compute_move_velocity(to_player, sqrt(dist_sq), delta)
	velocity = desired_vel * _slow_factor + _knockback
	move_and_slide()

	# 行走动画与朝向翻转
	if desired_vel.length_squared() > 4.0:
		_walk_time += delta * 9.0
		sprite.frame = int(_walk_time) % 4
		if absf(desired_vel.x) > 3.0:
			sprite.flip_h = desired_vel.x < 0.0
	else:
		sprite.frame = 0


func _compute_move_velocity(to_player: Vector2, _dist: float, _delta: float) -> Vector2:
	# 加上个体轻微角度偏置，避免所有怪物完全重合在一条线上
	var dir: Vector2 = to_player.normalized().rotated(_wander_bias)
	return dir * move_speed


func _reposition_near_player() -> void:
	var ang: float = randf() * TAU
	var pos: Vector2 = _player.global_position + Vector2.from_angle(ang) * randf_range(220.0, 260.0)
	var bnd: float = RogueState.ARENA_PLAYABLE_BOUND - 10.0
	global_position = Vector2(clampf(pos.x, -bnd, bnd), clampf(pos.y, -bnd, bnd))


func apply_slow(duration: float, factor: float) -> void:
	_slow_timer = maxf(_slow_timer, duration)
	_slow_factor = minf(_slow_factor, factor)
	if _flash_timer <= 0.0:
		sprite.modulate = Color(0.55, 1.0, 0.55, 1.0)


func _on_freeze_state_changed(_frozen: bool) -> void:
	pass


func apply_burn(duration: float = 3.0, tick_dmg: int = 4) -> void:
	if is_dead:
		return
	_burn_timer = maxf(_burn_timer, duration)
	_burn_tick_dmg = maxi(_burn_tick_dmg, tick_dmg)
	if _flash_timer <= 0.0:
		_restore_tint()


func _restore_tint() -> void:
	if RogueState.enemy_freeze_timer > 0.0:
		sprite.modulate = Color(0.55, 0.92, 1.45, 1.0)
	elif _burn_timer > 0.0:
		sprite.modulate = Color(1.32, 0.78, 0.45, 1.0)
	elif _slow_timer > 0.0:
		sprite.modulate = Color(0.55, 1.0, 0.55, 1.0)
	else:
		sprite.modulate = Color.WHITE


func is_immune_to(_dmg_kind: String) -> bool:
	return false


func _on_immune_hit(_dmg_kind: String) -> void:
	pass


func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO, text_color: Color = Color.WHITE, dmg_kind: String = "melee") -> bool:
	if is_dead:
		return false
	if is_immune_to(dmg_kind):
		_on_immune_hit(dmg_kind)
		return false
	var dealt: int = mini(hp, maxi(0, amount))
	hp -= amount
	RogueState.register_damage(dealt)
	_knockback += knockback * (0.15 if is_boss else (0.35 if is_elite else 1.0))
	_flash_timer = 0.12
	sprite.modulate = Color(1.8, 0.55, 0.55, 1.0)
	RogueState.spawn_floating_text.emit(global_position + Vector2(0, -10), str(amount), text_color)
	_on_damaged_hook()
	_refresh_dynamic_hp_bar()

	if hp <= 0:
		_die(0)
	else:
		RogueAudio.play(hurt_sound, -11.0, 1.0, 0.1)
	return true


func _apply_sun_burn(dmg: int) -> void:
	if is_dead:
		return
	hp -= dmg
	_flash_timer = 0.14
	sprite.modulate = Color(1.9, 0.68, 0.16, 1.0)
	RogueState.spawn_floating_text.emit(global_position + Vector2(0, -10), "-%d" % dmg, Color(1.0, 0.62, 0.18))
	_on_damaged_hook()
	_refresh_dynamic_hp_bar()
	if hp <= 0:
		_die(0, "sunlight")


func _apply_fire_burn(dmg: int) -> void:
	if is_dead:
		return
	var dealt: int = mini(hp, maxi(0, dmg))
	hp -= dmg
	RogueState.register_damage(dealt)
	_flash_timer = 0.14
	sprite.modulate = Color(1.9, 0.62, 0.14, 1.0)
	RogueState.spawn_floating_text.emit(global_position + Vector2(0, -10), str(dmg), Color(1.0, 0.52, 0.16))
	_on_damaged_hook()
	_refresh_dynamic_hp_bar()
	if hp <= 0:
		_die(0, "fire")


func _on_damaged_hook() -> void:
	pass


func _die(last_hit_dmg: int, cause: String = "killed") -> void:
	if is_dead:
		return
	is_dead = true
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	RogueAudio.play(death_sound, -9.0, 1.0, 0.1)
	RogueState.register_kill(last_hit_dmg)
	died.emit(self, global_position, cause)
	if is_elite and not is_boss and elite_diamond_reward != 0:
		var dia_reward: int = RogueState.get_elite_diamond_reward() if elite_diamond_reward < 0 else elite_diamond_reward
		if dia_reward > 0:
			RogueState.add_diamonds(dia_reward)
			RogueAudio.play("twinkle", -5.0, 1.15, 0.04)
			RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -18), "+%d 钻石" % dia_reward, Color(0.45, 0.96, 1.0), "res://assets/textures/items/diamond.png")
	call_deferred("_spawn_drops")
	queue_free()


func _spawn_drops() -> void:
	if not is_inside_tree():
		return
	var pickups := get_tree().get_first_node_in_group("pickups_container")
	if pickups == null:
		pickups = get_tree().current_scene
	if pickups == null:
		return

	# 若场上经验球超过上限，把经验合并进未拾取的已有经验球以保流畅帧率
	var existing_orbs: Array[Node] = []
	for cand in get_tree().get_nodes_in_group("xp_orb"):
		if is_instance_valid(cand) and cand.get("_collected") != true:
			existing_orbs.append(cand)
	if existing_orbs.size() >= MAX_XP_ORBS_ON_MAP:
		var donor := existing_orbs[randi() % existing_orbs.size()]
		if donor.has_method("setup"):
			donor.setup(int(donor.get("xp_value")) + xp_drop)
	else:
		var orb: Area2D = XP_ORB_SCENE.instantiate()
		orb.global_position = global_position + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0))
		pickups.add_child(orb)
		orb.setup(xp_drop)

	# 宝箱精英必掉宝箱；普通怪按稀有概率掉落冰冻怀表(0.25%) < 绿宝石(0.5%) < 金苹果(1.6%)
	if drops_chest:
		var chest: Area2D = TREASURE_CHEST_SCENE.instantiate()
		chest.global_position = global_position
		pickups.add_child(chest)
		return

	var freeze_chance: float = 0.0025  # 0.25%，低于绿宝石 0.5%
	var magnet_chance: float = 0.005
	var heal_chance: float = 0.016
	var r: float = randf()
	if r < freeze_chance:
		var clock_item: Area2D = FREEZE_CLOCK_SCENE.instantiate()
		clock_item.global_position = global_position + Vector2(6, 0)
		pickups.add_child(clock_item)
	elif r < freeze_chance + magnet_chance:
		var emerald: Area2D = MAGNET_EMERALD_SCENE.instantiate()
		emerald.global_position = global_position + Vector2(5, 0)
		pickups.add_child(emerald)
	elif r < freeze_chance + magnet_chance + heal_chance:
		var apple: Area2D = HEAL_APPLE_SCENE.instantiate()
		apple.global_position = global_position + Vector2(-5, 0)
		pickups.add_child(apple)
