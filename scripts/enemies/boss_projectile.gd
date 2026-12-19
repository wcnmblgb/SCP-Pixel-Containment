extends Area2D
## 收容模式 Boss 招式投射物：直线飞行，命中玩家造成 GameState.damage
## 用自绘圆点 + 拖尾，颜色由 setup 指定；不依赖任何外部贴图

var direction: Vector2 = Vector2.RIGHT
var speed: float = 130.0
var damage: float = 4.0
var life_time: float = 3.2
var radius: float = 5.0
var tint: Color = Color(0.95, 0.35, 0.45)
var _elapsed: float = 0.0
var _dead: bool = false


func setup(dir: Vector2, dmg: float = 4.0, spd: float = 130.0, color: Color = Color(0.95, 0.35, 0.45), life: float = 3.2) -> void:
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	damage = dmg
	speed = spd
	tint = color
	life_time = life


func _ready() -> void:
	z_index = 5


func _physics_process(delta: float) -> void:
	if _dead:
		return
	global_position += direction * speed * delta
	_elapsed += delta
	queue_redraw()

	# 命中玩家（距离检测，玩家是 CharacterBody2D，直接算距离更稳）
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player):
		if global_position.distance_squared_to(player.global_position) <= (radius + 10.0) * (radius + 10.0):
			GameState.damage(damage, "收容失效弹幕")
			_die()
			return

	if _elapsed >= life_time:
		_die()


func _draw() -> void:
	# 拖尾
	var trail: float = 14.0
	draw_line(Vector2.ZERO, -direction * trail, Color(tint.r, tint.g, tint.b, 0.3), 3.0)
	draw_circle(Vector2.ZERO, radius, Color(tint.r, tint.g, tint.b, 0.9))
	draw_circle(Vector2.ZERO, radius * 0.5, Color(1, 1, 1, 0.75))


func _die() -> void:
	if _dead:
		return
	_dead = true
	queue_free()
