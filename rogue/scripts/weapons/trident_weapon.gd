extends WeaponBase
## 新武器：潮汐三叉戟（投掷无限穿透回旋飞戟，往返各结算一次穿刺伤害）

const COOLDOWNS: Array[float] = [1.45, 1.32, 1.20, 1.08, 0.96]
const DAMAGES: Array[float] = [15.0, 20.0, 24.0, 30.0, 38.0]
const RANGES: Array[float] = [190.0, 215.0, 235.0, 260.0, 290.0]
const COUNTS: Array[int] = [1, 1, 2, 2, 3]
const SPEEDS: Array[float] = [310.0, 330.0, 350.0, 375.0, 400.0]


func _get_cooldown() -> float:
	var idx: int = mini(weapon_level - 1, COOLDOWNS.size() - 1)
	return COOLDOWNS[idx] * RogueState.cooldown_mult


func _try_fire() -> bool:
	var target: Node2D = find_nearest_enemy(300.0)
	if target == null:
		return false

	var idx: int = mini(weapon_level - 1, DAMAGES.size() - 1)
	var dmg: int = calc_damage(DAMAGES[idx])
	var rng: float = RANGES[idx] * clampf(RogueState.area_mult, 1.0, 1.28)
	var count: int = COUNTS[idx]
	var spd: float = SPEEDS[idx]
	var base_dir: Vector2 = (target.global_position - global_position).normalized()
	if base_dir.length_squared() < 0.01:
		base_dir = Vector2.RIGHT

	var container: Node = get_projectiles_container()
	if container == null:
		return false
	var owner_node: Node2D = get_parent().get_parent() as Node2D
	if owner_node == null:
		owner_node = self

	var step: float = deg_to_rad(15.0)
	var start_ang: float = -step * float(count - 1) * 0.5
	for i in range(count):
		var dir: Vector2 = base_dir.rotated(start_ang + step * float(i))
		var proj := TridentProjectile.new()
		proj.global_position = global_position + dir * 10.0
		proj.setup(owner_node, dir, spd, rng, dmg, 75.0)
		container.add_child(proj)

	RogueAudio.play("trident_throw", -8.0, 1.0, 0.08)
	return true
