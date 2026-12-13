extends WeaponBase
## 重制武器：爆裂熔岩弹（智能分点锁定多敌，命中主爆并生成炙热余烬火海）

const FIREBALL_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/fireball.tscn")
const COOLDOWNS: Array[float] = [1.65, 1.50, 1.35, 1.20, 1.05]
const DAMAGES: Array[float] = [16.0, 22.0, 26.0, 33.0, 42.0]
const RADII: Array[float] = [32.0, 38.0, 42.0, 48.0, 56.0]
const SHOT_COUNTS: Array[int] = [1, 1, 2, 2, 3]


func _get_cooldown() -> float:
	var idx: int = mini(weapon_level - 1, COOLDOWNS.size() - 1)
	return COOLDOWNS[idx] * RogueState.cooldown_mult


func _try_fire() -> bool:
	var candidates: Array[Node2D] = find_enemies_in_range(280.0, false, true)
	if candidates.is_empty():
		return false

	var idx: int = mini(weapon_level - 1, DAMAGES.size() - 1)
	var count: int = SHOT_COUNTS[idx]
	var dmg: int = calc_damage(DAMAGES[idx])
	var radius: float = calc_area(RADII[idx])
	var ember_dur: float = 1.4 if weapon_level >= 3 else 0.75
	var ember_dmg: int = maxi(2, roundi(float(dmg) * 0.35))
	if get_projectiles_container() == null:
		return false

	for i in range(count):
		var chosen: Node2D = candidates[i % candidates.size()]
		var delay: float = 0.07 * float(i)
		if delay <= 0.0:
			_spawn_fireball(chosen.global_position, dmg, radius, ember_dur, ember_dmg)
		else:
			var cid: int = chosen.get_instance_id()
			var fb_pos: Vector2 = chosen.global_position
			schedule_burst(delay, func() -> void:
				if not is_inside_tree() or RogueState.is_game_over:
					return
				var aim_pos: Vector2 = WeaponBase.resolve_target_pos(cid, fb_pos)
				_spawn_fireball(aim_pos, dmg, radius, ember_dur, ember_dmg)
			)
	return true


func _spawn_fireball(target_pos: Vector2, dmg: int, radius: float, ember_dur: float, ember_dmg: int) -> void:
	if not is_inside_tree() or RogueState.is_game_over:
		return
	var container: Node = get_projectiles_container()
	if container == null or not is_instance_valid(container):
		return
	var dir: Vector2 = (target_pos - global_position).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	var fb: Area2D = FIREBALL_SCENE.instantiate()
	fb.global_position = global_position + dir * 8.0
	fb.setup(dir, dmg, radius, ember_dur, ember_dmg)
	container.add_child(fb)
	RogueAudio.play("fireball", -9.0, 1.0, 0.1)
