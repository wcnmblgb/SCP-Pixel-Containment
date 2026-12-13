extends Entity
class_name Scp131
## SCP-131：无攻击能力，跟随玩家并在危险接近时预警

const SAFE_DISTANCE := 52.0

var _warn_cd := 10.0


func setup(id: String, def: Dictionary) -> void:
	super.setup(id, def)
	base_speed = 40.0
	melee_damage = 0.0


func _behavior(delta: float) -> void:
	var player := _get_player()
	if player == null:
		return
	var dist := global_position.distance_to(player.global_position)
	var dir := (player.global_position - global_position).normalized()
	if dist > SAFE_DISTANCE + 8.0:
		velocity = dir * base_speed
	elif dist < SAFE_DISTANCE - 8.0:
		velocity = -dir * base_speed * 0.8
	else:
		velocity = Vector2.ZERO
	move_and_slide()
	_facing = 1 if dir.x > 0.0 else -1

	_warn_cd -= delta
	if _warn_cd <= 0.0:
		_warn_cd = 10.0
		_warn()


func _warn() -> void:
	for node in get_tree().get_nodes_in_group("entity"):
		if node == self or not is_instance_valid(node):
			continue
		if node.is_in_group("mtf"):
			continue
		if node.global_position.distance_to(global_position) < 220.0:
			EventBus.broadcast_received.emit("[SCP-131] 前方探测到异常实体反应，保持警惕。", false)
			AudioManager.play("orb", -12)
			return
