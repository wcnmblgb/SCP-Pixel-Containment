extends CharacterBody2D
class_name Entity
## 实体基类：生命、受击反馈、击退、眩晕/束缚、默认追击与接触伤害

const DAMAGE_NUMBER_SCENE := preload("res://scenes/effects/damage_number.tscn")

# 用现有方块小人素材拼出 SCP 实体外观（后续可替换为专属像素图）
const VISUALS := {
	"scp_173": {"sheet": "res://assets/textures/entities/zombie_sheet.png", "tint": "#C8C8C8", "scale": 1.15},
	"scp_096": {"sheet": "res://assets/textures/entities/skeleton_sheet.png", "tint": "#F2F0E8", "scale": 1.3},
	"scp_106": {"sheet": "res://assets/textures/entities/enderman_sheet.png", "tint": "#4A3050", "scale": 1.2},
	"scp_049": {"sheet": "res://assets/textures/entities/witch_sheet.png", "tint": "#1E1E24", "scale": 1.2},
	"scp_939": {"sheet": "res://assets/textures/entities/cave_spider_sheet.png", "tint": "#C04040", "scale": 1.3},
	"mtf": {"sheet": "res://assets/textures/entities/skeleton_iron_sheet.png", "tint": "#3A3A46", "scale": 1.2},
	"scp_131": {"sheet": "res://assets/textures/entities/scp131_sheet.png", "tint": "#F0FFFF", "scale": 1.15},
	"scp_049_2": {"sheet": "res://assets/textures/entities/zombie_sheet.png", "tint": "#80C080", "scale": 1.1},
	"flesh_beast": {"sheet": "res://assets/textures/entities/zombie_sheet.png", "tint": "#C03030", "scale": 1.3},
	"scp_682": {"sheet": "res://assets/textures/entities/iron_golem_sheet.png", "tint": "#5A7A3A", "scale": 1.45},
	"scp_457": {"sheet": "res://assets/textures/entities/witch_sheet.png", "tint": "#FF8A2A", "scale": 1.3},
	"scp_966": {"sheet": "res://assets/textures/entities/alex_sheet.png", "tint": "#C8D0E8", "scale": 1.2},
	"scp_035": {"sheet": "res://assets/textures/entities/steve_sheet.png", "tint": "#F2F0F5", "scale": 1.25},
	"scp_008": {"sheet": "res://assets/textures/entities/zombie_leather_sheet.png", "tint": "#7AC04A", "scale": 1.15},
	"scp_999": {"sheet": "res://assets/textures/entities/xp_orb_sheet.png", "tint": "#FFA8D0", "scale": 1.3},
	"skeleton_archer": {"sheet": "res://assets/textures/entities/skeleton_sheet.png", "tint": "#D8D8D8", "scale": 1.1},
}

var entity_id := ""
var display_name := ""
var grade := "C"
var threat := ""
var max_hp := 10.0
var hp := 10.0
var unkillable := false
var base_speed := 40.0
var melee_damage := 10.0
var containment_kill := 5.0
var rare_drop := ""

var stunned := 0.0
var bound := 0.0
var _knockback := Vector2.ZERO
var _anim_time := 0.0
var _facing := 1
var _touch_cd := 0.0
var _base_scale := Vector2.ONE

# --- Boss 战（收容失效）---
var is_boss := false
var boss_key := ""              # 收容舱 id（c1..c5）
var boss_behavior := "chase"    # chase/dash/rage/corrode/plague/lure/regen/burn/stealth/possess/swarm
var boss_data: Dictionary = {}
var _dash_time := 0.0
var _dash_cd := 1.6
var _dash_dir := Vector2.RIGHT
var _mob_cd := 6.0
var _aura_cd := 0.0
var _stealth_t := 0.0
# 灼烧光环（burn 行为）：数值可由收容舱配置的 aura_damage / aura_interval / aura_radius 覆盖
var aura_damage := 3.0
var aura_interval := 2.6
var aura_radius := 32.0
# Boss 行为参数（收容舱配置可用同名字段覆盖）
var regen_ratio := 0.005        # regen：每秒回复最大生命比例（原 1.2% 太肉）
var rage_boost := 0.25          # rage：残血时最多加速 25%（原 95% 追着跑不掉）
var summon_interval := 11.0     # plague/possess/swarm：召小怪间隔
var summon_count := 1
var contact_interval := 1.6     # 接触攻击间隔秒数（原 1.0 秒一次，贴脸硬打必死）
var dash_mult := 2.0            # dash（SCP-173）：冲刺速度倍率（原 3.4，再削到 2.0）
var dash_interval := 3.2        # dash：冲刺冷却
var dash_time := 0.26           # dash：冲刺持续秒数
var dash_walk_ratio := 0.35     # dash：平时移速倍率

# --- 灾厄式招式循环（Boss 专用）---
const BOSS_PROJECTILE := preload("res://scripts/enemies/boss_projectile.gd")
var _pattern_index: int = 0
var _pattern_timer: float = 4.5
var _pattern_telegraph: float = 0.0    # 冲刺前摇倒计时
var _pattern_charge: float = 0.0       # 冲刺持续倒计时
var _pattern_recover: float = 0.0      # 冲刺后硬直
var _pattern_charge_dir: Vector2 = Vector2.RIGHT
var _pattern_telegraph_dir: Vector2 = Vector2.RIGHT
var _pattern_active: bool = false      # 招式进行中（冲刺/硬直时暂停常规行为）
var _summon_count_override: int = -1   # 招式召唤数量（默认用 summon_count）

@onready var sprite: Sprite2D = $Sprite2D
@onready var shadow: Sprite2D = $Shadow


func setup(id: String, def: Dictionary) -> void:
	entity_id = id
	display_name = str(def.get("name", id))
	grade = str(def.get("grade", "C"))
	threat = str(def.get("threat", "C"))
	max_hp = float(def.get("hp", 10))
	hp = max_hp
	unkillable = bool(def.get("unkillable", false))
	base_speed = float(def.get("speed", 40.0))
	melee_damage = float(def.get("melee", 10.0))
	containment_kill = float(def.get("containment_kill", 5.0))
	rare_drop = str(def.get("rare_drop", ""))
	_apply_visual()


func _ready() -> void:
	add_to_group("entity")
	shadow.texture = ShadowHelper.ellipse(30, 14, 0.38)


func _apply_visual() -> void:
	var visual: Dictionary = VISUALS.get(entity_id, {})
	if visual.is_empty():
		return
	var sheet := str(visual.get("sheet", ""))
	if sheet != "" and ResourceLoader.exists(sheet):
		sprite.texture = load(sheet) as Texture2D
	sprite.modulate = Color(str(visual.get("tint", "#ffffff")))
	var s := float(visual.get("scale", 1.0))
	sprite.scale = Vector2(s, s)
	_base_scale = sprite.scale


func _physics_process(delta: float) -> void:
	_anim_time += delta
	_touch_cd = maxf(_touch_cd - delta, 0.0)

	if bound > 0.0:
		bound = maxf(bound - delta, 0.0)
		velocity = Vector2.ZERO
		move_and_slide()
		sprite.modulate.a = 0.55
		return
	if not (is_boss and boss_behavior == "stealth") and _pattern_telegraph <= 0.0:
		sprite.modulate.a = 1.0

	if stunned > 0.0:
		stunned = maxf(stunned - delta, 0.0)
		_apply_knockback(delta)
		return

	_behavior(delta)
	_animate()


func _behavior(delta: float) -> void:
	if is_boss:
		_boss_behavior(delta)
		return
	var target := _get_player()
	if target == null:
		_apply_knockback(delta)
		return
	var dir := (target.global_position - global_position).normalized()
	velocity = dir * base_speed + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 480.0 * delta)
	move_and_slide()
	_try_contact_damage(target)


func make_boss(data: Dictionary) -> void:
	## 收容失效后的 Boss 形态：可击杀、体型放大、按行为模式行动
	is_boss = true
	boss_data = data
	boss_key = str(data.get("id", ""))
	boss_behavior = str(data.get("behavior", "chase"))
	unkillable = false
	display_name = str(data.get("name", display_name))
	max_hp = float(data.get("hp", maxi(int(max_hp), 200)))
	hp = max_hp
	base_speed = float(data.get("speed", base_speed))
	melee_damage = float(data.get("melee", melee_damage))
	aura_damage = float(data.get("aura_damage", 3.0))
	aura_interval = float(data.get("aura_interval", 2.6))
	aura_radius = float(data.get("aura_radius", 32.0))
	regen_ratio = float(data.get("regen_ratio", 0.005))
	rage_boost = float(data.get("rage_boost", 0.25))
	summon_count = int(data.get("summon_count", 2 if boss_behavior == "swarm" else 1))
	summon_interval = float(data.get("summon_interval", 9.0 if boss_behavior == "swarm" else 11.0))
	contact_interval = float(data.get("contact_interval", 1.6))
	dash_mult = float(data.get("dash_mult", 2.0))
	dash_interval = float(data.get("dash_interval", 3.2))
	dash_time = float(data.get("dash_time", 0.26))
	dash_walk_ratio = float(data.get("dash_walk_ratio", 0.35))
	containment_kill = 0.0
	sprite.scale = _base_scale * 1.35
	_base_scale = sprite.scale
	z_index = 2
	if boss_behavior == "stealth":
		sprite.modulate.a = 0.5
	if boss_behavior == "burn":
		# 生成后先给玩家一个接近的缓冲，不落地就立刻挨灼烧
		_aura_cd = aura_interval
	if boss_behavior in ["plague", "possess", "swarm"]:
		# 生成后先等一个召唤周期，给玩家开场输出窗口
		_mob_cd = summon_interval
	# 灾厄招式循环：随机初始相位，避免多个 Boss 同时放招；开场给 4~6 秒输出窗口
	_pattern_index = randi() % 3
	_pattern_timer = randf_range(4.0, 6.0)
	_pattern_telegraph = 0.0
	_pattern_charge = 0.0
	_pattern_recover = 0.0
	queue_redraw()
	EventBus.breach_hp_changed.emit(GameState.current_region, boss_key, hp, max_hp)


func _boss_behavior(delta: float) -> void:
	var target := _get_player()
	if target == null:
		_apply_knockback(delta)
		return
	var to_player := target.global_position - global_position
	var dir := to_player.normalized()
	var speed := base_speed
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_mob_cd = maxf(_mob_cd - delta, 0.0)
	_aura_cd = maxf(_aura_cd - delta, 0.0)
	_stealth_t += delta

	# 灾厄式招式循环：冲刺前摇 / 冲刺 / 硬直期间接管移动，其余时间正常放招
	if _tick_pattern_state(delta, target, dir):
		_knockback = _knockback.move_toward(Vector2.ZERO, 480.0 * delta)
		move_and_slide()
		_try_contact_damage(target)
		return
	_tick_pattern_schedule(delta, dir)

	match boss_behavior:
		"dash":
			if _dash_time > 0.0:
				_dash_time -= delta
				velocity = _dash_dir * base_speed * dash_mult + _knockback
			else:
				velocity = dir * base_speed * dash_walk_ratio + _knockback
				if _dash_cd <= 0.0:
					_dash_cd = dash_interval
					_dash_time = dash_time
					_dash_dir = dir
					AudioManager.play("bow", -12, 1.4)
		"rage":
			var missing := 1.0 - clampf(hp / max_hp, 0.0, 1.0)
			speed = base_speed * (1.0 + missing * rage_boost)
			velocity = dir * speed + _knockback
		"stealth":
			var phase := sin(_stealth_t * 2.2)
			sprite.modulate.a = 0.28 if phase < 0.0 else 0.85
			speed = base_speed * (1.35 if phase < 0.0 else 0.75)
			velocity = dir * speed + _knockback
		"corrode":
			velocity = dir * speed + _knockback
			if global_position.distance_to(target.global_position) < 32.0:
				GameState.slow_time = maxf(GameState.slow_time, 1.2)
				GameState.slow_ratio = 0.75
		"regen":
			hp = minf(hp + max_hp * regen_ratio * delta, max_hp)
			queue_redraw()
			velocity = dir * speed + _knockback
		"burn":
			velocity = dir * speed + _knockback
			# 周期灼烧脉冲：范围比近战距离短，玩家贴脸输出会吃到、拉远可躲
			if _aura_cd <= 0.0 and global_position.distance_to(target.global_position) < aura_radius:
				_aura_cd = aura_interval
				GameState.damage(aura_damage, "灼烧")
				_spawn_aura()
		"plague", "possess", "swarm":
			velocity = dir * speed + _knockback
			if _mob_cd <= 0.0:
				_mob_cd = summon_interval
				_spawn_minions(summon_count)
		"lure":
			# 忽快忽慢地逼近，制造“模仿声音”的压迫感
			speed = base_speed * (1.5 if fmod(_stealth_t, 3.0) < 0.8 else 0.55)
			velocity = dir * speed + _knockback
		_:
			velocity = dir * speed + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 480.0 * delta)
	move_and_slide()
	_try_contact_damage(target)


## 招式进行中（前摇/冲刺/硬直）返回 true 并接管移动
func _tick_pattern_state(delta: float, target: Node2D, dir: Vector2) -> bool:
	if _pattern_telegraph > 0.0:
		_pattern_telegraph -= delta
		# 前摇：锁定玩家方向、原地蓄力闪烁
		_pattern_telegraph_dir = dir
		sprite.modulate.a = 0.45 + 0.35 * absf(sin(_anim_time * 22.0))
		queue_redraw()
		if _pattern_telegraph <= 0.0:
			_pattern_charge_dir = _pattern_telegraph_dir
			_pattern_charge = 0.30
			_pattern_recover = 0.7
			_restore_tint()
			AudioManager.play("bow", -12, 1.4)
		velocity = Vector2.ZERO
		return true
	if _pattern_charge > 0.0:
		_pattern_charge -= delta
		velocity = _pattern_charge_dir * base_speed * 2.6 + _knockback
		return true
	if _pattern_recover > 0.0:
		_pattern_recover -= delta
		velocity = Vector2.ZERO
		return true
	return false


## 招式调度：按序列循环释放 冲刺 / 环形弹幕 / 召唤
func _tick_pattern_schedule(delta: float, dir: Vector2) -> void:
	_pattern_timer -= delta
	if _pattern_timer > 0.0:
		return
	var kind: int = _pattern_index % 3
	_pattern_index += 1
	match kind:
		0:
			# 预警冲刺：前摇 0.6s
			_pattern_telegraph = 0.6
			_pattern_timer = 5.0
			EventBus.emit_toast("%s 正在蓄力突进！" % display_name)
		1:
			# 环形弹幕
			_pattern_ring_barrage()
			_pattern_timer = 4.5
		2:
			# 召唤小怪（复用已有召唤逻辑）
			_spawn_minions(summon_count)
			_pattern_timer = 5.5


func _pattern_ring_barrage() -> void:
	var count: int = 12
	var base_angle: float = randf() * TAU
	var dmg: float = maxf(2.0, melee_damage * 0.35)
	var tint := Color(0.95, 0.35, 0.45) if boss_behavior != "burn" else Color(1.0, 0.6, 0.2)
	for i in range(count):
		var proj: Area2D = BOSS_PROJECTILE.new() as Area2D
		var shoot_dir: Vector2 = Vector2.from_angle(base_angle + TAU * float(i) / float(count))
		proj.global_position = global_position + shoot_dir * 16.0
		get_parent().add_child(proj)
		proj.setup(shoot_dir, dmg, 118.0, tint)
	AudioManager.play("bow", -10, 1.2)
	_spawn_aura()  # 复用光环特效作为释放反馈


func _spawn_minions(count: int) -> void:
	var game := get_tree().get_first_node_in_group("game_controller")
	if game == null or not game.has_method("spawn_entity_at"):
		return
	for i in count:
		var offset := Vector2(randf_range(-26, 26), randf_range(-18, 18))
		game.spawn_entity_at("scp_049_2", global_position + offset)
	AudioManager.play("zombie_hurt", -14, 0.8)


func _spawn_aura() -> void:
	var fx := Sprite2D.new()
	fx.texture = load("res://assets/textures/particles/soul_flame_sheet.png") if ResourceLoader.exists("res://assets/textures/particles/soul_flame_sheet.png") else null
	fx.modulate = Color(1.0, 0.55, 0.15, 0.85)
	fx.hframes = 4
	fx.position = Vector2.ZERO
	add_child(fx)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(fx, "scale", Vector2(2.2, 2.2), 0.5)
	tween.tween_property(fx, "modulate:a", 0.0, 0.5)
	tween.chain().tween_callback(fx.queue_free)


func _apply_knockback(delta: float) -> void:
	velocity = _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 480.0 * delta)
	move_and_slide()


func _draw() -> void:
	# 头顶血条：受伤后才显示，让玩家打怪时能直接看到掉血
	if max_hp <= 0.0 or hp >= max_hp or hp <= 0.0:
		return
	var width := 30.0
	var height := 4.0
	var top := -24.0
	draw_rect(Rect2(-width * 0.5, top, width, height), Color(0.05, 0.05, 0.07, 0.85))
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	var fill := Color("#F2545B") if ratio < 0.35 else Color("#F2C14E") if ratio < 0.7 else Color("#5BD463")
	draw_rect(Rect2(-width * 0.5 + 1.0, top + 1.0, (width - 2.0) * ratio, height - 2.0), fill)


func _attack_feedback() -> void:
	# 攻击玩家时弹一下，给出明确的攻击动作反馈
	if sprite == null:
		return
	var tween := create_tween()
	tween.tween_property(sprite, "scale", _base_scale * 1.25, 0.06)
	tween.tween_property(sprite, "scale", _base_scale, 0.14)


func _try_contact_damage(target: Node2D) -> void:
	if _touch_cd > 0.0 or melee_damage <= 0.0:
		return
	if global_position.distance_to(target.global_position) > 22.0:
		return
	_touch_cd = contact_interval
	_attack_feedback()
	GameState.damage(melee_damage, display_name)
	AudioManager.play("hurt", -8)


func _get_player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _animate() -> void:
	if not is_zero_approx(velocity.x):
		_facing = 1 if velocity.x > 0.0 else -1
	sprite.flip_h = _facing < 0
	if sprite.hframes > 1:
		sprite.frame = int(_anim_time / 0.16) % sprite.hframes


func take_damage(amount: float, kind := "melee", dir := Vector2.ZERO) -> void:
	if unkillable:
		_flash()
		AudioManager.play("hit", -12)
		return
	hp -= amount
	_flash()
	_spawn_number(amount)
	AudioManager.play("hit", -8)
	queue_redraw()
	if dir != Vector2.ZERO:
		_knockback = dir.normalized() * 120.0
	if kind == "taser":
		stunned = 2.0
	if is_boss:
		EventBus.breach_hp_changed.emit(GameState.current_region, boss_key, maxf(hp, 0.0), max_hp)
	if hp <= 0.0:
		_die()


func _flash() -> void:
	sprite.modulate = Color(3, 3, 3, 1)
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.18)
	# 闪白结束后恢复实体本色
	tween.tween_callback(_restore_tint)


func _restore_tint() -> void:
	var visual: Dictionary = VISUALS.get(entity_id, {})
	if not visual.is_empty():
		var tint := Color(str(visual.get("tint", "#ffffff")))
		if is_boss and boss_behavior == "stealth" and sprite.modulate.a < 1.0:
			tint.a = sprite.modulate.a
		sprite.modulate = tint


func _spawn_number(amount: float) -> void:
	var number := DAMAGE_NUMBER_SCENE.instantiate()
	number.amount = int(amount)
	number.start_pos = global_position + Vector2(0, -14)
	get_parent().add_child.call_deferred(number)


func _die() -> void:
	if is_boss:
		# Boss 战胜利：通知主控打开封锁闸门
		var drop := str(boss_data.get("drop", ""))
		if drop != "":
			GameState.add_item(drop, 2)
		EventBus.emit_toast("%s 重新收容成功，闸门开启" % display_name)
		GameState.modify_containment(GameState.current_region, 4.0)
		EventBus.breach_cleared.emit(GameState.current_region, boss_key, display_name)
		AudioManager.play("levelup", -4)
		queue_free()
		return
	GameState.modify_containment(GameState.current_region, -containment_kill)
	EventBus.entity_killed.emit(entity_id, GameState.current_region, grade)
	if rare_drop != "":
		GameState.add_item(rare_drop)
	EventBus.emit_toast("%s 已被收容" % display_name)
	AudioManager.play("zombie_death", -6)
	queue_free()


func bind_entity(seconds: float) -> void:
	bound = maxf(bound, seconds)


func stun_entity(seconds: float) -> void:
	stunned = maxf(stunned, seconds)


func is_small() -> bool:
	return grade != "S" and threat != "S"


func blocks_taser() -> bool:
	return entity_id == "scp_173"
