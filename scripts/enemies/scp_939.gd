extends Entity
class_name Scp939
## SCP-939：用模仿语音引诱，咬伤 30 并释放致失忆气雾

const VOICE_RANGE := 150.0
const BITE := 30.0

var _voice_cd := 5.0


func setup(id: String, def: Dictionary) -> void:
	super.setup(id, def)
	base_speed = 70.0
	melee_damage = BITE


func _behavior(delta: float) -> void:
	super._behavior(delta)
	var player := _get_player()
	if player == null:
		return
	_voice_cd -= delta
	if _voice_cd > 0.0:
		return
	_voice_cd = randf_range(8.0, 13.0)
	# 模仿玩家的求救语音，引诱玩家过去
	AudioManager.play("player_hurt", -16, 0.7)
	if global_position.distance_to(player.global_position) <= VOICE_RANGE:
		GameState.flags["amnesia_until"] = Time.get_ticks_msec() / 1000.0 + 20.0
		EventBus.emit_toast("SCP-939 的气雾让你短暂失忆")
