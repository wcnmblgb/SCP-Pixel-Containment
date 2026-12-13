extends EnemyBase
## 蜘蛛：高移速、周期性小扑击，擅长从侧翼包围玩家

var _lunge_phase: float = 0.0


func _ready() -> void:
	super._ready()
	_lunge_phase = randf() * TAU


func configure_variant(cfg: Dictionary) -> void:
	super.configure_variant(cfg)
	if cfg.get("is_cave_spider", false):
		sprite.scale = Vector2(0.84, 0.84)


func _compute_move_velocity(to_player: Vector2, _dist: float, delta: float) -> Vector2:
	_lunge_phase += delta * 4.5
	var burst: float = 1.0 + maxf(0.0, sin(_lunge_phase)) * 0.45
	return to_player.normalized().rotated(_wander_bias * 0.6) * (move_speed * burst)
