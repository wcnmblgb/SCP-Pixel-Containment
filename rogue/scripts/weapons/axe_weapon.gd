extends WeaponBase
## 重做伐木战斧（Ari 初始武器）：以近战扇形重劈为主，同时掷出直线穿透飞斧进行远程补刀
## 外观与强化沿用 木/金(Lv.1) -> 石/铜(Lv.2) -> 铁(Lv.3) -> 钻石(Lv.4) -> 下界合金(Lv.5)

const SLASH_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/sword_slash.tscn")
const THROWN_AXE_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/boomerang_axe.tscn")

const COOLDOWNS: Array[float] = [1.18, 1.08, 0.98, 0.88, 0.78]
const MELEE_DAMAGES: Array[float] = [12.0, 16.0, 21.0, 27.0, 34.0]
const MELEE_RADII: Array[float] = [34.0, 38.0, 44.0, 48.0, 55.0]
const THROWN_DAMAGES: Array[float] = [8.0, 11.0, 14.0, 18.0, 23.0]
const THROWN_COUNTS: Array[int] = [1, 1, 2, 2, 3]
const THROWN_RANGES: Array[float] = [165.0, 180.0, 195.0, 210.0, 228.0]


func _get_cooldown() -> float:
	var idx: int = mini(weapon_level - 1, COOLDOWNS.size() - 1)
	var tier: Dictionary = RogueState.get_axe_tier_info(weapon_level)
	var eff_mult: float = 0.72 if RogueState.has_enchant("axe", "efficiency") else 1.0
	return COOLDOWNS[idx] * float(tier.get("cd_scale", 1.0)) * RogueState.cooldown_mult * eff_mult


func _try_fire() -> bool:
	var idx: int = mini(weapon_level - 1, MELEE_DAMAGES.size() - 1)
	var tier: Dictionary = RogueState.get_axe_tier_info(weapon_level)
	var bonus: float = float(tier.get("dmg_bonus", 0))
	var tex: Texture2D = load(tier["icon"] as String)
	var has_fire: bool = RogueState.has_enchant("axe", "fire_aspect")
	var has_kb: bool = RogueState.has_enchant("axe", "knockback")
	var kb_mult: float = 2.1 if has_kb else 1.0
	var b_dur: float = 3.0 if has_fire else 0.0
	var col: Color = Color(1.0, 0.54, 0.22) if has_fire else (tier["color"] as Color)

	var close_target: Node2D = find_nearest_enemy(120.0)
	var far_target: Node2D = find_nearest_enemy(270.0)
	if close_target == null and far_target == null:
		return false

	# 1. 主攻：近战重斧劈砍（高伤害 + 高击退）
	var melee_dir: Vector2 = _get_facing_dir()
	if close_target != null:
		melee_dir = (close_target.global_position - global_position).normalized()
	elif far_target != null:
		melee_dir = (far_target.global_position - global_position).normalized()

	var container: Node = get_projectiles_container()
	if container == null:
		return false

	var melee_dmg: int = calc_damage(MELEE_DAMAGES[idx] + bonus)
	var melee_rad: float = calc_area(MELEE_RADII[idx] + (4.0 if (RogueState.has_shop_upgrade("weapon_t2_copper") and weapon_level >= 2) else 0.0))
	var slash: Area2D = SLASH_SCENE.instantiate()
	slash.global_position = global_position + melee_dir * 4.0
	slash.setup(melee_dir, melee_dmg, melee_rad, false, tex, col, 78.0, 145.0 * kb_mult, b_dur, 4)
	container.add_child(slash)
	RogueAudio.play("sweep", -6.0, 0.92, 0.08)

	# 2. 结合远程：朝附近敌人顺手投掷旋转穿透飞斧补刀
	if far_target != null:
		var throw_dir: Vector2 = (far_target.global_position - global_position).normalized()
		var thrown_dmg: int = calc_damage(THROWN_DAMAGES[idx] + bonus * 0.6)
		var count: int = THROWN_COUNTS[idx]
		var rng_dist: float = THROWN_RANGES[idx]
		var step: float = deg_to_rad(14.0)
		var start_ang: float = -step * float(count - 1) * 0.5
		for i in range(count):
			var d: Vector2 = throw_dir.rotated(start_ang + step * float(i))
			var axe: Area2D = THROWN_AXE_SCENE.instantiate()
			axe.global_position = global_position + d * 8.0
			axe.setup(d, thrown_dmg, rng_dist, 240.0, 0.92, tex, col, 70.0 * kb_mult, b_dur, 4)
			container.add_child(axe)
		RogueAudio.play("throw", -9.0, 1.05, 0.08)

	return true


func _get_facing_dir() -> Vector2:
	var player := get_tree().get_first_node_in_group("player")
	# 电脑端跟随鼠标朝向，手机端回退为移动朝向
	if player != null and player.has_method("get_aim_dir"):
		return (player.call("get_aim_dir") as Vector2).normalized()
	if player != null and player.get("facing_dir") != null:
		var fd: Vector2 = player.get("facing_dir") as Vector2
		if fd.length_squared() > 0.01:
			return fd.normalized()
	return Vector2.RIGHT
