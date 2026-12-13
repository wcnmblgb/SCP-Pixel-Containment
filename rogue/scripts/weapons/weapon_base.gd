extends Node2D
class_name WeaponBase
## 模块化武器基类：提供索敌、容器定位、冷却与伤害倍率计算

var weapon_level: int = 1
var _cooldown_timer: float = 0.0
var _burst_queue: Array[Dictionary] = []


func set_weapon_level(lv: int) -> void:
	weapon_level = maxi(1, lv)
	_on_level_updated()


func _on_level_updated() -> void:
	pass


func _process(delta: float) -> void:
	if RogueState.is_game_over:
		return
	_process_bursts(delta)
	_cooldown_timer -= delta
	if _cooldown_timer <= 0.0:
		if _try_fire():
			_cooldown_timer = _get_cooldown()
		else:
			_cooldown_timer = 0.15  # 附近暂无目标时短间隔重检


## 武器局部安全的延迟发射调度：节点销毁时自动作废，杜绝跨定时器 Lambda 捕获已释放节点报错
func schedule_burst(delay: float, callback: Callable) -> void:
	if not is_inside_tree() or RogueState.is_game_over or not callback.is_valid():
		return
	if delay <= 0.0:
		callback.call()
		return
	_burst_queue.append({"delay": delay, "cb": callback})


func _exit_tree() -> void:
	_burst_queue.clear()


func clear_pending_bursts() -> void:
	_burst_queue.clear()


func _process_bursts(delta: float) -> void:
	if _burst_queue.is_empty():
		return
	if not is_inside_tree() or RogueState.is_game_over:
		_burst_queue.clear()
		return
	var remain: Array[Dictionary] = []
	for entry: Dictionary in _burst_queue:
		var t: float = float(entry["delay"]) - delta
		if t <= 0.0:
			var cb: Callable = entry["cb"]
			if is_inside_tree() and not RogueState.is_game_over and cb.is_valid():
				cb.call()
		else:
			entry["delay"] = t
			remain.append(entry)
	if not is_inside_tree() or RogueState.is_game_over:
		_burst_queue.clear()
	else:
		_burst_queue = remain


## 通过实例ID安全追踪仍存活的目标坐标，目标已消亡时平滑回退到预设坐标
static func resolve_target_pos(target_id: int, fallback_pos: Vector2) -> Vector2:
	var obj: Object = instance_from_id(target_id)
	if obj != null and is_instance_valid(obj) and obj.get("is_dead") != true and obj is Node2D:
		return (obj as Node2D).global_position
	return fallback_pos


func _try_fire() -> bool:
	return false


func _get_cooldown() -> float:
	return 1.0 * RogueState.cooldown_mult


func calc_damage(base_damage: float) -> int:
	if base_damage <= 0.0:
		return 0
	return maxi(1, roundi(base_damage * RogueState.damage_mult))


func calc_area(base_radius: float) -> float:
	return base_radius * RogueState.area_mult


## 收集视野内全部存活敌人，可按距离由近到远或按当前血量由高到低排序
func find_enemies_in_range(max_range: float = 280.0, sort_by_hp_desc: bool = false, sort_by_dist_asc: bool = false) -> Array[Node2D]:
	var result: Array[Node2D] = []
	var max_d2: float = max_range * max_range
	var origin: Vector2 = global_position
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e.get("is_dead") == true:
			continue
		if origin.distance_squared_to(e.global_position) <= max_d2:
			result.append(e as Node2D)
	if sort_by_hp_desc and result.size() > 1:
		result.sort_custom(func(a: Node2D, b: Node2D) -> bool:
			return int(a.get("hp")) > int(b.get("hp"))
		)
	elif sort_by_dist_asc and result.size() > 1:
		result.sort_custom(func(a: Node2D, b: Node2D) -> bool:
			return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position)
		)
	return result


## 搜寻附近被周围同伴包围最密集的核心敌人节点，用于风弹与重锤自动索敌
func find_dense_cluster_target(search_range: float = 250.0, cluster_radius: float = 64.0) -> Node2D:
	var cands: Array[Node2D] = find_enemies_in_range(search_range)
	if cands.is_empty():
		return null
	var cr2: float = cluster_radius * cluster_radius
	var best: Node2D = cands[0]
	var best_score: float = -1.0
	var check_cap: int = mini(cands.size(), 18)
	for i in range(check_cap):
		var pivot: Node2D = cands[i]
		var neighbors: int = 0
		for other: Node2D in cands:
			if pivot.global_position.distance_squared_to(other.global_position) <= cr2:
				neighbors += 1
		var dist_penalty: float = pivot.global_position.distance_to(global_position) * 0.008
		var score: float = float(neighbors) - dist_penalty
		if score > best_score:
			best_score = score
			best = pivot
	return best


## 统一圆形范围伤害结算，供各武器与投射物共用以消除重复遍历逻辑
static func deal_radial_damage(tree: SceneTree, center: Vector2, radius: float, dmg: int, knock_force: float, color: Color, dmg_kind: String = "melee", include_destructibles: bool = true) -> Array[Node]:
	var hit_nodes: Array[Node] = []
	if tree == null:
		return hit_nodes
	var r2: float = radius * radius
	var targets: Array[Node] = tree.get_nodes_in_group("enemy")
	if include_destructibles:
		targets.append_array(tree.get_nodes_in_group("destructible"))
	for target in targets:
		if not is_instance_valid(target) or target.get("is_dead") == true:
			continue
		if center.distance_squared_to(target.global_position) <= r2 and target.has_method("take_damage"):
			var push_dir: Vector2 = (target.global_position - center)
			var push: Vector2 = (push_dir.normalized() * knock_force) if push_dir.length_squared() > 0.01 else Vector2.ZERO
			if target.take_damage(dmg, push, color, dmg_kind):
				hit_nodes.append(target)
	return hit_nodes


## 计算 MC 烈焰人风格的 2.5D 竖立环绕位姿（椭圆透视轨道 + 上下浮动高度 + 前后层遮挡与景深缩放）
static func calc_blaze_orbit_pose(angle: float, bob_phase: float, index: int, count: int, orbit_radius: float) -> Dictionary:
	var sin_a: float = sin(angle)
	var depth: float = (sin_a + 1.0) * 0.5
	return {
		"pos": Vector2(cos(angle) * orbit_radius, sin_a * orbit_radius * 0.78),
		"bob_y": -5.0 + sin(bob_phase * 1.15 + float(index) * (TAU / float(maxi(1, count)))) * 4.5,
		"z": 4 if sin_a >= 0.0 else 0,
		"scale": lerpf(0.88, 1.12, depth),
		"bright": lerpf(0.76, 1.04, depth),
		"sway": sin(bob_phase * 1.4 + float(index)) * 0.06,
	}


func get_projectiles_container() -> Node:
	var c := get_tree().get_first_node_in_group("projectiles_container")
	if c != null:
		return c
	return get_tree().current_scene


func find_nearest_enemy(max_range: float = 280.0) -> Node2D:
	var best: Node2D = null
	var best_d2: float = max_range * max_range
	var origin: Vector2 = global_position
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e):
			continue
		if e.get("is_dead") == true:
			continue
		var d2: float = origin.distance_squared_to(e.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = e as Node2D
	return best


func find_random_nearby_enemy(max_range: float = 200.0) -> Node2D:
	var candidates: Array[Node2D] = []
	var max_d2: float = max_range * max_range
	var origin: Vector2 = global_position
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e.get("is_dead") == true:
			continue
		if origin.distance_squared_to(e.global_position) <= max_d2:
			candidates.append(e as Node2D)
	if candidates.is_empty():
		return null
	return candidates[randi() % candidates.size()]
