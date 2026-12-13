extends WeaponBase
## 重制武器：烈焰火轮阵（周身灼烧内环 + 环绕公转烈焰棒实体近战撞击，均判定为 melee）

const BLAZE_TEX: Texture2D = preload("res://assets/textures/items/blaze_rod.png")

const COOLDOWNS: Array[float] = [0.55, 0.50, 0.45, 0.40, 0.35]
const DAMAGES: Array[float] = [4.0, 6.0, 8.0, 11.0, 14.0]
const RADII: Array[float] = [30.0, 35.0, 40.0, 45.0, 52.0]
const KNOCKBACKS: Array[float] = [38.0, 44.0, 50.0, 58.0, 68.0]
const ORB_COUNTS: Array[int] = [2, 2, 3, 3, 4]
const ORB_DAMAGES: Array[float] = [9.0, 13.0, 17.0, 22.0, 28.0]

var _aura_area: Area2D = null
var _aura_shape: CircleShape2D = null
var _pulse_phase: float = 0.0
var _orbit_angle: float = 0.0
var _orb_nodes: Array[Area2D] = []
var _orb_hit_cooldowns: Dictionary = {}


func _ready() -> void:
	z_index = -1
	_aura_area = Area2D.new()
	_aura_area.collision_layer = RogueState.LAYER_PLAYER_PROJECTILE
	_aura_area.collision_mask = RogueState.LAYER_ENEMY
	var col := CollisionShape2D.new()
	_aura_shape = CircleShape2D.new()
	_aura_shape.radius = RADII[0]
	col.shape = _aura_shape
	_aura_area.add_child(col)
	add_child(_aura_area)
	RogueState.stats_changed.connect(_sync_orbit_and_radius)
	_sync_orbit_and_radius()


func _on_level_updated() -> void:
	_sync_orbit_and_radius()


func _sync_orbit_and_radius() -> void:
	if not is_inside_tree() or _aura_shape == null:
		return
	var idx: int = mini(weapon_level - 1, RADII.size() - 1)
	_aura_shape.radius = calc_area(RADII[idx])
	var target_orbs: int = ORB_COUNTS[idx]
	while _orb_nodes.size() < target_orbs:
		_orb_nodes.append(_create_orb_node())
	while _orb_nodes.size() > target_orbs:
		var removed: Area2D = _orb_nodes.pop_back()
		if is_instance_valid(removed):
			removed.queue_free()


func _create_orb_node() -> Area2D:
	var area := Area2D.new()
	area.collision_layer = RogueState.LAYER_PLAYER_PROJECTILE
	area.collision_mask = RogueState.LAYER_ENEMY
	var col := CollisionShape2D.new()
	var shp := CircleShape2D.new()
	shp.radius = 11.5
	col.shape = shp
	area.add_child(col)
	var spr := Sprite2D.new()
	spr.name = "RodSprite"
	spr.texture = BLAZE_TEX
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(1.05, 1.05)
	spr.rotation = -PI * 0.25
	area.add_child(spr)
	add_child(area)
	return area


func _process(delta: float) -> void:
	if RogueState.is_game_over:
		return
	_pulse_phase += delta * 4.5
	_orbit_angle += delta * 3.10
	_update_orbiting_rods(delta)
	queue_redraw()
	super._process(delta)


func _update_orbiting_rods(_delta: float) -> void:
	if _orb_nodes.is_empty():
		return
	var idx: int = mini(weapon_level - 1, RADII.size() - 1)
	var orbit_r: float = calc_area(RADII[idx]) * 1.14
	var orb_dmg: int = calc_damage(ORB_DAMAGES[idx])
	var now_t: float = RogueState.elapsed_time
	var count: int = _orb_nodes.size()

	for i in range(count):
		var orb: Area2D = _orb_nodes[i]
		if not is_instance_valid(orb):
			continue
		var ang: float = _orbit_angle + (TAU / float(count)) * float(i)
		var pose: Dictionary = WeaponBase.calc_blaze_orbit_pose(ang, _pulse_phase, i, count, orbit_r)
		orb.position = pose["pos"] as Vector2
		orb.rotation = 0.0
		orb.z_index = int(pose["z"])
		var spr: Sprite2D = orb.get_node_or_null("RodSprite") as Sprite2D
		if spr != null:
			var sc: float = 1.05 * float(pose["scale"])
			var br: float = float(pose["bright"])
			spr.position = Vector2(0.0, float(pose["bob_y"]))
			spr.rotation = -PI * 0.25 + float(pose["sway"])
			spr.scale = Vector2(sc, sc)
			spr.modulate = Color(br, br, br, 1.0)
		for body in orb.get_overlapping_bodies():
			if not is_instance_valid(body) or (not body.is_in_group("enemy") and not body.is_in_group("destructible")) or body.get("is_dead") == true:
				continue
			var iid: int = body.get_instance_id()
			if float(_orb_hit_cooldowns.get(iid, -1.0)) > now_t:
				continue
			_orb_hit_cooldowns[iid] = now_t + 0.30
			if body.has_method("take_damage"):
				var push: Vector2 = (body.global_position - global_position).normalized() * 72.0
				body.take_damage(orb_dmg, push, Color(1.0, 0.72, 0.24), "melee")

	if _orb_hit_cooldowns.size() > 64:
		var clean: Dictionary = {}
		for k: int in _orb_hit_cooldowns.keys():
			if float(_orb_hit_cooldowns[k]) > now_t:
				clean[k] = _orb_hit_cooldowns[k]
		_orb_hit_cooldowns = clean


func _get_cooldown() -> float:
	var idx: int = mini(weapon_level - 1, COOLDOWNS.size() - 1)
	return COOLDOWNS[idx] * RogueState.cooldown_mult


func _try_fire() -> bool:
	if _aura_area == null:
		return false
	var bodies: Array[Node2D] = _aura_area.get_overlapping_bodies()
	if bodies.is_empty():
		return false

	var idx: int = mini(weapon_level - 1, DAMAGES.size() - 1)
	var dmg: int = calc_damage(DAMAGES[idx])
	var knock: float = KNOCKBACKS[idx]
	var hit_any: bool = false

	for body in bodies:
		if not is_instance_valid(body) or (not body.is_in_group("enemy") and not body.is_in_group("destructible")) or body.get("is_dead") == true:
			continue
		if body.has_method("take_damage"):
			var push: Vector2 = (body.global_position - global_position).normalized() * knock
			if body.take_damage(dmg, push, Color(1.0, 0.58, 0.22), "melee"):
				hit_any = true
	return hit_any


func _draw() -> void:
	var idx: int = mini(weapon_level - 1, RADII.size() - 1)
	var r: float = calc_area(RADII[idx])
	var pulse: float = 0.88 + 0.12 * sin(_pulse_phase)
	draw_circle(Vector2.ZERO, r * pulse, Color(1.0, 0.42, 0.10, 0.16))
	draw_arc(Vector2.ZERO, r * pulse, 0.0, TAU, 28, Color(1.0, 0.65, 0.18, 0.58), 1.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.78))
	draw_arc(Vector2.ZERO, r * 1.14, 0.0, TAU, 32, Color(1.0, 0.78, 0.28, 0.24), 1.1)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for orb: Area2D in _orb_nodes:
		if is_instance_valid(orb):
			draw_circle(orb.position + Vector2(0.0, 5.0), 4.0, Color(1.0, 0.48, 0.12, 0.28))
	for i in range(4):
		var ang: float = _pulse_phase * 0.85 + float(i) * (TAU * 0.25)
		var spark_pos: Vector2 = Vector2.from_angle(ang) * (r * 0.86)
		draw_circle(spark_pos, 1.7, Color(1.0, 0.88, 0.36, 0.78))
