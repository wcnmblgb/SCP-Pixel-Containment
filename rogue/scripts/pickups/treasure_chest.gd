extends Area2D
## 精英怪掉落宝箱：原地散发金光，玩家触碰后触发 1 / 3 / 5 连抽宝箱奖励界面

var _collected: bool = false
var _phase: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("treasure_chest")


func _process(delta: float) -> void:
	_phase += delta * 4.2
	sprite.position.y = sin(_phase) * 2.0
	queue_redraw()


func _draw() -> void:
	var pulse: float = 0.55 + 0.35 * sin(_phase * 1.5)
	draw_circle(Vector2.ZERO, 12.0, Color(1.0, 0.85, 0.25, 0.22 * pulse))
	draw_arc(Vector2.ZERO, 12.5, 0.0, TAU, 20, Color(1.0, 0.92, 0.4, 0.7 * pulse), 1.5)


func collect() -> void:
	if _collected:
		return
	_collected = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	RogueState.open_treasure_chest()
	queue_free()
