extends Area2D
class_name SpearThrust
## 长矛穿刺与冲锋突进近战判定体：沿移动/冲锋方向高频贯穿伤害与击退，始终判定为 melee

var owner_node: Node2D = null
var direction: Vector2 = Vector2.RIGHT
var reach: float = 60.0
var width: float = 20.0
var damage: int = 12
var knockback_force: float = 85.0
var burn_duration: float = 0.0
var burn_dps: int = 4
var is_dash_strike: bool = false
var thrust_color: Color = Color(0.85, 0.92, 1.0)

var _tex: Texture2D = null
var _hit_ids: Dictionary = {}
var _life: float = 0.16
var _max_life: float = 0.16
var _sprite: Sprite2D = null
var _col_shape: CollisionShape2D = null


func setup(
	origin_owner: Node2D,
	dir: Vector2,
	p_reach: float,
	p_width: float,
	p_dmg: int,
	p_knock: float,
	p_tex: Texture2D,
	p_col: Color,
	p_burn_dur: float = 0.0,
	p_burn_dps: int = 4,
	p_is_dash: bool = false,
	p_duration: float = 0.16
) -> void:
	owner_node = origin_owner
	direction = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	reach = maxf(24.0, p_reach)
	width = maxf(14.0, p_width)
	damage = p_dmg
	knockback_force = p_knock
	_tex = p_tex
	thrust_color = p_col
	burn_duration = p_burn_dur
	burn_dps = p_burn_dps
	is_dash_strike = p_is_dash
	_max_life = maxf(0.10, p_duration)
	_life = _max_life
	rotation = direction.angle()


func steer_direction(new_dir: Vector2) -> void:
	if new_dir.length_squared() < 0.01:
		return
	direction = new_dir.normalized()
	rotation = direction.angle()


func _ready() -> void:
	collision_layer = RogueState.LAYER_PLAYER_PROJECTILE
	collision_mask = RogueState.LAYER_ENEMY
	z_index = 12

	_col_shape = CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = width * 0.5
	cap.height = maxf(reach, width)
	_col_shape.shape = cap
	_col_shape.rotation = PI * 0.5
	_col_shape.position = Vector2(reach * 0.5, 0.0)
	add_child(_col_shape)

	_sprite = Sprite2D.new()
	_sprite.texture = _tex
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# MC 物品栏长矛尖端朝右上(-45度)，顺时针旋转 45 度即可严格对齐水平正方向
	_sprite.rotation = PI * 0.25
	var base_scale: float = 1.25 if is_dash_strike else 1.05
	_sprite.scale = Vector2(base_scale, base_scale)
	_sprite.modulate = Color(1.0, 0.92, 0.80) if burn_duration > 0.0 else Color.WHITE
	_sprite.position = Vector2(reach * 0.40, 0.0)
	add_child(_sprite)

	body_entered.connect(_on_body_entered)
	call_deferred("_check_initial_overlaps")


func _check_initial_overlaps() -> void:
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _physics_process(delta: float) -> void:
	if is_instance_valid(owner_node):
		global_position = owner_node.global_position
	_life -= delta
	var progress: float = 1.0 - clampf(_life / _max_life, 0.0, 1.0)
	if is_instance_valid(_sprite):
		var ext: float = sin(progress * PI)
		_sprite.position = Vector2(reach * lerpf(0.32, 0.82, ext), 0.0)
	queue_redraw()
	if _life <= 0.0:
		queue_free()


func _draw() -> void:
	var alpha: float = clampf(_life / _max_life, 0.0, 1.0)
	var progress: float = 1.0 - alpha
	var tip_x: float = reach * lerpf(0.55, 1.05, sin(progress * PI * 0.85))
	var half_w: float = width * (0.48 if is_dash_strike else 0.32)

	var body_col := Color(thrust_color.r, thrust_color.g, thrust_color.b, (0.42 if is_dash_strike else 0.30) * alpha)
	var edge_col := Color(minf(1.0, thrust_color.r + 0.3), minf(1.0, thrust_color.g + 0.3), minf(1.0, thrust_color.b + 0.3), 0.90 * alpha)

	var pts := PackedVector2Array([
		Vector2(8.0, -half_w * 0.38),
		Vector2(tip_x * 0.72, -half_w * 0.55),
		Vector2(tip_x, 0.0),
		Vector2(tip_x * 0.72, half_w * 0.55),
		Vector2(8.0, half_w * 0.38)
	])
	draw_colored_polygon(pts, body_col)
	draw_line(Vector2(6.0, 0.0), Vector2(tip_x, 0.0), edge_col, 2.4 if is_dash_strike else 1.8)
	if is_dash_strike:
		draw_line(Vector2(10.0, -half_w * 0.42), Vector2(tip_x * 0.82, -half_w * 0.22), edge_col, 1.4)
		draw_line(Vector2(10.0, half_w * 0.42), Vector2(tip_x * 0.82, half_w * 0.22), edge_col, 1.4)


func _on_body_entered(body: Node2D) -> void:
	if (not body.is_in_group("enemy") and not body.is_in_group("destructible")) or body.get("is_dead") == true:
		return
	var id: int = body.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids[id] = true
	if body.has_method("take_damage"):
		var hit_col := Color(1.0, 0.68, 0.28) if burn_duration > 0.0 else (Color(0.58, 0.96, 1.0) if is_dash_strike else Color.WHITE)
		var applied: bool = bool(body.take_damage(damage, direction * knockback_force, hit_col, "melee"))
		if applied and burn_duration > 0.0 and body.has_method("apply_burn"):
			body.apply_burn(burn_duration, burn_dps)
