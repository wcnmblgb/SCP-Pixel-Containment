extends WeaponBase
## 统一远程武器位（弓 / 弩）：根据商店选择切换开火模式
## 弓：升级仅增加伤害与箭矢数量（穿透固定 1）；弩：1~4 级发射高穿透普通箭，5 级觉醒双发爆炸烟花箭

const ARROW_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/arrow.tscn")

# 弓模式参数（仅提升伤害与齐射数量）
const BOW_COOLDOWN: float = 0.80
const BOW_DAMAGES: Array[float] = [8.0, 11.0, 14.0, 18.0, 23.0]
const BOW_COUNTS: Array[int] = [1, 2, 3, 4, 5]

# 弩模式参数（1~4级高穿透普通箭，5级觉醒双发一次性爆炸烟花箭）
const CROSSBOW_COOLDOWN: float = 0.96
const CROSSBOW_DIRECT_DAMAGES: Array[float] = [12.0, 19.0, 25.0, 31.0, 34.0]
const CROSSBOW_PIERCES: Array[int] = [2, 3, 4, 5, 6]
const CROSSBOW_EXPLODE_DAMAGES: Array[float] = [0.0, 0.0, 0.0, 0.0, 30.0]
const CROSSBOW_EXPLODE_RADII: Array[float] = [0.0, 0.0, 0.0, 0.0, 46.0]


func _is_crossbow_mode() -> bool:
	return RogueState.equipped_ranged == "crossbow" and RogueState.has_shop_upgrade("unlock_crossbow")


func _get_cooldown() -> float:
	if _is_crossbow_mode():
		var q_mult: float = 0.65 if RogueState.has_enchant("ranged", "quick_charge") else 1.0
		return CROSSBOW_COOLDOWN * RogueState.cooldown_mult * q_mult
	return BOW_COOLDOWN * RogueState.cooldown_mult


func _try_fire() -> bool:
	var target: Node2D = find_nearest_enemy(310.0)
	if target == null:
		return false

	var idx: int = mini(weapon_level - 1, 4)
	var base_dir: Vector2 = (target.global_position - global_position).normalized()
	var container: Node = get_projectiles_container()
	if container == null:
		return false

	if _is_crossbow_mode():
		var count: int = 2 if weapon_level >= 5 else 1
		var dmg: int = calc_damage(CROSSBOW_DIRECT_DAMAGES[idx])
		var pierce: int = CROSSBOW_PIERCES[idx]
		var raw_exp: float = CROSSBOW_EXPLODE_DAMAGES[idx]
		var exp_dmg: int = calc_damage(raw_exp) if raw_exp > 0.0 else 0
		var exp_rad: float = calc_area(CROSSBOW_EXPLODE_RADII[idx]) if raw_exp > 0.0 else 0.0
		var step: float = deg_to_rad(10.0)
		var start_ang: float = -step * float(count - 1) * 0.5
		for i in range(count):
			var dir: Vector2 = base_dir.rotated(start_ang + step * float(i))
			var bolt: Area2D = ARROW_SCENE.instantiate()
			bolt.global_position = global_position + dir * 7.0
			container.add_child(bolt)
			bolt.setup(dir, dmg, pierce, true, exp_dmg, exp_rad)
		RogueAudio.play("crossbow_shoot", -6.0, 1.0, 0.08)
	else:
		var count: int = BOW_COUNTS[idx]
		var dmg: int = calc_damage(BOW_DAMAGES[idx])
		var flame_dur: float = 3.0 if RogueState.has_enchant("ranged", "flame") else 0.0
		var step: float = deg_to_rad(8.5)
		var start_ang: float = -step * float(count - 1) * 0.5
		for i in range(count):
			var dir: Vector2 = base_dir.rotated(start_ang + step * float(i))
			var arrow: Area2D = ARROW_SCENE.instantiate()
			arrow.global_position = global_position + dir * 6.0
			container.add_child(arrow)
			arrow.setup(dir, dmg, 1, false, 0, 0.0, flame_dur, 4)
		RogueAudio.play("bow", -9.0, 1.0, 0.08)
	return true
