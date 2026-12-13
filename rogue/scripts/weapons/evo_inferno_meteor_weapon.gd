extends WeaponBase
## 进化超武：炼狱熔岩陨爆（烈焰弹 Lv.5 + 智慧经验瓶 Lv.5）
## 向密集敌群齐射 4 发超巨型炽炎陨星，引发大范围高伤爆破并留存长效炼狱余烬火海

const FIREBALL_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/fireball.tscn")
const COOLDOWN: float = 0.82


func _get_cooldown() -> float:
	return COOLDOWN * RogueState.cooldown_mult


func _try_fire() -> bool:
	var candidates: Array[Node2D] = find_enemies_in_range(310.0)
	if candidates.is_empty():
		return false

	var dmg: int = calc_damage(62.0)
	var ember_dmg: int = calc_damage(18.0)
	var rad: float = calc_area(78.0)
	var pivot: Node2D = find_dense_cluster_target(290.0, rad)
	candidates.shuffle()
	if get_projectiles_container() == null:
		return false

	for i in range(4):
		var chosen: Node2D = pivot if (i == 0 and pivot != null) else candidates[i % candidates.size()]
		var delay: float = 0.05 * float(i)
		if delay <= 0.0:
			_launch_meteor(chosen.global_position, dmg, rad, ember_dmg)
		else:
			var cid: int = chosen.get_instance_id()
			var fallback: Vector2 = chosen.global_position
			schedule_burst(delay, func() -> void:
				if not is_inside_tree() or RogueState.is_game_over:
					return
				var dest: Vector2 = WeaponBase.resolve_target_pos(cid, fallback)
				_launch_meteor(dest, dmg, rad, ember_dmg)
			)
	return true


func _launch_meteor(dest: Vector2, dmg: int, rad: float, ember_dmg: int) -> void:
	if not is_inside_tree() or RogueState.is_game_over:
		return
	var container: Node = get_projectiles_container()
	if container == null or not is_instance_valid(container):
		return
	var dir: Vector2 = (dest - global_position).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	var fb: Area2D = FIREBALL_SCENE.instantiate()
	fb.global_position = global_position + dir * 10.0
	fb.speed = 290.0
	fb.setup(dir, dmg, rad, 2.4, ember_dmg, true)
	container.add_child(fb)
	RogueAudio.play("fireball", -8.0, 0.88, 0.08)
