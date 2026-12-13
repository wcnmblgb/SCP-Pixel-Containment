extends WeaponBase
## 长矛武器（Efe 初始武器 / 可附魔原生神兵线）：
## 1) 戳刺：仅在玩家主动移动时向移动朝向穿刺，静止时不会攻击
## 2) 冲锋：双击移动方向键向前小距离高速突进（独立冷却 CD，升级增加伤害并缩短 CD）
## 支持附魔：火焰附加 (fire_aspect)、击退 (knockback)、突进 (lunge)

const THRUST_COOLDOWNS: Array[float] = [0.88, 0.78, 0.68, 0.60, 0.52]
const THRUST_DAMAGES: Array[float] = [10.0, 14.0, 19.0, 25.0, 33.0]
const THRUST_REACHES: Array[float] = [58.0, 66.0, 74.0, 84.0, 96.0]
const THRUST_WIDTHS: Array[float] = [20.0, 22.0, 24.0, 27.0, 30.0]
const THRUST_KNOCKBACKS: Array[float] = [75.0, 85.0, 95.0, 110.0, 125.0]

const DASH_COOLDOWNS: Array[float] = [3.40, 3.00, 2.60, 2.20, 1.80]
const DASH_DAMAGES: Array[float] = [18.0, 25.0, 34.0, 45.0, 58.0]
const DASH_DISTANCES: Array[float] = [92.0, 98.0, 104.0, 110.0, 118.0]
const DOUBLE_TAP_WINDOW_MS: int = 360
const CHORD_LEAD_MS: int = 80
const DASH_STEER_WINDOW_SEC: float = 0.085
const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

var _dash_cd_timer: float = 0.0
var _dash_ready_flash: float = 0.0
var _waiting_for_move: bool = false
var _last_tap_ms: Dictionary = {}
var _dash_steer_timer: float = 0.0
var _steer_axes: Vector2 = Vector2.ZERO
var _active_dash_strike: SpearThrust = null


func _ready() -> void:
	set_process_input(true)


func _process(delta: float) -> void:
	if RogueState.is_game_over:
		return

	if _dash_steer_timer > 0.0:
		_dash_steer_timer = maxf(0.0, _dash_steer_timer - delta)
		_try_steer_with_held_keys()

	if _dash_cd_timer > 0.0:
		_dash_cd_timer = maxf(0.0, _dash_cd_timer - delta)
		if _dash_cd_timer <= 0.0:
			_dash_ready_flash = 0.42
	elif _dash_ready_flash > 0.0:
		_dash_ready_flash = maxf(0.0, _dash_ready_flash - delta)

	queue_redraw()

	_process_bursts(delta)
	_cooldown_timer -= delta
	var player := _get_player()
	var moving: bool = player != null and player.get("is_actively_moving") == true

	if _cooldown_timer <= 0.0:
		if moving and _try_fire():
			_cooldown_timer = _get_cooldown()
			_waiting_for_move = false
		else:
			# 静止时进入瞬时待命状态，一旦迈步立即零延迟戳刺
			_cooldown_timer = 0.0
			_waiting_for_move = true
	elif _waiting_for_move and moving:
		if _try_fire():
			_cooldown_timer = _get_cooldown()
			_waiting_for_move = false


func _input(event: InputEvent) -> void:
	if get_tree().paused or RogueState.is_game_over or RogueState.is_modal_open():
		return
	for act: StringName in MOVE_ACTIONS:
		if event.is_action_pressed(act, false):
			_handle_move_tap(act)
			return


func _action_to_vec(act: StringName) -> Vector2:
	match act:
		&"move_left":
			return Vector2.LEFT
		&"move_right":
			return Vector2.RIGHT
		&"move_up":
			return Vector2.UP
		&"move_down":
			return Vector2.DOWN
	return Vector2.ZERO


func _apply_dash_steer(axis_vec: Vector2) -> void:
	if axis_vec.x != 0.0 and _steer_axes.x == 0.0:
		_steer_axes.x = signf(axis_vec.x)
	elif axis_vec.y != 0.0 and _steer_axes.y == 0.0:
		_steer_axes.y = signf(axis_vec.y)
	else:
		return
	var diag: Vector2 = _steer_axes.normalized()
	var player := _get_player()
	if player != null and player.has_method("steer_spear_dash"):
		player.steer_spear_dash(diag)
	if is_instance_valid(_active_dash_strike):
		_active_dash_strike.steer_direction(diag)
	_dash_steer_timer = 0.0


func _try_steer_with_held_keys() -> void:
	var held: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if held.length_squared() <= 0.01:
		return
	if _steer_axes.x == 0.0 and absf(held.x) > 0.1:
		_apply_dash_steer(Vector2(signf(held.x), 0.0))
	elif _steer_axes.y == 0.0 and absf(held.y) > 0.1:
		_apply_dash_steer(Vector2(0.0, signf(held.y)))


func _handle_move_tap(act: StringName) -> void:
	var now_ms: int = Time.get_ticks_msec()
	# 若正处于刚触发轴向冲锋的合键宽限窗内，垂直键紧接着落地直接合成为斜向冲锋
	if _dash_steer_timer > 0.0:
		var act_vec: Vector2 = _action_to_vec(act)
		if (_steer_axes.x == 0.0 and act_vec.x != 0.0) or (_steer_axes.y == 0.0 and act_vec.y != 0.0):
			_apply_dash_steer(act_vec)
			_last_tap_ms.clear()
			return

	var prev_ms: int = int(_last_tap_ms.get(act, -99999))
	if now_ms - prev_ms <= DOUBLE_TAP_WINDOW_MS and _dash_cd_timer <= 0.0:
		var dash_dir: Vector2 = _resolve_dash_dir(act, now_ms)
		if trigger_spear_dash(dash_dir):
			_last_tap_ms.clear()
			# 若初始方向为纯轴向，开启短时斜向合流窗以包容双指微错帧落地
			if absf(dash_dir.x) < 0.1 or absf(dash_dir.y) < 0.1:
				_steer_axes = Vector2(signf(dash_dir.x) if absf(dash_dir.x) >= 0.1 else 0.0, signf(dash_dir.y) if absf(dash_dir.y) >= 0.1 else 0.0)
				_dash_steer_timer = DASH_STEER_WINDOW_SEC
			else:
				_dash_steer_timer = 0.0
			return
	_last_tap_ms[act] = now_ms


func _resolve_dash_dir(tapped_act: StringName, now_ms: int = -1) -> Vector2:
	var held_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var base_vec: Vector2 = _action_to_vec(tapped_act)
	var comb_x: float = held_vec.x if absf(held_vec.x) > 0.1 else base_vec.x
	var comb_y: float = held_vec.y if absf(held_vec.y) > 0.1 else base_vec.y
	# 若正交移动键在极短前置窗内刚按下（双指斜向拍击微错位），一并合成为斜向
	if now_ms >= 0:
		var ortho_actions: Array[StringName] = [&"move_up", &"move_down"]
		if absf(base_vec.x) <= 0.1:
			ortho_actions = [&"move_left", &"move_right"]
		var best_ms: int = -99999
		var best_act: StringName = &""
		for oa: StringName in ortho_actions:
			var oms: int = int(_last_tap_ms.get(oa, -99999))
			if now_ms - oms <= CHORD_LEAD_MS and oms > best_ms:
				best_ms = oms
				best_act = oa
		if best_act != &"":
			var ovec: Vector2 = _action_to_vec(best_act)
			if ovec.x != 0.0 and absf(comb_x) < 0.1:
				comb_x = ovec.x
			if ovec.y != 0.0 and absf(comb_y) < 0.1:
				comb_y = ovec.y
	var res := Vector2(comb_x, comb_y)
	if res.length_squared() > 0.01:
		return res.normalized()
	return Vector2.RIGHT


func _get_player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _get_cooldown() -> float:
	var idx: int = mini(weapon_level - 1, THRUST_COOLDOWNS.size() - 1)
	var tier: Dictionary = RogueState.get_spear_tier_info(weapon_level)
	return THRUST_COOLDOWNS[idx] * float(tier.get("cd_scale", 1.0)) * RogueState.cooldown_mult


func get_dash_cooldown() -> float:
	var idx: int = mini(weapon_level - 1, DASH_COOLDOWNS.size() - 1)
	var tier: Dictionary = RogueState.get_spear_tier_info(weapon_level)
	return DASH_COOLDOWNS[idx] * float(tier.get("cd_scale", 1.0)) * RogueState.cooldown_mult


func get_dash_remaining_cd() -> float:
	return _dash_cd_timer


func _try_fire() -> bool:
	var player := _get_player()
	if player == null or player.get("is_actively_moving") != true:
		return false

	var move_dir: Vector2 = player.get("move_input_dir") as Vector2
	if move_dir.length_squared() < 0.01:
		return false
	move_dir = move_dir.normalized()

	var idx: int = mini(weapon_level - 1, THRUST_DAMAGES.size() - 1)
	var tier: Dictionary = RogueState.get_spear_tier_info(weapon_level)
	var bonus: float = float(tier.get("dmg_bonus", 0))
	var dmg: int = calc_damage(THRUST_DAMAGES[idx] + bonus)
	var copper_ext: float = 4.0 if (RogueState.has_shop_upgrade("weapon_t2_copper") and weapon_level >= 2) else 0.0
	var reach: float = calc_area(THRUST_REACHES[idx] + copper_ext)
	var width: float = calc_area(THRUST_WIDTHS[idx])
	var knock: float = THRUST_KNOCKBACKS[idx] * (2.1 if RogueState.has_enchant("spear", "knockback") else 1.0)
	var has_fire: bool = RogueState.has_enchant("spear", "fire_aspect")
	var b_dur: float = 3.0 if has_fire else 0.0
	var col: Color = Color(1.0, 0.54, 0.22) if has_fire else (tier["color"] as Color)
	var tex: Texture2D = load(tier["icon"] as String)

	var container := get_projectiles_container()
	if container == null:
		return false
	var thrust := SpearThrust.new()
	thrust.global_position = player.global_position
	thrust.setup(player, move_dir, reach, width, dmg, knock, tex, col, b_dur, 4, false, 0.16)
	container.add_child(thrust)
	RogueAudio.play("spear_attack", -8.0, 1.05, 0.08)
	return true


func trigger_spear_dash(dir: Vector2) -> bool:
	if _dash_cd_timer > 0.0 or RogueState.is_game_over:
		return false
	var player := _get_player()
	if player == null or not player.has_method("start_spear_dash"):
		return false

	var norm_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	var idx: int = mini(weapon_level - 1, DASH_DAMAGES.size() - 1)
	var tier: Dictionary = RogueState.get_spear_tier_info(weapon_level)
	var bonus: float = float(tier.get("dmg_bonus", 0)) * 1.3
	var dmg: int = calc_damage(DASH_DAMAGES[idx] + bonus)
	var has_lunge: bool = RogueState.has_enchant("spear", "lunge")
	var has_fire: bool = RogueState.has_enchant("spear", "fire_aspect")
	var has_kb: bool = RogueState.has_enchant("spear", "knockback")

	var dash_dist: float = DASH_DISTANCES[idx] * (1.65 if has_lunge else 1.0)
	var dash_dur: float = 0.19 if has_lunge else 0.15
	var dash_speed: float = dash_dist / dash_dur

	if not bool(player.start_spear_dash(norm_dir, dash_speed, dash_dur, true)):
		return false

	_dash_cd_timer = get_dash_cooldown()
	_waiting_for_move = false

	var strike_reach: float = calc_area(THRUST_REACHES[idx] * (1.35 if has_lunge else 1.20))
	var strike_width: float = calc_area(THRUST_WIDTHS[idx] * (1.40 if has_lunge else 1.22))
	var knock: float = (THRUST_KNOCKBACKS[idx] * 1.45) * (2.1 if has_kb else 1.0)
	var b_dur: float = 3.0 if has_fire else 0.0
	var col: Color = Color(1.0, 0.56, 0.22) if has_fire else (Color(0.35, 0.96, 0.78) if has_lunge else (tier["color"] as Color))
	var tex: Texture2D = load(tier["icon"] as String)

	var container := get_projectiles_container()
	if container != null:
		var strike := SpearThrust.new()
		strike.global_position = player.global_position
		strike.setup(player, norm_dir, strike_reach, strike_width, dmg, knock, tex, col, b_dur, 5, true, dash_dur + 0.06)
		container.add_child(strike)
		_active_dash_strike = strike
	RogueAudio.play("spear_lunge", -6.0, 1.08 if has_lunge else 1.0, 0.06)
	return true


func _draw() -> void:
	if _dash_cd_timer > 0.0:
		var total: float = maxf(0.1, get_dash_cooldown())
		var ratio: float = clampf(1.0 - _dash_cd_timer / total, 0.0, 1.0)
		var bar_pos := Vector2(-9.0, 17.5)
		draw_rect(Rect2(bar_pos, Vector2(18.0, 2.5)), Color(0.08, 0.10, 0.14, 0.85))
		draw_rect(Rect2(bar_pos, Vector2(18.0 * ratio, 2.5)), Color(0.32, 0.86, 1.0, 0.92))
	elif _dash_ready_flash > 0.0:
		var alpha: float = clampf(_dash_ready_flash / 0.42, 0.0, 1.0)
		draw_rect(Rect2(Vector2(-9.0, 17.5), Vector2(18.0, 2.5)), Color(0.55, 1.0, 0.72, alpha))
