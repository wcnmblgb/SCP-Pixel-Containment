extends WeaponBase
## 进化超武：幽匿魂火共振（烈焰火轮阵 Lv.5 + 回响声波 Lv.5），苍蓝魂火护体兼正交四线穿甲声波（全 melee）

const SOUL_FLAME_SHEET: Texture2D = preload("res://assets/textures/particles/soul_flame_sheet.png")
const SOUL_LANTERN_TEX: Texture2D = preload("res://assets/textures/items/soul_lantern.png")

const AURA_COOLDOWN: float = 0.30
const BASE_AURA_RADIUS: float = 68.0
const ORB_COUNT: int = 6

var _aura_area: Area2D = null
var _aura_shape: CircleShape2D = null
var _pulse_phase: float = 0.0
var _orbit_angle: float = 0.0
var _sonic_timer: float = 0.25
var _sonic_flip: bool = false
var _orb_nodes: Array[Area2D] = []
var _orb_sprites: Array[Sprite2D] = []
var _orb_hit_cds: Dictionary = {}


func _ready() -> void:
	z_index = -1
	_aura_area = Area2D.new()
	_aura_area.collision_layer = RogueState.LAYER_PLAYER_PROJECTILE
	_aura_area.collision_mask = RogueState.LAYER_ENEMY
	var col := CollisionShape2D.new()
	_aura_shape = CircleShape2D.new()
	_aura_shape.radius = calc_area(BASE_AURA_RADIUS)
	col.shape = _aura_shape
	_aura_area.add_child(col)
	add_child(_aura_area)

	for i in range(ORB_COUNT):
		var orb := _create_soul_orb(i)
		_orb_nodes.append(orb)
	RogueState.stats_changed.connect(_sync_radius)


func _sync_radius() -> void:
	if _aura_shape != null:
		_aura_shape.radius = calc_area(BASE_AURA_RADIUS)


func _create_soul_orb(idx: int) -> Area2D:
	var area := Area2D.new()
	area.collision_layer = RogueState.LAYER_PLAYER_PROJECTILE
	area.collision_mask = RogueState.LAYER_ENEMY
	var col := CollisionShape2D.new()
	var shp := CircleShape2D.new()
	shp.radius = 13.5
	col.shape = shp
	area.add_child(col)

	var spr := Sprite2D.new()
	spr.texture = SOUL_FLAME_SHEET if idx % 2 == 0 else SOUL_LANTERN_TEX
	if idx % 2 == 0:
		spr.hframes = 11
		spr.vframes = 1
		spr.scale = Vector2(1.45, 1.45)
	else:
		spr.scale = Vector2(1.0, 1.0)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	area.add_child(spr)
	_orb_sprites.append(spr)
	add_child(area)
	return area


func _process(delta: float) -> void:
	if RogueState.is_game_over:
		return
	_pulse_phase += delta * 5.2
	_orbit_angle += delta * 3.85
	_update_soul_orbs()
	_update_sonic_cross(delta)
	queue_redraw()
	super._process(delta)


func _update_soul_orbs() -> void:
	var orbit_r: float = calc_area(BASE_AURA_RADIUS) * 1.18
	var orb_dmg: int = calc_damage(38.0)
	var now_t: float = RogueState.elapsed_time
	var frame_i: int = int(_pulse_phase * 2.2) % 11

	for i in range(_orb_nodes.size()):
		var orb: Area2D = _orb_nodes[i]
		if not is_instance_valid(orb):
			continue
		var ang: float = _orbit_angle + (TAU / float(ORB_COUNT)) * float(i)
		var pose: Dictionary = WeaponBase.calc_blaze_orbit_pose(ang, _pulse_phase, i, ORB_COUNT, orbit_r)
		orb.position = pose["pos"] as Vector2
		orb.z_index = int(pose["z"])
		var spr: Sprite2D = _orb_sprites[i]
		if is_instance_valid(spr):
			var base_s: float = 1.45 if (i % 2 == 0) else 1.0
			var sc: float = base_s * float(pose["scale"])
			var br: float = float(pose["bright"])
			spr.position = Vector2(0.0, float(pose["bob_y"]))
			spr.rotation = float(pose["sway"])
			spr.scale = Vector2(sc, sc)
			spr.modulate = Color(br, br, br, 1.0)
			if spr.hframes > 1:
				spr.frame = (frame_i + i * 2) % 11
		for body in orb.get_overlapping_bodies():
			if not is_instance_valid(body) or (not body.is_in_group("enemy") and not body.is_in_group("destructible")) or body.get("is_dead") == true:
				continue
			var iid: int = body.get_instance_id()
			if float(_orb_hit_cds.get(iid, -1.0)) > now_t:
				continue
			_orb_hit_cds[iid] = now_t + 0.26
			if body.has_method("take_damage"):
				var push: Vector2 = (body.global_position - global_position).normalized() * 88.0
				body.take_damage(orb_dmg, push, Color(0.45, 0.94, 1.0), "melee")


func _update_sonic_cross(delta: float) -> void:
	_sonic_timer -= delta
	if _sonic_timer > 0.0:
		return
	if find_nearest_enemy(360.0) == null:
		_sonic_timer = 0.18
		return
	_sonic_timer = 1.35 * RogueState.cooldown_mult
	var base_ang: float = deg_to_rad(45.0) if _sonic_flip else 0.0
	_sonic_flip = not _sonic_flip
	var length: float = calc_area(380.0)
	var width: float = calc_area(52.0)
	var dmg: int = calc_damage(76.0)
	var container: Node = get_projectiles_container()
	if container == null:
		return
	for k in range(4):
		var dir: Vector2 = Vector2.from_angle(base_ang + float(k) * (TAU * 0.25))
		var beam := SonicBoomBeam.new()
		beam.setup(global_position, dir, length, width, dmg, 175.0, 0.08, true)
		container.add_child(beam)


func _get_cooldown() -> float:
	return AURA_COOLDOWN * RogueState.cooldown_mult


func _try_fire() -> bool:
	if _aura_area == null:
		return false
	var bodies: Array[Node2D] = _aura_area.get_overlapping_bodies()
	if bodies.is_empty():
		return false
	var dmg: int = calc_damage(20.0)
	var hit_any: bool = false
	for body in bodies:
		if not is_instance_valid(body) or (not body.is_in_group("enemy") and not body.is_in_group("destructible")) or body.get("is_dead") == true:
			continue
		if body.has_method("take_damage"):
			var push: Vector2 = (body.global_position - global_position).normalized() * 78.0
			if body.take_damage(dmg, push, Color(0.45, 0.94, 1.0), "melee"):
				hit_any = true
	return hit_any


func _draw() -> void:
	var r: float = calc_area(BASE_AURA_RADIUS)
	var pulse: float = 0.90 + 0.10 * sin(_pulse_phase)
	draw_circle(Vector2.ZERO, r * pulse, Color(0.18, 0.72, 0.92, 0.16))
	draw_arc(Vector2.ZERO, r * pulse, 0.0, TAU, 32, Color(0.42, 0.95, 1.0, 0.68), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.78))
	draw_arc(Vector2.ZERO, r * 1.18, 0.0, TAU, 36, Color(0.32, 0.85, 1.0, 0.30), 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for orb: Area2D in _orb_nodes:
		if is_instance_valid(orb):
			draw_circle(orb.position + Vector2(0.0, 5.0), 4.2, Color(0.32, 0.88, 1.0, 0.30))
