extends EnemyBase
## 骷髅射手：保持中距离停步蓄力发射敌方骨箭，近身会略微后退拉扯

const ENEMY_ARROW_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/enemy_arrow.tscn")

@export var preferred_range: float = 130.0
@export var retreat_range: float = 72.0
@export var fire_interval: float = 2.3
@export var arrow_damage: int = 2

var _fire_timer: float = 1.2


func configure_variant(cfg: Dictionary) -> void:
	super.configure_variant(cfg)
	if cfg.has("arrow_damage"):
		arrow_damage = int(cfg["arrow_damage"])
	if cfg.has("fire_interval"):
		fire_interval = float(cfg["fire_interval"])
		_fire_timer = minf(_fire_timer, fire_interval)


func _compute_move_velocity(to_player: Vector2, dist: float, delta: float) -> Vector2:
	var dir: Vector2 = to_player.normalized()
	_fire_timer -= delta
	if dist <= preferred_range + 30.0 and _fire_timer <= 0.0:
		_fire_timer = fire_interval
		_shoot_arrow(dir)

	if dist < retreat_range:
		return -dir * (move_speed * 0.75)
	elif dist <= preferred_range:
		# 保持射击距离时小幅横向走位
		return dir.rotated(PI * 0.5 * signf(_wander_bias if _wander_bias != 0.0 else 1.0)) * (move_speed * 0.35)
	return dir * move_speed


func _shoot_arrow(dir: Vector2) -> void:
	if not is_inside_tree():
		return
	var container := get_tree().get_first_node_in_group("projectiles_container")
	if container == null:
		container = get_tree().current_scene
	if container == null:
		return
	var arrow: Area2D = ENEMY_ARROW_SCENE.instantiate()
	arrow.global_position = global_position + dir * 8.0
	arrow.setup(dir, arrow_damage)
	container.add_child(arrow)
	RogueAudio.play("bow", -14.0, 0.9, 0.06)
