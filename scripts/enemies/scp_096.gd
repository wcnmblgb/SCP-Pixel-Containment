extends Entity
class_name Scp096
## SCP-096：被看到脸后穿墙追逐 60 秒，接触即死

const TRIGGER_RANGE := 260.0
const CHASE_TIME := 60.0

var _chase_left := 0.0
var _activated := false
var _hit_cd := 0.0


func setup(id: String, def: Dictionary) -> void:
	super.setup(id, def)
	base_speed = 70.0   # 略慢于玩家奔跑速度，给逃跑留出空间
	collision_mask = 0   # 穿墙
	melee_damage = 0.0


func _behavior(delta: float) -> void:
	var player := _get_player()
	if player == null:
		return

	_hit_cd = maxf(_hit_cd - delta, 0.0)
	if not _activated:
		var to_self := global_position - player.global_position
		if to_self.length() > TRIGGER_RANGE:
			return
		if player.aim_dir.dot(to_self.normalized()) <= 0.45:
			return
		if not _has_line_of_sight(player):
			return
		_activated = true
		_chase_left = CHASE_TIME
		AudioManager.play("sonic_boom", -6)
		EventBus.broadcast_received.emit("[Site-19广播] SCP-096 已看到你的脸，立刻离开视野。", true)
		return

	_chase_left -= delta
	if _chase_left <= 0.0:
		_activated = false
		return

	var dir := (player.global_position - global_position).normalized()
	velocity = dir * base_speed
	move_and_slide()
	_facing = 1 if dir.x > 0.0 else -1
	if global_position.distance_to(player.global_position) < 18.0 and _hit_cd <= 0.0:
		_hit_cd = 0.8
		_attack_feedback()
		AudioManager.play("sonic_boom", -2)
		GameState.damage(100.0, "SCP-096 撕碎了你")


func _has_line_of_sight(player: Player) -> bool:
	var query := PhysicsRayQueryParameters2D.create(player.global_position, global_position, 4)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()
