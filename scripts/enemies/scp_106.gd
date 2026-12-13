extends Entity
class_name Scp106
## SCP-106：缓慢爬行，靠近时腐蚀并试图把玩家拖入口袋次元

const DRAG_RANGE := 46.0
const CORRODE_TIME := 3.0

var _corrode := 0.0


func setup(id: String, def: Dictionary) -> void:
	super.setup(id, def)
	base_speed = 26.0
	melee_damage = 0.0


func _behavior(delta: float) -> void:
	super._behavior(delta)
	var player := _get_player()
	if player == null:
		return
	if global_position.distance_to(player.global_position) > DRAG_RANGE:
		_corrode = 0.0
		return

	# 靠近时减速并周期性造成拖拽伤害
	GameState.slow_time = maxf(GameState.slow_time, 0.8)
	GameState.slow_ratio = 0.55
	_corrode += delta
	if _corrode >= CORRODE_TIME:
		_corrode = 0.0
		GameState.damage(20.0, "SCP-106 拖入口袋次元")
		GameState.add_contamination(10.0)
		AudioManager.play("dragon_breath", -10)
