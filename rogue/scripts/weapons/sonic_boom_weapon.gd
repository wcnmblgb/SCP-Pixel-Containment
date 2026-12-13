extends WeaponBase
## 新武器：回响声波（锁定高血量目标蓄能贯通幽匿声波，可穿透盾牌与凋灵护甲的 melee 穿甲攻击）

const COOLDOWNS: Array[float] = [2.35, 2.15, 1.95, 1.75, 1.55]
const DAMAGES: Array[float] = [24.0, 34.0, 46.0, 56.0, 72.0]
const LENGTHS: Array[float] = [240.0, 270.0, 300.0, 330.0, 360.0]
const WIDTHS: Array[float] = [34.0, 38.0, 42.0, 48.0, 54.0]
const BEAM_COUNTS: Array[int] = [1, 1, 1, 2, 2]


func _get_cooldown() -> float:
	var idx: int = mini(weapon_level - 1, COOLDOWNS.size() - 1)
	return COOLDOWNS[idx] * RogueState.cooldown_mult


func _try_fire() -> bool:
	var targets: Array[Node2D] = find_enemies_in_range(340.0, true)
	if targets.is_empty():
		return false

	var idx: int = mini(weapon_level - 1, DAMAGES.size() - 1)
	var dmg: int = calc_damage(DAMAGES[idx])
	var length: float = calc_area(LENGTHS[idx])
	var width: float = calc_area(WIDTHS[idx])
	var count: int = BEAM_COUNTS[idx]

	var main_dir: Vector2 = (targets[0].global_position - global_position).normalized()
	if main_dir.length_squared() < 0.01:
		main_dir = Vector2.RIGHT

	var container: Node = get_projectiles_container()
	if container == null:
		return false
	for i in range(count):
		var dir: Vector2 = main_dir if i == 0 else -main_dir
		if i > 0 and targets.size() > 1:
			var alt: Vector2 = (targets[1].global_position - global_position).normalized()
			if alt.length_squared() > 0.01 and absf(alt.dot(main_dir)) < 0.65:
				dir = alt
		var beam := SonicBoomBeam.new()
		beam.setup(global_position, dir, length, width, dmg, 165.0, 0.16, false)
		container.add_child(beam)
	return true
