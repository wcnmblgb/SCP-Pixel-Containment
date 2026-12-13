extends EnemyBase
## 铁傀儡精英：初始中立仅在玩家附近巡逻游走，受击激怒后展开强力反击；击败必掉秘境宝箱

@export var wander_speed: float = 24.0
@export var chase_speed: float = 48.0

var is_neutral_golem: bool = true
var is_provoked: bool = false
var _patrol_dir: Vector2 = Vector2.RIGHT
var _patrol_timer: float = 2.0

@onready var hp_fill: ColorRect = $EliteHpBar/Fill


func _ready() -> void:
	is_elite = true
	elite_kind = "iron_golem"
	super._ready()
	_pick_patrol_dir()
	_refresh_hp_bar()


func apply_wave_scaling(hp_mult: float) -> void:
	super.apply_wave_scaling(hp_mult)
	if is_inside_tree():
		_refresh_hp_bar()


func _compute_move_velocity(to_player: Vector2, dist: float, delta: float) -> Vector2:
	if is_provoked:
		return to_player.normalized().rotated(_wander_bias * 0.35) * chase_speed

	# 中立巡逻阶段：绝不主动撞向玩家，若离玩家过远则向其外圈平稳游走
	_patrol_timer -= delta
	if _patrol_timer <= 0.0:
		_pick_patrol_dir()
	if dist > 210.0:
		return to_player.normalized().rotated(0.35) * wander_speed
	if dist < 48.0:
		return (-to_player.normalized()).rotated(0.55) * wander_speed
	return _patrol_dir * wander_speed


func _pick_patrol_dir() -> void:
	_patrol_timer = randf_range(2.2, 3.8)
	_patrol_dir = Vector2.from_angle(randf() * TAU)


func _on_damaged_hook() -> void:
	if not is_provoked:
		is_provoked = true
		hp_fill.color = Color(0.95, 0.25, 0.25, 1.0)
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -24), "铁傀儡被激怒了！", Color(1.0, 0.45, 0.35), "res://assets/textures/items/iron_ingot.png")
	_refresh_hp_bar()


func _restore_tint() -> void:
	if RogueState.enemy_freeze_timer > 0.0:
		sprite.modulate = Color(0.55, 0.92, 1.45, 1.0)
	elif _burn_timer > 0.0:
		sprite.modulate = Color(1.32, 0.78, 0.45, 1.0)
	elif _slow_timer > 0.0:
		sprite.modulate = Color(0.55, 1.0, 0.55, 1.0)
	elif is_provoked:
		sprite.modulate = Color(1.15, 0.85, 0.85, 1.0)
	else:
		sprite.modulate = Color.WHITE


func _refresh_hp_bar() -> void:
	var ratio: float = clampf(float(hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)
	hp_fill.size.x = 24.0 * ratio
