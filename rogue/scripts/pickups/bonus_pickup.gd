extends Area2D
## 稀有掉落物（普通苹果回血 / 绿宝石全图磁吸经验 / 寒冰时钟冻结）

@export_enum("heal_apple", "magnet_emerald", "freeze_clock") var pickup_kind: String = "heal_apple"

var _magnet_target: Node2D = null
var _pull_speed: float = 0.0
var _collected: bool = false
var _bob_phase: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	_bob_phase = randf() * TAU


func _process(delta: float) -> void:
	if _magnet_target != null and is_instance_valid(_magnet_target):
		_pull_speed = minf(320.0, _pull_speed + 520.0 * delta)
		var dir := (_magnet_target.global_position - global_position).normalized()
		global_position += dir * _pull_speed * delta
	else:
		_bob_phase += delta * 4.0
		sprite.position.y = sin(_bob_phase) * 2.0


func start_magnet(target: Node2D) -> void:
	if _collected or _magnet_target != null:
		return
	_magnet_target = target
	_pull_speed = -30.0


func collect() -> void:
	if _collected:
		return
	_collected = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	if pickup_kind == "heal_apple":
		RogueAudio.play("levelup", -7.0, 1.25, 0.0)
		RogueState.heal(4)
		RogueState.spawn_floating_notice.emit(global_position, "+4", Color(0.4, 1.0, 0.45), "res://assets/textures/ui/heart_full.png")
	elif pickup_kind == "magnet_emerald":
		RogueAudio.play("levelup", -7.0, 1.25, 0.0)
		var player := get_tree().get_first_node_in_group("player")
		if player != null:
			for orb in get_tree().get_nodes_in_group("xp_orb"):
				if is_instance_valid(orb) and orb.has_method("start_magnet"):
					orb.start_magnet(player)
		RogueState.spawn_floating_text.emit(global_position, "全图吸取!", Color(0.35, 1.0, 0.85))
	elif pickup_kind == "freeze_clock":
		RogueState.trigger_enemy_freeze(3.0)
		RogueState.spawn_floating_notice.emit(global_position, "全屏冻结 3 秒!", Color(0.55, 0.92, 1.0), "res://assets/textures/items/freeze_clock.png")

	queue_free()
