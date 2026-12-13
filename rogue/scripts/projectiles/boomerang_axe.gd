extends Area2D
## 伐木战斧远程抛出的旋转穿透飞斧：沿方向穿透敌怪与可破坏物，飞出射程后消散

var direction: Vector2 = Vector2.RIGHT
var speed: float = 240.0
var max_range: float = 180.0
var damage: int = 8
var knockback_force: float = 70.0
var burn_duration: float = 0.0
var burn_dps: int = 4
var tint_color: Color = Color(1.0, 0.92, 0.72)
var _custom_tex: Texture2D = null
var _traveled: float = 0.0
var _hit_ids: Dictionary = {}

@onready var sprite: Sprite2D = $Sprite2D


func setup(
	dir: Vector2,
	dmg: int,
	range_dist: float,
	axe_speed: float,
	scale_mult: float = 0.92,
	custom_tex: Texture2D = null,
	text_col: Color = Color(1.0, 0.92, 0.72),
	knock_force: float = 70.0,
	b_dur: float = 0.0,
	b_dmg: int = 4
) -> void:
	direction = dir.normalized()
	damage = dmg
	max_range = range_dist
	speed = axe_speed
	scale = Vector2.ONE * scale_mult
	_custom_tex = custom_tex
	tint_color = text_col
	knockback_force = knock_force
	burn_duration = b_dur
	burn_dps = b_dmg
	if is_inside_tree() and sprite != null and _custom_tex != null:
		sprite.texture = _custom_tex


func _ready() -> void:
	if _custom_tex != null:
		sprite.texture = _custom_tex
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	sprite.rotation += delta * 20.0
	var step: float = speed * delta
	position += direction * step
	_traveled += step
	if _traveled >= max_range:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is TileMapLayer:
		queue_free()
		return
	if (not body.is_in_group("enemy") and not body.is_in_group("destructible")) or body.get("is_dead") == true:
		return
	var id: int = body.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids[id] = true

	var hit_applied: bool = false
	if body.has_method("take_damage"):
		var push_dir: Vector2 = (body.global_position - global_position).normalized()
		hit_applied = bool(body.take_damage(damage, push_dir * knockback_force, tint_color, "projectile"))
	if hit_applied and burn_duration > 0.0 and body.has_method("apply_burn"):
		body.apply_burn(burn_duration, burn_dps)
	if hit_applied:
		RogueAudio.play("hit", -12.0, 1.25, 0.1)
