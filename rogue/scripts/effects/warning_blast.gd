extends Node2D
## 范围预警轰炸节点：地面先绘制倒计时收缩警示圆，到达时引爆并对圈内玩家造成范围伤害

const EXPLOSION_WAVE_SCRIPT: Script = preload("res://rogue/scripts/effects/explosion_wave.gd")

var blast_radius: float = 42.0
var delay_time: float = 0.95
var damage: int = 5
var ring_color: Color = Color(1.0, 0.16, 0.22)
var _elapsed: float = 0.0
var _detonated: bool = false


func setup(radius: float, delay: float, dmg: int, col: Color = Color(1.0, 0.16, 0.22)) -> void:
	blast_radius = radius
	delay_time = delay
	damage = dmg
	ring_color = col


func _ready() -> void:
	add_to_group("enemy_attack")


func _process(delta: float) -> void:
	if _detonated:
		return
	if RogueState.is_game_over or RogueState.boss_victory_pending:
		queue_free()
		return
	if RogueState.enemy_freeze_timer > 0.0:
		return

	_elapsed += delta
	queue_redraw()
	if _elapsed >= delay_time:
		_detonate()


func _draw() -> void:
	var t: float = clampf(_elapsed / maxf(0.05, delay_time), 0.0, 1.0)
	# 敌方高危轰炸靶圈：暗黑红底 + 旋转分段赤红警示外环 + 从外向内急促收缩锁定环 + 中心危险 X 标（与我方重锤扩散圆彻底区分）
	draw_circle(Vector2.ZERO, blast_radius, Color(0.12, 0.02, 0.04, 0.30 + 0.18 * t))
	var seg_count: int = 8
	var seg_span: float = TAU / float(seg_count)
	var rot_off: float = _elapsed * 1.35
	for i in range(seg_count):
		var a0: float = rot_off + float(i) * seg_span + 0.08
		var a1: float = rot_off + float(i + 1) * seg_span - 0.08
		draw_arc(Vector2.ZERO, blast_radius, a0, a1, 5, Color(ring_color.r, ring_color.g, ring_color.b, 0.92), 2.3)

	var lock_r: float = maxf(2.5, blast_radius * (1.0 - t))
	var pulse_w: float = 1.6 + 1.2 * t
	draw_arc(Vector2.ZERO, lock_r, 0.0, TAU, 24, Color(1.0, 0.42, 0.32, 0.94), pulse_w)

	var x_sz: float = 6.5 + 2.5 * sin(t * TAU * 2.5)
	var x_col := Color(1.0, 0.22, 0.26, 0.65 + 0.35 * t)
	draw_line(Vector2(-x_sz, -x_sz), Vector2(x_sz, x_sz), x_col, 2.0)
	draw_line(Vector2(x_sz, -x_sz), Vector2(-x_sz, x_sz), x_col, 2.0)
	if t > 0.78:
		draw_circle(Vector2.ZERO, blast_radius * 0.96, Color(1.0, 0.14, 0.18, 0.22 * ((t - 0.78) / 0.22)))


func _detonate() -> void:
	if _detonated or RogueState.is_game_over or RogueState.boss_victory_pending:
		queue_free()
		return
	_detonated = true
	RogueAudio.play("explode", -7.0, 1.15, 0.08)
	RogueState.trigger_camera_shake.emit(4.5)

	var effects := get_tree().get_first_node_in_group("effects_container")
	if effects == null:
		effects = get_tree().current_scene
	if effects != null:
		var wave := Node2D.new()
		wave.set_script(EXPLOSION_WAVE_SCRIPT)
		wave.global_position = global_position
		wave.z_index = 25
		effects.add_child(wave)
		wave.setup(blast_radius, Color(0.95, 0.16, 0.28), Color(1.0, 0.44, 0.36))

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player):
		if global_position.distance_squared_to(player.global_position) <= blast_radius * blast_radius:
			if player.has_method("apply_explosion_damage"):
				player.apply_explosion_damage(damage, global_position)
	queue_free()
