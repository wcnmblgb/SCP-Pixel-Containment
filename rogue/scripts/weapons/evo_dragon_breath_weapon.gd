extends WeaponBase
## 进化超武：末影龙息领域（剧毒滞留药水 Lv.5 + 紫晶棱镜 Lv.5），4 团广域紫焰叠毒与消散爆炸

const PUDDLE_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/poison_puddle.tscn")
const COOLDOWN: float = 1.15


func _get_cooldown() -> float:
	return COOLDOWN * RogueState.cooldown_mult


func _try_fire() -> bool:
	var candidates: Array[Node2D] = find_enemies_in_range(260.0)
	if candidates.is_empty():
		return false
	candidates.shuffle()

	var dmg: int = calc_damage(22.0)
	var radius: float = calc_area(74.0)
	var end_blast: int = calc_damage(42.0)
	var container: Node = get_projectiles_container()
	if container == null:
		return false
	var used: Array[Vector2] = []

	for i in range(4):
		var dest: Vector2 = _pick_spot(candidates, used, radius * 0.78)
		used.append(dest)
		var pool: Area2D = PUDDLE_SCENE.instantiate()
		pool.setup(global_position, dest, dmg, radius, 5.2, 0.24, 0.45, 6, true, end_blast)
		container.add_child(pool)
	return true


func _pick_spot(candidates: Array[Node2D], used: Array[Vector2], sep: float) -> Vector2:
	var sep2: float = sep * sep
	for c: Node2D in candidates:
		var ok: bool = true
		for u: Vector2 in used:
			if u.distance_squared_to(c.global_position) < sep2:
				ok = false
				break
		if ok:
			return c.global_position
	var fb: Node2D = candidates[randi() % candidates.size()]
	return fb.global_position + Vector2.from_angle(randf() * TAU) * randf_range(28.0, 72.0)
