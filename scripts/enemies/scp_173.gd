extends Entity
class_name Scp173
## SCP-173：被注视时冻结，视线中断 0.5 秒即瞬移扭脖

const OBSERVE_RANGE := 340.0
const UNSEEN_LIMIT := 0.5
const OBSERVE_DOT := 0.35
const MOUSE_LOOK_RADIUS := 34.0
const BLINK_WINDUP := 0.45

var _unseen := 0.0
var _warned := false
var _busy := false
var _observed_now := false
var _in_view := false


func _ready() -> void:
	super._ready()
	melee_damage = 0.0
	base_speed = 0.0


func _behavior(delta: float) -> void:
	if _busy:
		return
	var player := _get_player()
	if player == null:
		return
	var to_self := global_position - player.global_position
	var dist := to_self.length()
	# 隔墙时玩家根本看不到收容室里的它：保持静止，不触发瞬移
	if dist > OBSERVE_RANGE or not _has_line_of_sight(player):
		_unseen = 0.0
		_warned = false
		_set_observed(false)
		return
	if not _in_view:
		_in_view = true
		EventBus.emit_toast("把鼠标光标移到 SCP-173 身上 = 注视它，移开视线 0.5 秒它就会瞬移")
	if _is_observed(player, to_self):
		_unseen = 0.0
		_warned = false
		_set_observed(true)
		return
	_set_observed(false)

	# 视线中断的第一时间给出警告，避免"毫无反应就被扭脖"
	if not _warned:
		_warned = true
		AudioManager.play("creeper_fuse", -4)
		EventBus.broadcast_received.emit("[危险] SCP-173 正在移动——立刻把视线移回它身上！", true)

	_unseen += delta
	if _unseen >= UNSEEN_LIMIT:
		_blink(player)


func _set_observed(value: bool) -> void:
	if _observed_now != value:
		_observed_now = value
		queue_redraw()


func _has_line_of_sight(player: Player) -> bool:
	var query := PhysicsRayQueryParameters2D.create(player.global_position, global_position, 4)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _is_observed(player: Player, to_self: Vector2) -> bool:
	if to_self.length() < 1.0:
		return true
	# 鼠标光标停在下方的 173 精灵范围内 = 玩家正在看它（最直观的注视方式）
	if player.get_global_mouse_position().distance_to(global_position) < MOUSE_LOOK_RADIUS:
		return true
	# 玩家朝向（最后移动方向 / 静止时的鼠标方向）与自身方向足够接近，也视为注视
	return player.aim_dir.dot(to_self.normalized()) >= OBSERVE_DOT


func _draw() -> void:
	super._draw()
	# 头顶状态点：绿=被注视冻结，红=正在移动
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	if player.global_position.distance_to(global_position) > OBSERVE_RANGE:
		return
	draw_circle(Vector2(0, -21), 2.5, Color("#5BD463") if _observed_now else Color("#F2545B"))


func _blink(player: Player) -> void:
	_busy = true
	_unseen = 0.0
	_warned = false
	# 瞬移到玩家身边；遗忘帽生效时不造成伤害
	var offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	if offset.length() < 0.1:
		offset = Vector2(1, 0)
	global_position = player.global_position + offset.normalized() * 24.0
	AudioManager.play("enderman_teleport", -2)
	_flash()
	EventBus.broadcast_received.emit("[危险] SCP-173 已经贴脸！", true)
	# 0.3 秒反应窗：及时把视线移回它身上就能躲开扭脖
	await get_tree().create_timer(BLINK_WINDUP).timeout
	_busy = false
	if not is_instance_valid(player) or not is_instance_valid(self):
		return
	if GameState.dead or GameState.invisibility_time > 0.0:
		return
	var to_self := global_position - player.global_position
	if _is_observed(player, to_self):
		EventBus.broadcast_received.emit("[警告] 你及时盯住了 SCP-173，它僵在原地。", false)
		return
	GameState.damage(100.0, "SCP-173 扭断颈椎")
