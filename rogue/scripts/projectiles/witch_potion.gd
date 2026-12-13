extends Node2D
## 女巫抛射的飞溅毒/伤害药水：提前落地红紫警告圈，碎裂造成范围伤害并留短暂剧毒地面

const EXPLOSION_WAVE_SCRIPT: Script = preload("res://rogue/scripts/effects/explosion_wave.gd")

var start_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var impact_damage: int = 4
var radius: float = 34.0
var fly_time: float = 0.72
var puddle_duration: float = 2.6

var _fly_elapsed: float = 0.0
var _landed: bool = false
var _puddle_left: float = 2.6
var _poison_tick: float = 0.2
var _rot_phase: float = 0.0

@onready var bottle_sprite: Sprite2D = $BottleSprite


func setup(from_pos: Vector2, to_pos: Vector2, dmg: int = 4, r: float = 34.0, dur: float = 2.6) -> void:
	start_pos = from_pos
	var bnd: float = RogueState.ARENA_PLAYABLE_BOUND
	target_pos = Vector2(clampf(to_pos.x, -bnd, bnd), clampf(to_pos.y, -bnd, bnd))
	impact_damage = dmg
	radius = r
	puddle_duration = dur
	_puddle_left = dur
	global_position = target_pos
	if is_inside_tree():
		bottle_sprite.global_position = from_pos


func _ready() -> void:
	add_to_group("enemy_attack")
	global_position = target_pos
	bottle_sprite.global_position = start_pos


func _process(delta: float) -> void:
	if RogueState.is_game_over or RogueState.boss_victory_pending:
		queue_free()
		return
	if RogueState.enemy_freeze_timer > 0.0:
		return

	_rot_phase += delta * 2.4
	if not _landed:
		_fly_elapsed += delta
		var t: float = clampf(_fly_elapsed / fly_time, 0.0, 1.0)
		var base_pos: Vector2 = start_pos.lerp(target_pos, t)
		var arc_y: float = -sin(t * PI) * 28.0
		bottle_sprite.global_position = base_pos + Vector2(0.0, arc_y)
		bottle_sprite.rotation += delta * 12.0
		queue_redraw()
		if t >= 1.0:
			_on_land()
		return

	_puddle_left -= delta
	_poison_tick -= delta
	if _poison_tick <= 0.0:
		_poison_tick = 0.75
		_check_player_in_puddle()
	queue_redraw()
	if _puddle_left <= 0.0:
		queue_free()


func _draw() -> void:
	if not _landed:
		var t: float = clampf(_fly_elapsed / fly_time, 0.0, 1.0)
		var cross_s: float = clampf(radius * 0.24, 5.0, 9.0)
		draw_circle(Vector2.ZERO, radius, Color(0.95, 0.12, 0.22, 0.16 + 0.16 * t))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, Color(1.0, 0.22, 0.30, 0.94), 2.2)
		draw_circle(Vector2.ZERO, radius * t, Color(0.95, 0.18, 0.28, 0.24 * t))
		draw_arc(Vector2.ZERO, maxf(2.0, radius * t), 0.0, TAU, 24, Color(1.0, 0.55, 0.45, 0.85 * t), 1.5)
		draw_line(Vector2(-cross_s, -cross_s), Vector2(cross_s, cross_s), Color(1.0, 0.35, 0.35, 0.85), 1.8)
		draw_line(Vector2(-cross_s, cross_s), Vector2(cross_s, -cross_s), Color(1.0, 0.35, 0.35, 0.85), 1.8)
	else:
		var alpha: float = clampf(_puddle_left / puddle_duration, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius, Color(0.72, 0.10, 0.28, 0.26 * alpha))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, Color(1.0, 0.24, 0.34, 0.86 * alpha), 2.0)
		var inner_r: float = radius * 0.78
		for seg in range(6):
			var a0: float = _rot_phase + float(seg) * (TAU / 6.0)
			draw_arc(Vector2.ZERO, inner_r, a0, a0 + 0.58, 6, Color(1.0, 0.48, 0.42, 0.72 * alpha), 1.5)
		for b in range(4):
			var bang: float = -_rot_phase * 0.8 + float(b) * (TAU * 0.25)
			var bdist: float = radius * (0.30 + 0.34 * absf(sin(_rot_phase * 1.4 + float(b))))
			draw_circle(Vector2.from_angle(bang) * bdist, 2.0, Color(1.0, 0.35, 0.75, 0.82 * alpha))
		var cx: float = 4.5
		draw_line(Vector2(-cx, -cx), Vector2(cx, cx), Color(1.0, 0.28, 0.32, 0.58 * alpha), 1.4)
		draw_line(Vector2(-cx, cx), Vector2(cx, -cx), Color(1.0, 0.28, 0.32, 0.58 * alpha), 1.4)


func _on_land() -> void:
	_landed = true
	bottle_sprite.visible = false
	RogueAudio.play("potion", -6.0, 1.0, 0.1)

	var effects := get_tree().get_first_node_in_group("effects_container")
	if effects == null:
		effects = get_tree().current_scene
	if effects != null:
		var wave := Node2D.new()
		wave.set_script(EXPLOSION_WAVE_SCRIPT)
		wave.global_position = global_position
		wave.z_index = 24
		effects.add_child(wave)
		wave.setup(radius, Color(0.98, 0.18, 0.32), Color(0.88, 0.26, 0.92))

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player):
		if global_position.distance_squared_to(player.global_position) <= radius * radius:
			if player.has_method("apply_explosion_damage"):
				player.apply_explosion_damage(impact_damage, global_position)
			if not RogueState.has_enchant("armor", "blast_prot"):
				RogueState.apply_poison(4.0, 1)


func _check_player_in_puddle() -> void:
	if RogueState.has_enchant("armor", "blast_prot"):
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and is_instance_valid(player):
		if global_position.distance_squared_to(player.global_position) <= radius * radius:
			RogueState.apply_poison(3.0, 1)
