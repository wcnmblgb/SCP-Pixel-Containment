extends EnemyBase
## 末影人：高移速高攻击，出现或受击后若未及时击杀会瞬移至玩家身侧突袭

const EXPLOSION_WAVE_SCRIPT: Script = preload("res://rogue/scripts/effects/explosion_wave.gd")

@export var teleport_cooldown: float = 3.8
@export var aggro_teleport_delay: float = 2.2

var _tp_timer: float = 4.5
var _aggro_armed: bool = false
var _tp_pause_timer: float = 0.0


func _ready() -> void:
	super._ready()
	_tp_timer = randf_range(3.8, 5.2)


func is_immune_to(dmg_kind: String) -> bool:
	return not dmg_kind.begins_with("melee")


func _on_immune_hit(dmg_kind: String) -> void:
	if _immune_notice_timer <= 0.0:
		_immune_notice_timer = 0.55
		RogueState.spawn_floating_text.emit(global_position + Vector2(0, -14), "免疫远程!", Color(0.85, 0.55, 1.0))
		if dmg_kind == "projectile" and RogueState.enemy_freeze_timer <= 0.0 and _tp_pause_timer <= 0.0:
			_teleport_near_player()
			_tp_timer = teleport_cooldown


func _on_damaged_hook() -> void:
	if not _aggro_armed:
		_aggro_armed = true
		_tp_timer = minf(_tp_timer, aggro_teleport_delay)


func _compute_move_velocity(to_player: Vector2, dist: float, delta: float) -> Vector2:
	if _tp_pause_timer > 0.0:
		_tp_pause_timer -= delta
		return Vector2.ZERO

	_tp_timer -= delta
	if _tp_timer <= 0.0:
		if _aggro_armed or dist > 95.0:
			_teleport_near_player()
			_tp_timer = teleport_cooldown
			return Vector2.ZERO
		_tp_timer = 1.6

	return to_player.normalized().rotated(_wander_bias * 0.4) * move_speed


func _teleport_near_player() -> void:
	if _player == null or not is_instance_valid(_player):
		return

	var effects := get_tree().get_first_node_in_group("effects_container")
	if effects == null:
		effects = get_tree().current_scene
	if effects != null:
		var old_fx := Node2D.new()
		old_fx.set_script(EXPLOSION_WAVE_SCRIPT)
		old_fx.global_position = global_position
		old_fx.z_index = 24
		effects.add_child(old_fx)
		old_fx.setup(20.0, Color(0.72, 0.25, 1.0), Color(0.95, 0.55, 1.0))

	var ang: float = randf() * TAU
	var offset: Vector2 = Vector2.from_angle(ang) * randf_range(46.0, 72.0)
	var dest: Vector2 = _player.global_position + offset
	var bnd: float = RogueState.ARENA_PLAYABLE_BOUND - 15.0
	dest = Vector2(clampf(dest.x, -bnd, bnd), clampf(dest.y, -bnd, bnd))
	global_position = dest
	_tp_pause_timer = 0.26

	RogueAudio.play("enderman_teleport", -6.0, 1.0, 0.1)
	if effects != null:
		var new_fx := Node2D.new()
		new_fx.set_script(EXPLOSION_WAVE_SCRIPT)
		new_fx.global_position = global_position
		new_fx.z_index = 24
		effects.add_child(new_fx)
		new_fx.setup(22.0, Color(0.82, 0.35, 1.0), Color(1.0, 0.65, 1.0))
	_flash_timer = 0.16
	sprite.modulate = Color(1.35, 0.65, 1.75, 1.0)
