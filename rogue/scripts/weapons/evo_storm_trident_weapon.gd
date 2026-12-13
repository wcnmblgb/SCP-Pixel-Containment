extends WeaponBase
## 进化超武：雷霆激流圣戟（潮汐三叉戟 Lv.5 + 红石激流 Lv.5），高频四戟齐射并触发召雷天罚

const COOLDOWN: float = 0.62


func _get_cooldown() -> float:
	return COOLDOWN * RogueState.cooldown_mult


func _try_fire() -> bool:
	var target: Node2D = find_nearest_enemy(320.0)
	if target == null:
		return false

	var dmg: int = calc_damage(52.0)
	var storm_dmg: int = calc_damage(38.0)
	var rng: float = 310.0 * clampf(RogueState.area_mult, 1.0, 1.25)
	var base_dir: Vector2 = (target.global_position - global_position).normalized()
	if base_dir.length_squared() < 0.01:
		base_dir = Vector2.RIGHT

	var owner_node: Node2D = get_parent().get_parent() as Node2D
	if owner_node == null:
		owner_node = self
	var container: Node = get_projectiles_container()
	if container == null:
		return false
	var step: float = deg_to_rad(13.0)
	var start_ang: float = -step * 1.5

	for i in range(4):
		var dir: Vector2 = base_dir.rotated(start_ang + step * float(i))
		var proj := TridentProjectile.new()
		proj.global_position = global_position + dir * 10.0
		proj.setup(owner_node, dir, 430.0, rng, dmg, 92.0, 0.55, storm_dmg)
		container.add_child(proj)

	RogueAudio.play("trident_throw", -8.0, 1.18, 0.08)
	return true
