extends Node2D
class_name SonicBoomBeam
## 回响声波贯通光束（兼任幽匿魂火共振音爆）：蓄能后沿直线绽放 1.21.11 原版监守者声波圈并结算全穿透近战伤害

const SONIC_SHEET: Texture2D = preload("res://assets/textures/particles/sonic_boom_sheet.png")

var direction: Vector2 = Vector2.RIGHT
var beam_length: float = 250.0
var beam_half_width: float = 18.0
var damage: int = 24
var knockback_force: float = 165.0
var charge_time: float = 0.16
var soul_mode: bool = false

var _timer: float = 0.0
var _fired: bool = false
var _ring_sprites: Array[Sprite2D] = []


func setup(origin_pos: Vector2, dir: Vector2, p_length: float, p_width: float, dmg: int, kb: float = 165.0, p_charge: float = 0.16, is_soul: bool = false) -> void:
	global_position = origin_pos
	direction = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	beam_length = p_length
	beam_half_width = maxf(10.0, p_width * 0.5)
	damage = dmg
	knockback_force = kb
	charge_time = p_charge
	soul_mode = is_soul


func _ready() -> void:
	z_index = 9
	if charge_time <= 0.0:
		_fire_beam()


func _physics_process(delta: float) -> void:
	_timer += delta
	if not _fired:
		queue_redraw()
		if _timer >= charge_time:
			_fire_beam()
		return

	var elapsed: float = _timer - charge_time
	for i in range(_ring_sprites.size()):
		var spr: Sprite2D = _ring_sprites[i]
		if not is_instance_valid(spr):
			continue
		var local_t: float = elapsed - 0.012 * float(i)
		if local_t < 0.0:
			spr.visible = false
			continue
		spr.visible = true
		var frame_idx: int = int((local_t / 0.36) * 16.0)
		if frame_idx >= 16:
			spr.visible = false
		else:
			spr.frame = frame_idx

	queue_redraw()
	if elapsed >= 0.48:
		queue_free()


func _fire_beam() -> void:
	_fired = true
	RogueAudio.play("sonic_boom", -8.0, 1.12 if soul_mode else 1.0, 0.08)
	RogueState.trigger_camera_shake.emit(3.2)

	var step_px: float = 28.0
	var count: int = maxi(3, int(floor(beam_length / step_px)))
	var ring_scale: float = clampf((beam_half_width * 2.15) / 32.0, 0.9, 2.2)
	for i in range(count):
		var spr := Sprite2D.new()
		spr.texture = SONIC_SHEET
		spr.hframes = 16
		spr.vframes = 1
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.position = direction * (18.0 + step_px * float(i))
		spr.rotation = direction.angle()
		spr.scale = Vector2(ring_scale, ring_scale)
		spr.modulate = Color(0.58, 0.94, 1.0) if soul_mode else Color(0.75, 0.98, 1.0)
		spr.visible = false
		add_child(spr)
		_ring_sprites.append(spr)

	var perp: Vector2 = direction.orthogonal()
	var targets: Array[Node] = get_tree().get_nodes_in_group("enemy")
	targets.append_array(get_tree().get_nodes_in_group("destructible"))
	var hit_col: Color = Color(0.45, 0.94, 1.0) if soul_mode else Color(0.28, 0.88, 0.95)
	for target in targets:
		if not is_instance_valid(target) or target.get("is_dead") == true:
			continue
		var rel: Vector2 = target.global_position - global_position
		var along: float = rel.dot(direction)
		if along < -12.0 or along > beam_length + 14.0:
			continue
		var dist_perp: float = absf(rel.dot(perp))
		if dist_perp <= beam_half_width + 10.0 and target.has_method("take_damage"):
			target.take_damage(damage, direction * knockback_force, hit_col, "melee")


func _draw() -> void:
	if not _fired:
		var prog: float = clampf(_timer / maxf(0.01, charge_time), 0.0, 1.0)
		var end_pt: Vector2 = direction * beam_length
		draw_line(Vector2.ZERO, end_pt, Color(0.25, 0.85, 0.95, 0.35 + 0.35 * prog), 2.5)
		draw_circle(Vector2.ZERO, 9.0 * (1.0 - prog * 0.4), Color(0.45, 0.96, 1.0, 0.65))
		return

	var after: float = _timer - charge_time
	if after < 0.25:
		var alpha: float = 1.0 - (after / 0.25)
		draw_line(Vector2.ZERO, direction * beam_length, Color(0.45, 0.96, 1.0, 0.42 * alpha), beam_half_width * 0.65)
