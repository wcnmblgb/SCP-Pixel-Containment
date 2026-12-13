extends WeaponBase
## 进化超武：沉重碎星神锤（震荡重锤 Lv.5 + 力量钻石 Lv.5），三连天降碎星雷击 + 外扩余震（melee_lightning）

const COOLDOWN: float = 2.00


func _get_cooldown() -> float:
	return COOLDOWN * RogueState.cooldown_mult


func _try_fire() -> bool:
	var candidates: Array[Node2D] = find_enemies_in_range(240.0)
	if candidates.is_empty():
		return false

	var spd_bonus: float = 1.0 + clampf((RogueState.speed_mult - 1.0) * 0.90, 0.0, 0.35)
	var dmg: int = calc_damage(95.0 * spd_bonus)
	var rad: float = calc_area(70.0)
	if get_projectiles_container() == null:
		return false
	var pivot: Node2D = find_dense_cluster_target(230.0, rad)
	candidates.shuffle()

	for i in range(3):
		var chosen: Node2D = pivot if (i == 0 and pivot != null) else candidates[i % candidates.size()]
		var delay: float = 0.11 * float(i)
		if delay <= 0.0:
			_spawn_starfall(chosen.global_position, dmg, rad)
		else:
			var cid: int = chosen.get_instance_id()
			var fallback: Vector2 = chosen.global_position
			schedule_burst(delay, func() -> void:
				if not is_inside_tree() or RogueState.is_game_over:
					return
				var pos: Vector2 = WeaponBase.resolve_target_pos(cid, fallback)
				_spawn_starfall(pos, dmg, rad)
			)
	return true


func _spawn_starfall(pos: Vector2, dmg: int, rad: float) -> void:
	if not is_inside_tree() or RogueState.is_game_over:
		return
	var container: Node = get_projectiles_container()
	if container == null or not is_instance_valid(container):
		return
	var slam := MaceSlamVfx.new()
	slam.setup(pos, dmg, rad, 0.60, 275.0, true)
	container.add_child(slam)
