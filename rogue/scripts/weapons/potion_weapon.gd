extends WeaponBase
## 重制武器：剧毒滞留药水（智能分散投掷，产生强减速与叠层腐蚀毒雾区）

const PUDDLE_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/poison_puddle.tscn")
const COOLDOWNS: Array[float] = [2.10, 1.92, 1.75, 1.58, 1.40]
const DAMAGES: Array[float] = [5.0, 7.0, 8.0, 11.0, 14.0]
const RADII: Array[float] = [30.0, 35.0, 39.0, 44.0, 52.0]
const BOTTLE_COUNTS: Array[int] = [1, 1, 2, 2, 3]
const DURATIONS: Array[float] = [3.2, 3.6, 3.8, 4.2, 4.8]
const TICK_INTERVALS: Array[float] = [0.42, 0.38, 0.35, 0.32, 0.28]
const SLOW_FACTORS: Array[float] = [0.75, 0.70, 0.65, 0.58, 0.52]


func _get_cooldown() -> float:
	var idx: int = mini(weapon_level - 1, COOLDOWNS.size() - 1)
	return COOLDOWNS[idx] * RogueState.cooldown_mult


func _try_fire() -> bool:
	var candidates: Array[Node2D] = find_enemies_in_range(220.0)
	if candidates.is_empty():
		return false
	candidates.shuffle()

	var idx: int = mini(weapon_level - 1, DAMAGES.size() - 1)
	var count: int = BOTTLE_COUNTS[idx]
	var dmg: int = calc_damage(DAMAGES[idx])
	var radius: float = calc_area(RADII[idx])
	var dur: float = DURATIONS[idx]
	var tick_cd: float = TICK_INTERVALS[idx]
	var slow: float = SLOW_FACTORS[idx]
	var container: Node = get_projectiles_container()
	if container == null:
		return false

	var chosen_spots: Array[Vector2] = []
	for i in range(count):
		var dest: Vector2 = _pick_spread_spot(candidates, chosen_spots, radius * 0.9)
		chosen_spots.append(dest)
		var puddle: Area2D = PUDDLE_SCENE.instantiate()
		puddle.setup(global_position, dest, dmg, radius, dur, tick_cd, slow, 4, false)
		container.add_child(puddle)
	return true


func _pick_spread_spot(candidates: Array[Node2D], used_spots: Array[Vector2], min_sep: float) -> Vector2:
	var sep2: float = min_sep * min_sep
	for cand: Node2D in candidates:
		var ok: bool = true
		for p: Vector2 in used_spots:
			if p.distance_squared_to(cand.global_position) < sep2:
				ok = false
				break
		if ok:
			return cand.global_position
	var fallback: Node2D = candidates[randi() % candidates.size()]
	return fallback.global_position + Vector2.from_angle(randf() * TAU) * randf_range(16.0, 42.0)
