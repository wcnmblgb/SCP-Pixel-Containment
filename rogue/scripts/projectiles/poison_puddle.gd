extends Area2D
## 腐蚀滞留药水/龙息池：抛物线落点后形成持续腐蚀叠伤区域（支持龙息进化二段爆炸）

var start_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var damage_per_tick: int = 5
var puddle_radius: float = 30.0
var duration: float = 3.2
var tick_interval: float = 0.42
var slow_factor: float = 0.72
var max_corrode_stacks: int = 4
var is_dragon_breath: bool = false
var end_blast_damage: int = 0

var _flying: bool = true
var _fly_progress: float = 0.0
var _life_left: float = 3.2
var _tick_timer: float = 0.0
var _bubble_phase: float = 0.0
var _finishing_blast: bool = false
var _blast_timer: float = 0.0

@onready var bottle_sprite: Sprite2D = $BottleSprite
@onready var col_shape: CollisionShape2D = $CollisionShape2D


func setup(from_pos: Vector2, to_pos: Vector2, dmg: int, radius: float, dur: float, tick_cd: float, slow: float, max_stacks: int = 4, dragon_mode: bool = false, final_blast: int = 0) -> void:
	start_pos = from_pos
	target_pos = to_pos
	damage_per_tick = dmg
	puddle_radius = radius
	duration = dur
	_life_left = dur
	tick_interval = tick_cd
	slow_factor = slow
	max_corrode_stacks = max_stacks
	is_dragon_breath = dragon_mode
	end_blast_damage = final_blast
	global_position = from_pos


func _ready() -> void:
	if is_dragon_breath and bottle_sprite != null:
		bottle_sprite.texture = load("res://assets/textures/items/dragon_breath.png")
		bottle_sprite.scale = Vector2(0.95, 0.95)
	if col_shape.shape is CircleShape2D:
		var shape_dup: CircleShape2D = (col_shape.shape as CircleShape2D).duplicate()
		shape_dup.radius = puddle_radius
		col_shape.shape = shape_dup
	monitoring = false


func _process(delta: float) -> void:
	if _finishing_blast:
		_blast_timer -= delta
		queue_redraw()
		if _blast_timer <= 0.0:
			queue_free()
		return

	if _flying:
		_fly_progress += delta / (0.26 if is_dragon_breath else 0.30)
		if _fly_progress >= 1.0:
			_land()
			return
		var base_pos: Vector2 = start_pos.lerp(target_pos, _fly_progress)
		var arc_y: float = -sin(_fly_progress * PI) * 24.0
		global_position = base_pos + Vector2(0.0, arc_y)
		bottle_sprite.rotation += delta * 14.0
		return

	_life_left -= delta
	_bubble_phase += delta * (6.2 if is_dragon_breath else 5.0)
	queue_redraw()
	if _life_left <= 0.0:
		if is_dragon_breath and end_blast_damage > 0:
			_trigger_end_blast()
		else:
			queue_free()
		return

	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = tick_interval
		_apply_poison_tick()


func _land() -> void:
	_flying = false
	global_position = target_pos
	bottle_sprite.visible = false
	monitoring = true
	_tick_timer = 0.03
	if is_dragon_breath:
		RogueAudio.play("dragon_breath", -8.0, 1.05, 0.1)
	else:
		RogueAudio.play("potion", -10.0, 1.0, 0.12)


func _trigger_end_blast() -> void:
	_finishing_blast = true
	_blast_timer = 0.24
	monitoring = false
	RogueAudio.play("explode", -11.0, 1.45, 0.1)
	WeaponBase.deal_radial_damage(get_tree(), global_position, puddle_radius * 1.15, end_blast_damage, 110.0, Color(0.92, 0.45, 1.0), "projectile")


func _apply_poison_tick() -> void:
	var now_t: float = RogueState.elapsed_time
	for body in get_overlapping_bodies():
		if not is_instance_valid(body) or not body.is_in_group("enemy") or body.get("is_dead") == true:
			continue
		var stacks: int = 0
		if body.has_meta("corrode_expire") and float(body.get_meta("corrode_expire")) > now_t:
			stacks = mini(max_corrode_stacks, int(body.get_meta("corrode_stacks", 0)) + 1)
		else:
			stacks = 1
		body.set_meta("corrode_stacks", stacks)
		body.set_meta("corrode_expire", now_t + 1.8)

		var final_dmg: int = maxi(1, roundi(float(damage_per_tick) * (1.0 + 0.15 * float(stacks - 1))))
		var hit_col: Color = Color(0.86, 0.42, 1.0) if is_dragon_breath else Color(0.45, 1.0, 0.45)
		var hit_applied: bool = true
		if body.has_method("take_damage"):
			hit_applied = bool(body.take_damage(final_dmg, Vector2.ZERO, hit_col, "projectile"))
		if hit_applied and body.has_method("apply_slow"):
			body.apply_slow(0.65, slow_factor)


func _draw() -> void:
	if _flying:
		return
	if _finishing_blast:
		var prog: float = 1.0 - (_blast_timer / 0.24)
		var r_exp: float = puddle_radius * lerpf(0.65, 1.18, prog)
		var a_exp: float = 1.0 - prog
		draw_circle(Vector2.ZERO, r_exp, Color(0.75, 0.25, 0.95, 0.38 * a_exp))
		draw_arc(Vector2.ZERO, r_exp, 0.0, TAU, 28, Color(0.96, 0.55, 1.0, 0.85 * a_exp), 2.4)
		return

	var fade: float = clampf(_life_left / 0.6, 0.0, 1.0)
	if is_dragon_breath:
		draw_circle(Vector2.ZERO, puddle_radius, Color(0.48, 0.14, 0.72, 0.30 * fade))
		draw_arc(Vector2.ZERO, puddle_radius, 0.0, TAU, 28, Color(0.88, 0.42, 1.0, 0.68 * fade), 1.8)
		draw_arc(Vector2.ZERO, puddle_radius * 0.66, 0.0, TAU, 22, Color(0.95, 0.78, 0.30, 0.35 * fade), 1.0)
		for i in range(5):
			var ang: float = float(i) * (TAU / 5.0) + _bubble_phase * 0.75
			var dist: float = puddle_radius * (0.30 + 0.45 * absf(sin(_bubble_phase + float(i))))
			draw_circle(Vector2.from_angle(ang) * dist, 2.3, Color(0.94, 0.52, 1.0, 0.78 * fade))
	else:
		draw_circle(Vector2.ZERO, puddle_radius, Color(0.20, 0.82, 0.25, 0.26 * fade))
		draw_arc(Vector2.ZERO, puddle_radius, 0.0, TAU, 24, Color(0.45, 1.0, 0.45, 0.55 * fade), 1.5)
		for i in range(4):
			var ang: float = float(i) * (TAU * 0.25) + _bubble_phase * 0.6
			var dist: float = puddle_radius * (0.35 + 0.35 * absf(sin(_bubble_phase + float(i))))
			draw_circle(Vector2.from_angle(ang) * dist, 1.8, Color(0.75, 1.0, 0.55, 0.72 * fade))
