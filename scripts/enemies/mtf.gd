extends Entity
class_name MtfUnit
## MTF 九尾狐：优先攻击 SCP，其次攻击持有 O5/MTF 卡的玩家，步枪每发 20

const FIRE_INTERVAL := 1.2
const RIFLE_DAMAGE := 20.0
const ATTACK_RANGE := 320.0
const KEEP_DISTANCE := 130.0

var _fire_cd := FIRE_INTERVAL


func setup(id: String, def: Dictionary) -> void:
	super.setup(id, def)
	base_speed = 55.0
	melee_damage = 0.0
	add_to_group("mtf")


func _behavior(delta: float) -> void:
	var player := _get_player()
	if player == null:
		return
	var target := _pick_target(player)
	if target == null:
		var dir := (player.global_position - global_position).normalized()
		velocity = dir * base_speed
		move_and_slide()
		return

	var dist := global_position.distance_to(target.global_position)
	var dir := (target.global_position - global_position).normalized()
	if dist > KEEP_DISTANCE:
		velocity = dir * base_speed
	elif dist < KEEP_DISTANCE * 0.5:
		velocity = -dir * base_speed * 0.7
	else:
		velocity = Vector2.ZERO
	move_and_slide()
	_facing = 1 if dir.x > 0.0 else -1

	_fire_cd -= delta
	if _fire_cd <= 0.0:
		_fire_cd = FIRE_INTERVAL
		_shoot(target)


func _pick_target(player: Player) -> Node2D:
	# 优先选最近的异常实体
	var best: Node2D = null
	var best_dist := ATTACK_RANGE * ATTACK_RANGE
	for node in get_tree().get_nodes_in_group("entity"):
		if node == self or not is_instance_valid(node):
			continue
		if node.is_in_group("mtf"):
			continue
		var dist := global_position.distance_squared_to(node.global_position)
		if dist < best_dist:
			best_dist = dist
			best = node
	if best != null:
		return best
	if _should_target(player):
		return player
	return null


func _should_target(player: Player) -> bool:
	if GameState.has_card("o5") or GameState.has_card("mtf"):
		return true
	return global_position.distance_to(player.global_position) < 150.0


func _shoot(target: Node2D) -> void:
	AudioManager.play("crossbow_shoot", -10)
	if _has_line_of_sight(target):
		if target.has_method("take_damage"):
			target.take_damage(RIFLE_DAMAGE, "rifle", Vector2.ZERO)
			EventBus.emit_toast("MTF 开枪，命中目标")
	_spawn_tracer(target)


func _has_line_of_sight(target: Node2D) -> bool:
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 4)
	return space.intersect_ray(query).is_empty()


func _spawn_tracer(target: Node2D) -> void:
	var line := Line2D.new()
	line.width = 1.0
	line.default_color = Color(1.0, 0.85, 0.4, 0.9)
	line.add_point(Vector2.ZERO)
	line.add_point(to_local(target.global_position))
	add_child(line)
	var tween := create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 0.12)
	tween.tween_callback(line.queue_free)
