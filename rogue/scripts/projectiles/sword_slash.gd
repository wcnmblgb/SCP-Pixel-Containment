extends Area2D
## 钻石剑气横扫特效与碰撞判定：弧形剑芒 + 钻石剑挥舞动画

var damage: int = 14
var knockback_force: float = 135.0
var slash_radius: float = 34.0
var arc_half_angle: float = deg_to_rad(68.0)
var burn_duration: float = 0.0
var burn_dps: int = 4
var _base_dir: Vector2 = Vector2.RIGHT
var _slash_color: Color = Color(0.35, 0.95, 1.0)
var _custom_tex: Texture2D = null
var _hit_ids: Dictionary = {}
var _life: float = 0.20
var _max_life: float = 0.20

@onready var sword_sprite: Sprite2D = $SwordPivot/SwordSprite
@onready var sword_pivot: Node2D = $SwordPivot
@onready var col_shape: CollisionShape2D = $CollisionShape2D


func setup(
	dir: Vector2,
	dmg: int,
	radius: float,
	full_circle: bool = false,
	custom_tex: Texture2D = null,
	slash_color: Color = Color(0.35, 0.95, 1.0),
	half_angle_deg: float = 72.0,
	knock_force: float = 135.0,
	b_dur: float = 0.0,
	b_dmg: int = 4
) -> void:
	_base_dir = dir.normalized()
	damage = dmg
	slash_radius = radius
	arc_half_angle = PI if full_circle else deg_to_rad(half_angle_deg)
	_custom_tex = custom_tex
	_slash_color = slash_color
	knockback_force = knock_force
	burn_duration = b_dur
	burn_dps = b_dmg
	rotation = _base_dir.angle()


func _ready() -> void:
	if _custom_tex != null:
		sword_sprite.texture = _custom_tex
	body_entered.connect(_on_body_entered)
	if col_shape.shape is CircleShape2D:
		var shape_dup: CircleShape2D = (col_shape.shape as CircleShape2D).duplicate()
		shape_dup.radius = slash_radius
		col_shape.shape = shape_dup
	col_shape.position = Vector2(slash_radius * 0.45, 0.0) if arc_half_angle < PI else Vector2.ZERO

	# 钻石剑顺时针高速挥舞动画
	sword_pivot.rotation = -arc_half_angle
	sword_sprite.position = Vector2(slash_radius * 0.65, 0.0)
	var tween := create_tween()
	tween.tween_property(sword_pivot, "rotation", arc_half_angle, _max_life * 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 立即补检一次已重叠敌人（避免物理帧延迟漏判）
	call_deferred("_check_initial_overlaps")


func _check_initial_overlaps() -> void:
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _process(delta: float) -> void:
	_life -= delta
	queue_redraw()
	if _life <= 0.0:
		queue_free()


func _draw() -> void:
	var alpha: float = clampf(_life / _max_life, 0.0, 1.0)
	var fill_col := Color(_slash_color.r, _slash_color.g, _slash_color.b, 0.34 * alpha)
	var edge_col := Color(minf(1.0, _slash_color.r + 0.3), minf(1.0, _slash_color.g + 0.3), minf(1.0, _slash_color.b + 0.3), 0.85 * alpha)
	if arc_half_angle >= PI * 0.99:
		draw_circle(Vector2.ZERO, slash_radius, fill_col)
		draw_arc(Vector2.ZERO, slash_radius * 0.96, 0.0, TAU, 28, edge_col, 2.5)
		return

	var steps: int = 16
	var pts := PackedVector2Array()
	pts.append(Vector2.ZERO)
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var ang: float = lerpf(-arc_half_angle, arc_half_angle, t)
		pts.append(Vector2.from_angle(ang) * slash_radius)
	draw_colored_polygon(pts, fill_col)
	draw_arc(Vector2.ZERO, slash_radius * 0.96, -arc_half_angle, arc_half_angle, 18, edge_col, 2.5)


func _on_body_entered(body: Node2D) -> void:
	if (not body.is_in_group("enemy") and not body.is_in_group("destructible")) or body.get("is_dead") == true:
		return
	# 扇形角度过滤（非全圆时校验方向夹角）
	if arc_half_angle < PI * 0.95:
		var rel: Vector2 = (body.global_position - global_position).normalized()
		if absf(_base_dir.angle_to(rel)) > arc_half_angle + 0.35:
			return
	var id: int = body.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids[id] = true
	var hit_applied: bool = false
	if body.has_method("take_damage"):
		var push_dir: Vector2 = (body.global_position - global_position).normalized()
		hit_applied = bool(body.take_damage(damage, push_dir * knockback_force, Color.WHITE, "melee"))
	if hit_applied and burn_duration > 0.0 and body.has_method("apply_burn"):
		body.apply_burn(burn_duration, burn_dps)
