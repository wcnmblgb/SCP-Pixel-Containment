extends Area2D
## MC 经验球：两段式磁吸拾取（外圈触发弹跳加速追踪，内圈触碰完成拾取）

@export var xp_value: int = 2

var _magnet_target: Node2D = null
var _pull_speed: float = 0.0
var _collected: bool = false
var _anim_time: float = 0.0
var _bob_phase: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("xp_orb")
	_bob_phase = randf() * TAU
	_update_visual()


func setup(value: int) -> void:
	xp_value = value
	if is_inside_tree():
		_update_visual()


func _update_visual() -> void:
	if xp_value >= 12:
		sprite.modulate = Color(1.0, 0.85, 0.35, 1.0)
		sprite.scale = Vector2(0.85, 0.85)
	elif xp_value >= 5:
		sprite.modulate = Color(0.55, 1.0, 1.0, 1.0)
		sprite.scale = Vector2(0.72, 0.72)
	else:
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2(0.60, 0.60)


func _process(delta: float) -> void:
	_anim_time += delta * 8.0
	sprite.frame = int(_anim_time) % 4

	if _magnet_target != null and is_instance_valid(_magnet_target):
		_pull_speed = minf(340.0, _pull_speed + 560.0 * delta)
		var dir := (_magnet_target.global_position - global_position).normalized()
		global_position += dir * _pull_speed * delta
	else:
		_bob_phase += delta * 4.5
		sprite.position.y = sin(_bob_phase) * 1.5


func start_magnet(target: Node2D) -> void:
	if _collected or _magnet_target != null:
		return
	_magnet_target = target
	_pull_speed = -45.0  # 先微弱外弹一瞬间再回吸，提升拾取手感


func collect() -> void:
	if _collected:
		return
	_collected = true
	remove_from_group("xp_orb")
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	RogueAudio.play("orb", -10.0, 1.0, 0.14)
	RogueState.add_xp(xp_value)
	queue_free()
