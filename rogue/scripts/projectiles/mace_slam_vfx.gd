extends Node2D
class_name MaceSlamVfx
## 震荡重锤（兼任沉重碎星神锤天降粉碎砸击）：高举下砸触发全圈近战冲击波 + 内圈暴击 + 进化二段余震

const MACE_TEX: Texture2D = preload("res://assets/textures/items/mace.png")
const STARFALL_MACE_TEX: Texture2D = preload("res://assets/textures/items/starfall_mace.png")
const CORE_TEX: Texture2D = preload("res://assets/textures/items/heavy_core.png")

var damage: int = 24
var radius: float = 48.0
var center_bonus_ratio: float = 0.50
var knockback_force: float = 195.0
var starfall_mode: bool = false

var _phase: float = 0.0
var _slammed: bool = false
var _aftershock_done: bool = false
var _slam_timer: float = 0.0
var _sprite: Sprite2D = null
var _core_sprite: Sprite2D = null


func setup(target_pos: Vector2, dmg: int, slam_radius: float, center_ratio: float = 0.50, kb: float = 195.0, is_starfall: bool = false) -> void:
	global_position = target_pos
	damage = dmg
	radius = slam_radius
	center_bonus_ratio = center_ratio
	knockback_force = kb
	starfall_mode = is_starfall


func _ready() -> void:
	z_index = 10
	_sprite = Sprite2D.new()
	_sprite.texture = STARFALL_MACE_TEX if starfall_mode else MACE_TEX
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var s: float = 1.45 if starfall_mode else 1.30
	_sprite.scale = Vector2(s, s)
	_sprite.position = Vector2(0.0, -48.0)
	_sprite.rotation = deg_to_rad(-25.0)
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if not _slammed:
		_phase += delta / 0.14
		var t: float = clampf(_phase, 0.0, 1.0)
		var ease_t: float = t * t * t
		if _sprite != null:
			_sprite.position = Vector2(0.0, lerpf(-48.0, 0.0, ease_t))
			_sprite.rotation = lerpf(deg_to_rad(-25.0), deg_to_rad(18.0), ease_t)
		queue_redraw()
		if t >= 1.0:
			_do_slam()
		return

	_slam_timer += delta
	if _sprite != null:
		_sprite.modulate.a = clampf(1.0 - (_slam_timer / 0.25), 0.0, 1.0)
	if _core_sprite != null:
		var cp: float = clampf(_slam_timer / 0.34, 0.0, 1.0)
		_core_sprite.scale = Vector2.ONE * lerpf(1.25, 0.72, cp)
		_core_sprite.modulate.a = 1.0 - cp
	if starfall_mode and not _aftershock_done and _slam_timer >= 0.14:
		_aftershock_done = true
		var sec_dmg: int = maxi(4, roundi(float(damage) * 0.48))
		WeaponBase.deal_radial_damage(get_tree(), global_position, radius * 1.24, sec_dmg, knockback_force * 0.72, Color(0.86, 0.56, 1.0), "melee_lightning")
	queue_redraw()
	if _slam_timer >= 0.36:
		queue_free()


func _do_slam() -> void:
	_slammed = true
	_slam_timer = 0.0
	RogueAudio.play("mace_smash", -7.0, 0.92 if starfall_mode else 1.05, 0.08)
	RogueState.trigger_camera_shake.emit(4.8 if starfall_mode else 3.2)

	if starfall_mode:
		_core_sprite = Sprite2D.new()
		_core_sprite.texture = CORE_TEX
		_core_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_core_sprite.scale = Vector2(1.25, 1.25)
		_core_sprite.modulate = Color(0.85, 0.95, 1.0, 1.0)
		add_child(_core_sprite)

	var dmg_kind: String = "melee_lightning" if starfall_mode else "melee"
	var main_col: Color = Color(0.95, 0.65, 1.0) if starfall_mode else Color(1.0, 0.88, 0.45)
	var hits: Array[Node] = WeaponBase.deal_radial_damage(get_tree(), global_position, radius, damage, knockback_force, main_col, dmg_kind)
	var inner_r2: float = (radius * 0.56) * (radius * 0.56)
	var bonus_dmg: int = maxi(2, roundi(float(damage) * center_bonus_ratio))
	for h in hits:
		if is_instance_valid(h) and h.get("is_dead") != true and global_position.distance_squared_to(h.global_position) <= inner_r2:
			h.take_damage(bonus_dmg, Vector2.ZERO, Color(1.0, 0.92, 0.28), dmg_kind)


func _draw() -> void:
	if not _slammed:
		var warn_col: Color = Color(0.85, 0.45, 1.0, 0.35) if starfall_mode else Color(0.95, 0.82, 0.35, 0.28)
		draw_circle(Vector2.ZERO, radius * _phase * 0.65, warn_col)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(warn_col.r, warn_col.g, warn_col.b, 0.65), 1.4)
		return

	var prog: float = clampf(_slam_timer / 0.36, 0.0, 1.0)
	var alpha: float = 1.0 - prog
	var ring_r: float = radius * lerpf(0.45, 1.15 if starfall_mode else 1.04, prog)
	var fill_c: Color = Color(0.75, 0.35, 1.0, 0.32 * alpha) if starfall_mode else Color(0.95, 0.78, 0.28, 0.30 * alpha)
	var arc_c: Color = Color(1.0, 0.72, 1.0, 0.88 * alpha) if starfall_mode else Color(1.0, 0.92, 0.45, 0.86 * alpha)
	draw_circle(Vector2.ZERO, ring_r, fill_c)
	draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 28, arc_c, 2.6)
	draw_arc(Vector2.ZERO, radius * 0.56, 0.0, TAU, 20, Color(1.0, 0.96, 0.55, 0.65 * alpha), 1.5)
	if starfall_mode and _aftershock_done:
		var a_r: float = radius * 1.24 * clampf((_slam_timer - 0.14) / 0.22, 0.2, 1.0)
		draw_arc(Vector2.ZERO, a_r, 0.0, TAU, 28, Color(0.70, 0.45, 1.0, 0.75 * alpha), 2.0)
