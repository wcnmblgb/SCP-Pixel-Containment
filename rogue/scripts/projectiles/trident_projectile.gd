extends Area2D
class_name TridentProjectile
## 潮汐三叉戟（兼任雷霆激流圣戟投射物）：高速直线穿透后折返玩家手心，去回程各自结算一次穿刺伤害

const TRIDENT_TEX: Texture2D = preload("res://assets/textures/items/trident.png")

var owner_node: Node2D = null
var direction: Vector2 = Vector2.RIGHT
var speed: float = 330.0
var max_dist: float = 210.0
var damage: int = 15
var knockback_force: float = 78.0
var lightning_chance: float = 0.0
var lightning_damage: int = 0
var tint_color: Color = Color.WHITE

var _traveled: float = 0.0
var _returning: bool = false
var _pause_timer: float = 0.0
var _hit_out: Dictionary = {}
var _hit_ret: Dictionary = {}
var _sprite: Sprite2D = null
var _trail_points: PackedVector2Array = PackedVector2Array()


func setup(origin_owner: Node2D, dir: Vector2, p_speed: float, p_range: float, dmg: int, kb: float = 78.0, storm_chance: float = 0.0, storm_dmg: int = 0) -> void:
	owner_node = origin_owner
	direction = dir.normalized()
	speed = p_speed
	max_dist = p_range
	damage = dmg
	knockback_force = kb
	lightning_chance = storm_chance
	lightning_damage = storm_dmg
	tint_color = Color(0.75, 0.96, 1.0) if storm_chance > 0.0 else Color.WHITE


func _ready() -> void:
	collision_layer = RogueState.LAYER_PLAYER_PROJECTILE
	collision_mask = RogueState.LAYER_ENEMY
	z_index = 6

	var col := CollisionShape2D.new()
	var shp := CircleShape2D.new()
	shp.radius = 12.0 * clampf(RogueState.area_mult, 1.0, 1.35)
	col.shape = shp
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.texture = TRIDENT_TEX
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(1.0, 1.0)
	_sprite.modulate = tint_color
	# MC 物品栏贴图对角指向右上（约 -45 度），补偿旋转使其尖端精准朝飞行正方向
	_sprite.rotation = direction.angle() + deg_to_rad(45.0)
	add_child(_sprite)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _pause_timer > 0.0:
		_pause_timer -= delta
		queue_redraw()
		return

	if not _returning:
		var step: float = speed * delta
		global_position += direction * step
		_traveled += step
		if _traveled >= max_dist:
			_returning = true
			_pause_timer = 0.06
	else:
		var return_target: Vector2 = owner_node.global_position if is_instance_valid(owner_node) else global_position
		var to_owner: Vector2 = return_target - global_position
		var dist: float = to_owner.length()
		if dist <= 18.0:
			queue_free()
			return
		var ret_dir: Vector2 = to_owner / dist
		global_position += ret_dir * (speed * 1.18) * delta
		if _sprite != null:
			_sprite.rotation = ret_dir.angle() + deg_to_rad(45.0)

	_trail_points.append(global_position)
	if _trail_points.size() > 7:
		_trail_points.remove_at(0)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if not is_instance_valid(body) or body.get("is_dead") == true:
		return
	if not body.is_in_group("enemy") and not body.is_in_group("destructible"):
		return
	var iid: int = body.get_instance_id()
	var hit_dict: Dictionary = _hit_ret if _returning else _hit_out
	if hit_dict.has(iid):
		return
	hit_dict[iid] = true

	if body.has_method("take_damage"):
		var hit_col: Color = Color(0.55, 0.92, 1.0) if lightning_chance > 0.0 else Color(0.75, 0.96, 1.0)
		var applied: bool = bool(body.take_damage(damage, direction * (knockback_force if not _returning else -knockback_force * 0.5), hit_col, "projectile"))
		if applied:
			RogueAudio.play("trident_pierce", -11.0, 1.1 if _returning else 1.0, 0.1)
			if lightning_chance > 0.0 and lightning_damage > 0 and randf() < lightning_chance:
				_try_spawn_lightning(body)


func _try_spawn_lightning(target: Node2D) -> void:
	var now_t: float = RogueState.elapsed_time
	if float(target.get_meta("storm_cd", -1.0)) > now_t:
		return
	target.set_meta("storm_cd", now_t + 0.35)
	var strike_pos: Vector2 = target.global_position
	var zap_r: float = 42.0 * RogueState.area_mult
	WeaponBase.deal_radial_damage(get_tree(), strike_pos, zap_r, lightning_damage, 48.0, Color(0.65, 0.95, 1.0), "lightning")
	RogueAudio.play("trident_thunder", -9.0, 1.2, 0.12)
	var container := get_tree().get_first_node_in_group("projectiles_container")
	var parent: Node = container if container != null else get_tree().current_scene
	if parent == null or not is_instance_valid(parent):
		return
	var bolt := _LightningBoltVfx.new(strike_pos, zap_r)
	parent.add_child(bolt)


func _draw() -> void:
	if _trail_points.size() < 2:
		return
	var col_base: Color = Color(0.45, 0.90, 1.0) if lightning_chance > 0.0 else Color(0.35, 0.80, 0.96)
	for i in range(_trail_points.size() - 1):
		var a: float = float(i + 1) / float(_trail_points.size())
		var p1: Vector2 = to_local(_trail_points[i])
		var p2: Vector2 = to_local(_trail_points[i + 1])
		draw_line(p1, p2, Color(col_base.r, col_base.g, col_base.b, 0.52 * a), 2.2)


class _LightningBoltVfx extends Node2D:
	var _life: float = 0.18
	var _rad: float = 42.0
	var _segs: PackedVector2Array = PackedVector2Array()

	func _init(world_pos: Vector2, rad: float) -> void:
		global_position = world_pos
		_rad = rad
		z_index = 12
		var cur := Vector2(randf_range(-10.0, 10.0), -110.0)
		_segs.append(cur)
		for i in range(4):
			var t: float = float(i + 1) / 4.0
			cur = Vector2(randf_range(-10.0, 10.0) * (1.0 - t), lerpf(-110.0, 0.0, t))
			_segs.append(cur)

	func _process(delta: float) -> void:
		_life -= delta
		queue_redraw()
		if _life <= 0.0:
			queue_free()

	func _draw() -> void:
		var alpha: float = clampf(_life / 0.18, 0.0, 1.0)
		draw_circle(Vector2.ZERO, _rad * (0.45 + 0.55 * (1.0 - alpha)), Color(0.55, 0.92, 1.0, 0.25 * alpha))
		draw_arc(Vector2.ZERO, _rad, 0.0, TAU, 20, Color(0.75, 0.96, 1.0, 0.85 * alpha), 1.6)
		for i in range(_segs.size() - 1):
			draw_line(_segs[i], _segs[i + 1], Color(0.88, 0.98, 1.0, alpha), 3.0)
			draw_line(_segs[i], _segs[i + 1], Color(0.45, 0.85, 1.0, 0.65 * alpha), 6.0)
