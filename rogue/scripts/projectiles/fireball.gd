extends Area2D
## 爆裂熔岩弹：飞行旋转，命中引发爆炸并残留余烬火焰区

var direction: Vector2 = Vector2.RIGHT
var speed: float = 195.0
var damage: int = 16
var explosion_radius: float = 32.0
var ember_duration: float = 0.75
var ember_damage: int = 5
var is_meteor: bool = false
var _exploded: bool = false
var _life: float = 1.8
var _boom_timer: float = 0.0
var _ember_timer: float = 0.0
var _ember_tick: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D


func setup(dir: Vector2, dmg: int, radius: float, ember_dur: float = 0.75, ember_dmg: int = 5, p_is_meteor: bool = false) -> void:
	direction = dir.normalized()
	damage = dmg
	explosion_radius = radius
	ember_duration = ember_dur
	ember_damage = ember_dmg
	is_meteor = p_is_meteor


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if is_meteor and sprite != null:
		sprite.scale = Vector2(1.45, 1.45)
		sprite.modulate = Color(1.0, 0.74, 0.38)


func _physics_process(delta: float) -> void:
	if _exploded:
		if _boom_timer > 0.0:
			_boom_timer -= delta
		_ember_timer -= delta
		_ember_tick -= delta
		if _ember_tick <= 0.0 and _ember_timer > 0.0 and ember_damage > 0:
			_ember_tick = 0.35
			WeaponBase.deal_radial_damage(get_tree(), global_position, explosion_radius * 0.85, ember_damage, 12.0, Color(1.0, 0.48, 0.18), "projectile")
		queue_redraw()
		if _ember_timer <= 0.0:
			queue_free()
		return

	position += direction * speed * delta
	sprite.rotation += delta * 11.0
	_life -= delta
	if _life <= 0.0:
		_explode()


func _on_body_entered(_body: Node2D) -> void:
	if not _exploded:
		_explode()


func _explode() -> void:
	_exploded = true
	_boom_timer = 0.22
	_ember_timer = maxf(0.24, ember_duration)
	_ember_tick = 0.35
	sprite.visible = false
	set_deferred("monitoring", false)
	RogueAudio.play("explode", -11.0, 1.25, 0.12)
	RogueState.trigger_camera_shake.emit(2.2)
	WeaponBase.deal_radial_damage(get_tree(), global_position, explosion_radius, damage, 92.0, Color(1.0, 0.65, 0.25), "projectile")


func _draw() -> void:
	if not _exploded:
		return
	if _boom_timer > 0.0:
		var progress: float = 1.0 - (_boom_timer / 0.22)
		var cur_r: float = explosion_radius * lerpf(0.35, 1.05, progress)
		var alpha: float = 1.0 - progress
		draw_circle(Vector2.ZERO, cur_r, Color(1.0, 0.45, 0.1, 0.45 * alpha))
		draw_arc(Vector2.ZERO, cur_r, 0.0, TAU, 24, Color(1.0, 0.85, 0.25, 0.88 * alpha), 2.5 if is_meteor else 2.0)
		if is_meteor:
			draw_arc(Vector2.ZERO, cur_r * 0.72, 0.0, TAU, 20, Color(1.0, 0.96, 0.55, 0.75 * alpha), 1.6)

	if ember_duration > 0.25 and _ember_timer > 0.0:
		var fade: float = clampf(_ember_timer / 0.45, 0.0, 1.0)
		var ember_r: float = explosion_radius * 0.84
		draw_circle(Vector2.ZERO, ember_r, Color(0.95, 0.28, 0.06, 0.22 * fade))
		draw_arc(Vector2.ZERO, ember_r, 0.0, TAU, 20, Color(1.0, 0.56, 0.14, 0.46 * fade), 1.4)
		for i in range(4):
			var ang: float = _ember_timer * 3.8 + float(i) * (TAU * 0.25)
			var pt: Vector2 = Vector2.from_angle(ang) * (ember_r * 0.62)
			draw_circle(pt, 2.0, Color(1.0, 0.82, 0.25, 0.72 * fade))
