extends Node
## 游戏状态单例：玩家数值、背包、门禁、区域收容强度、剧情标志与存档

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 3

# 物品栏（hotbar）与背包：功能类进物品栏，道具/合成类进背包
# 物品栏初始 5 格，每下潜一层区域 +1 格（最多 9 格），死亡重生后扩容失效
const HOTBAR_BASE := 5
const HOTBAR_MAX := 9
const BACKPACK_SIZE := 27
const HOTBAR_TYPES := ["keycard", "tool", "taser", "chains", "hat", "ring", "helmet", "protocol"]

# 玩家基础数值（设定：生命 100，近战 10，奔跑 5 m/s，爬管 3 m/s）
const DEFAULT_MAX_HP := 100.0
const WALK_SPEED := 80.0        # 5 m/s，按 16 px = 1 m 换算
const VENT_SPEED := 48.0        # 3 m/s
const MELEE_DAMAGE := 10.0
const CONTAMINATION_MAX := 100.0
const REGION_CONTAINMENT_MAX := 100.0

# 彩蛋：↑↑↓↓←→←→BA —— 生命 ×30、伤害 ×10（仅剧情模式；再次输入可关闭）
const KONAMI_CODE: Array[int] = [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_B, KEY_A]
# 手机触屏版：虚拟摇杆推 上上下下左右左右，再按虚拟「攻击」「交互」键
const KONAMI_TOUCH_SEQ: Array[String] = ["up", "up", "down", "down", "left", "right", "left", "right", "attack", "interact"]
const JOY_DIR_DEADZONE := 0.45
const KONAMI_HP_MULT := 30.0
const KONAMI_DAMAGE_MULT := 10.0

# 物品数据库由物品系统在 _ready 注入（id -> 定义字典）
var item_db: Dictionary = {}

var max_hp := DEFAULT_MAX_HP
var base_max_hp := DEFAULT_MAX_HP   # 不叠彩蛋倍率的原始上限（存档只存这个）
var hp := DEFAULT_MAX_HP
var damage_multiplier := 1.0       # 彩蛋：玩家造成伤害的倍率
var contamination := 0.0
var poison_dps := 0.0
var stun_time := 0.0
var slow_time := 0.0
var slow_ratio := 1.0
var invisibility_time := 0.0
var immunity_time := 0.0          # SCP-500 全免疫剩余时间
var painkiller_time := 0.0        # 忽略减速
var cognitive_immunity := false   # SCP-714 / SCP-148 头盔
var armor_ratio := 1.0            # 护甲减伤系数（1.0 = 无减伤）
var speed_multiplier := 1.0
var dead := false
var death_cause := ""
var deaths := 0
var play_time := 0.0

var hotbar: Array[String] = []    # 物品栏固定槽位，"" 表示空格
var backpack: Array[String] = []  # 背包固定槽位（27 格），"" 表示空格
var inventory_counts: Dictionary = {}
var equipped_item := ""
var hotbar_slots := HOTBAR_BASE   # 当前物品栏容量（5~9）
var max_depth := 0               # 本轮已下潜到的最深区域层数

var cards := {"d": false, "researcher": false, "mtf": false, "o5": false}
var flags: Dictionary = {}
var region_states: Dictionary = {}
var current_region := ""
var unlocked_endings: Array[String] = []
var alarm_level := 0               # 0 绿 / 1 黄 / 2 红
var random_breach_timer := 0.0
var suspended := false             # 进入肉鸽模式时挂起收容模式的计时/污染逻辑

# 彩蛋状态（不存档，重开/读档自动关闭）
var konami_active := false
var _konami_index := 0
var _touch_konami_index := 0       # 手机摇杆序列进度
var _touch_konami_last_dir := ""    # 当前摇杆方向（回中后清空，保证同一方向要重新推才算一次）


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_load_item_db()
	_reset_run_state()
	# 击杀实体后回满血（普通实体走 entity_killed，Boss 死亡走 breach_cleared）
	EventBus.entity_killed.connect(_on_entity_killed)
	EventBus.breach_cleared.connect(_on_breach_cleared)


func _on_entity_killed(_entity_id: String, _region_id: String, _grade: String) -> void:
	heal_after_kill()


func _on_breach_cleared(_region_id: String, _cid: String, _name: String) -> void:
	heal_after_kill()


func heal_after_kill() -> void:
	## 击杀补偿：打完一个实体立刻回满血（剧情模式；肉鸽模式不共享该规则）
	if suspended or dead:
		return
	if hp >= max_hp:
		return
	hp = max_hp
	EventBus.emit_hp_changed(hp, max_hp)
	EventBus.emit_toast("威胁解除：生命已回满")


func _process(delta: float) -> void:
	if suspended:
		return
	_poll_touch_konami()
	if dead:
		return
	play_time += delta
	if poison_dps > 0.0 and hp > 0.0:
		_tick_poison(delta)
	_tick_timers(delta)
	_tick_breaches(delta)


# --- 彩蛋：↑↑↓↓←→←→BA ---

func _input(event: InputEvent) -> void:
	if suspended:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	# 设置面板里如果有输入框在编辑，不要把方向键当成彩蛋序列
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var code := key.keycode if key.keycode != KEY_NONE else key.physical_keycode
	if code == KONAMI_CODE[_konami_index]:
		_konami_index += 1
		if _konami_index >= KONAMI_CODE.size():
			_konami_index = 0
			_toggle_konami()
	elif code == KONAMI_CODE[0]:
		_konami_index = 1
	else:
		_konami_index = 0


## 手机触屏彩蛋：不和键盘 _input 混用状态，直接读摇杆向量 +「攻击」「交互」动作
func _poll_touch_konami() -> void:
	if not Settings.touch_enabled:
		_touch_konami_index = 0
		_touch_konami_last_dir = ""
		return
	# 1) 虚拟摇杆方向：推出去算一次，回中后才能再推同一个方向；直接换方向算新的一次
	var vec: Vector2 = Settings.joystick_vector
	var dir := ""
	if vec.length() > JOY_DIR_DEADZONE:
		var ax := absf(vec.x)
		var ay := absf(vec.y)
		# 斜向（接近 45°）不算方向，避免手指回中/换向时蹭出错误方向
		if maxf(ax, ay) >= minf(ax, ay) * 1.25:
			if ax > ay:
				dir = "right" if vec.x > 0.0 else "left"
			else:
				dir = "down" if vec.y > 0.0 else "up"
	if dir == "":
		_touch_konami_last_dir = ""
	elif dir != _touch_konami_last_dir:
		_touch_konami_last_dir = dir
		_feed_touch_konami(dir)
	# 2) 最后的「攻击」「交互」：虚拟按钮走 Input action，和键盘的 J/E 同一条路径
	if Input.is_action_just_pressed("attack"):
		_feed_touch_konami("attack")
	if Input.is_action_just_pressed("interact"):
		_feed_touch_konami("interact")


func _feed_touch_konami(token: String) -> void:
	if suspended:
		return
	if token == KONAMI_TOUCH_SEQ[_touch_konami_index]:
		_touch_konami_index += 1
		if _touch_konami_index >= KONAMI_TOUCH_SEQ.size():
			_touch_konami_index = 0
			_toggle_konami()
	elif token == KONAMI_TOUCH_SEQ[0]:
		_touch_konami_index = 1
	else:
		_touch_konami_index = 0


func _toggle_konami() -> void:
	_konami_index = 0
	_touch_konami_index = 0
	konami_active = not konami_active
	if konami_active:
		max_hp = base_max_hp * KONAMI_HP_MULT
		hp = max_hp
		damage_multiplier = KONAMI_DAMAGE_MULT
		AudioManager.play("levelup", 0, 1.0)
		EventBus.emit_toast("魂斗罗秘籍已触发~")
	else:
		max_hp = base_max_hp
		hp = minf(hp, max_hp)
		damage_multiplier = 1.0
		AudioManager.play("click", -4, 0.8)
		EventBus.emit_toast("彩蛋已关闭：生命与伤害恢复原状")
	EventBus.emit_hp_changed(hp, max_hp)


func _tick_poison(delta: float) -> void:
	hp = maxf(hp - poison_dps * delta, 0.0)
	EventBus.emit_hp_changed(hp, max_hp)
	if hp <= 0.0:
		kill("毒素侵蚀")


func _tick_timers(delta: float) -> void:
	immunity_time = maxf(immunity_time - delta, 0.0)
	painkiller_time = maxf(painkiller_time - delta, 0.0)
	invisibility_time = maxf(invisibility_time - delta, 0.0)
	stun_time = maxf(stun_time - delta, 0.0)
	slow_time = maxf(slow_time - delta, 0.0)
	if contamination >= CONTAMINATION_MAX:
		EventBus.hallucination_triggered.emit()
		contamination = 60.0
		EventBus.emit_contamination(contamination)


func _tick_breaches(delta: float) -> void:
	# 随机事件：每 45-90 秒有概率发生局部收容突破
	random_breach_timer -= delta
	if random_breach_timer <= 0.0:
		random_breach_timer = randf_range(45.0, 90.0)
		if randf() < 0.55:
			var ids := region_states.keys()
			if not ids.is_empty():
				var region_id: String = ids[randi() % ids.size()]
				modify_containment(region_id, -randf_range(3.0, 8.0))
				EventBus.broadcast_received.emit(
					"[Site-19广播] 检测到 %s 异常活动，收容强度下降。" % region_display_name(region_id), false
				)
	# 红警区域会周期性自行降低收容强度，形成压力循环
	for region_id in region_states:
		var state: Dictionary = region_states[region_id]
		if state.get("breached", false):
			continue
		if int(state.get("alarm", 0)) < 2:
			continue
		state["containment"] = maxf(float(state["containment"]) - 0.6 * delta, 0.0)
		if float(state["containment"]) <= 0.0:
			_set_breached(region_id)


func _reset_run_state() -> void:
	konami_active = false
	_konami_index = 0
	_touch_konami_index = 0
	_touch_konami_last_dir = ""
	damage_multiplier = 1.0
	base_max_hp = DEFAULT_MAX_HP
	max_hp = base_max_hp
	hp = max_hp
	contamination = 0.0
	poison_dps = 0.0
	stun_time = 0.0
	slow_time = 0.0
	slow_ratio = 1.0
	invisibility_time = 0.0
	immunity_time = 0.0
	painkiller_time = 0.0
	cognitive_immunity = false
	armor_ratio = 1.0
	flags.erase("helmet_wearing")
	flags.erase("helmet_factor")
	speed_multiplier = 1.0
	dead = false
	death_cause = ""
	hotbar.clear()
	backpack.clear()
	inventory_counts.clear()
	equipped_item = ""
	hotbar_slots = HOTBAR_BASE
	hotbar.resize(HOTBAR_BASE)
	backpack.resize(BACKPACK_SIZE)
	max_depth = 0
	cards = {"d": false, "researcher": false, "mtf": false, "o5": false}
	flags = {}
	region_states = {}
	current_region = ""
	alarm_level = 0
	random_breach_timer = randf_range(30.0, 60.0)
	for region_id in ["dorm", "light", "heavy", "power", "o5"]:
		region_states[region_id] = {
			"containment": REGION_CONTAINMENT_MAX,
			"alarm": 0,
			"breached": false,
		}


# --- 玩家数值 ---

func damage(amount: float, cause := "不明") -> void:
	if dead:
		return
	if immunity_time > 0.0:
		return
	var final_amount := amount * clampf(armor_ratio, 0.05, 1.0)
	hp = maxf(hp - final_amount, 0.0)
	EventBus.player_damaged.emit(final_amount, cause)
	EventBus.emit_hp_changed(hp, max_hp)
	if hp <= 0.0:
		kill(cause)


func heal(amount: float) -> void:
	hp = minf(hp + amount, max_hp)
	EventBus.emit_hp_changed(hp, max_hp)


func kill(cause: String) -> void:
	if dead:
		return
	dead = true
	death_cause = cause
	deaths += 1
	EventBus.player_died.emit(cause)


func add_contamination(amount: float) -> void:
	contamination = clampf(contamination + amount, 0.0, CONTAMINATION_MAX)
	EventBus.emit_contamination(contamination)


func clear_poison() -> void:
	poison_dps = 0.0


func add_speed_penalty(ratio: float) -> void:
	speed_multiplier = clampf(speed_multiplier - ratio, 0.3, 2.0)


# --- 背包 ---

func has_item(item_id: String) -> bool:
	return item_count(item_id) > 0


func item_count(item_id: String) -> int:
	return int(inventory_counts.get(item_id, 0))


func is_hotbar_item(item_id: String) -> bool:
	# 功能类（门禁卡/工具/武器/饰品）放物品栏，其余道具与材料放背包
	var def := item_definition(item_id)
	return HOTBAR_TYPES.has(str(def.get("type", "")))


func hotbar_capacity() -> int:
	return hotbar_slots


func hotbar_count() -> int:
	var n := 0
	for item_id in hotbar:
		if item_id != "":
			n += 1
	return n


func backpack_count() -> int:
	var n := 0
	for item_id in backpack:
		if item_id != "":
			n += 1
	return n


func hotbar_full() -> bool:
	return slot_find_empty(true) < 0


func backpack_full() -> bool:
	return slot_find_empty(false) < 0


func hotbar_item(index: int) -> String:
	_ensure_slot_arrays()
	if index < 0 or index >= hotbar.size():
		return ""
	return hotbar[index]


func backpack_item(index: int) -> String:
	_ensure_slot_arrays()
	if index < 0 or index >= backpack.size():
		return ""
	return backpack[index]


func slot_item(in_hotbar: bool, index: int) -> String:
	return hotbar_item(index) if in_hotbar else backpack_item(index)


func slot_find_empty(in_hotbar: bool) -> int:
	_ensure_slot_arrays()
	var slots: Array[String] = hotbar if in_hotbar else backpack
	for i in slots.size():
		if slots[i] == "":
			return i
	return -1


func _ensure_slot_arrays() -> void:
	if hotbar.size() != hotbar_slots:
		hotbar.resize(hotbar_slots)
	if backpack.size() != BACKPACK_SIZE:
		backpack.resize(BACKPACK_SIZE)


func enter_depth(region_id: String) -> void:
	# 每往下一层区域，物品栏扩容 +1（只增不减，死亡时由 revive 重置）
	var depth: int = int({
		"dorm": 0, "light": 1, "heavy": 2, "power": 3, "o5": 4,
	}.get(region_id, 0))
	if depth <= max_depth:
		return
	max_depth = depth
	var target := mini(HOTBAR_BASE + max_depth, HOTBAR_MAX)
	if target == hotbar_slots:
		return
	hotbar_slots = target
	hotbar.resize(hotbar_slots)
	backpack.resize(BACKPACK_SIZE)
	EventBus.emit_toast("物品栏扩容至 %d 格（死亡后扩容失效）" % hotbar_slots)
	EventBus.inventory_changed.emit()


func item_container(item_id: String) -> String:
	# 返回 "hotbar" / "backpack" / ""
	_ensure_slot_arrays()
	if hotbar.has(item_id):
		return "hotbar"
	if backpack.has(item_id):
		return "backpack"
	return ""


func add_item(item_id: String, count := 1) -> bool:
	if count <= 0 or item_definition(item_id).is_empty():
		return false
	_ensure_slot_arrays()
	if item_count(item_id) > 0:
		# 同一件物品只占一格，数量累加
		inventory_counts[item_id] = item_count(item_id) + count
		EventBus.inventory_changed.emit()
		EventBus.item_picked.emit(item_id)
		return true
	var prefer_hotbar := is_hotbar_item(item_id)
	var index := slot_find_empty(prefer_hotbar)
	if index < 0:
		# 首选容器满了，自动落到另一个容器
		prefer_hotbar = not prefer_hotbar
		index = slot_find_empty(prefer_hotbar)
	if index < 0:
		return false
	if prefer_hotbar:
		hotbar[index] = item_id
	else:
		backpack[index] = item_id
	inventory_counts[item_id] = count
	EventBus.inventory_changed.emit()
	EventBus.item_picked.emit(item_id)
	return true


func remove_item(item_id: String, count := 1) -> bool:
	if not has_item(item_id):
		return false
	var left := item_count(item_id) - count
	if left <= 0:
		inventory_counts.erase(item_id)
		_erase_slot(item_id)
		if equipped_item == item_id:
			equipped_item = ""
	else:
		inventory_counts[item_id] = left
	EventBus.inventory_changed.emit()
	return true


func _erase_slot(item_id: String) -> void:
	_ensure_slot_arrays()
	for i in hotbar.size():
		if hotbar[i] == item_id:
			hotbar[i] = ""
	for i in backpack.size():
		if backpack[i] == item_id:
			backpack[i] = ""


func _restore_item(item_id: String, count: int) -> void:
	# 读档时按分类把物品放回第一个空格，不触发信号
	if item_definition(item_id).is_empty() or count <= 0:
		return
	if item_count(item_id) > 0:
		inventory_counts[item_id] = item_count(item_id) + count
		return
	var prefer := is_hotbar_item(item_id)
	var index := slot_find_empty(prefer)
	if index < 0:
		prefer = not prefer
		index = slot_find_empty(prefer)
	if index < 0:
		return
	if prefer:
		hotbar[index] = item_id
	else:
		backpack[index] = item_id
	inventory_counts[item_id] = count


func place_item(item_id: String, count: int, to_hotbar: bool, index := -1) -> bool:
	# 把手上的物品放进指定格的槽位（index = -1 时找第一个空格）
	if item_id == "" or count <= 0:
		return false
	_ensure_slot_arrays()
	if item_count(item_id) > 0:
		# 手上物品与已存在条目相同：合并
		inventory_counts[item_id] = item_count(item_id) + count
		EventBus.inventory_changed.emit()
		return true
	var target := index
	if target < 0 or target >= (hotbar_slots if to_hotbar else BACKPACK_SIZE):
		target = slot_find_empty(to_hotbar)
		if target < 0:
			return false
	var current := slot_item(to_hotbar, target)
	if current != "":
		return false
	if to_hotbar:
		hotbar[target] = item_id
	else:
		backpack[target] = item_id
	inventory_counts[item_id] = count
	EventBus.inventory_changed.emit()
	return true


func exchange_slot(item_id: String, count: int, to_hotbar: bool, index: int) -> Dictionary:
	# 将手上物品放进指定格；若该格已有别的物品则交换，返回被换出的物品
	_ensure_slot_arrays()
	var result := {"ok": false, "displaced": "", "displaced_count": 0}
	if item_id == "" or count <= 0:
		return result
	if index < 0 or index >= (hotbar_slots if to_hotbar else BACKPACK_SIZE):
		return result
	var current := slot_item(to_hotbar, index)
	if current == "":
		if place_item(item_id, count, to_hotbar, index):
			result["ok"] = true
		return result
	if current == item_id:
		if place_item(item_id, count, to_hotbar, index):
			result["ok"] = true
		return result
	# 交换：取出原物品，放入手上的物品
	var old_count := item_count(current)
	inventory_counts.erase(current)
	if to_hotbar:
		hotbar[index] = item_id
	else:
		backpack[index] = item_id
	inventory_counts[item_id] = count
	EventBus.inventory_changed.emit()
	result["ok"] = true
	result["displaced"] = current
	result["displaced_count"] = old_count
	return result


func move_item(item_id: String, to_hotbar: bool) -> bool:
	# 玩家手动在物品栏与背包之间搬运（放到目标容器的第一个空格）
	if not has_item(item_id):
		return false
	_ensure_slot_arrays()
	if to_hotbar == hotbar.has(item_id):
		return true
	var index := slot_find_empty(to_hotbar)
	if index < 0:
		return false
	_erase_slot(item_id)
	if to_hotbar:
		hotbar[index] = item_id
	else:
		backpack[index] = item_id
	EventBus.inventory_changed.emit()
	return true


func drop_item(item_id: String, count := 1) -> bool:
	# 丢弃到地上：由 GameController 监听 item_dropped 生成掉落物
	if not has_item(item_id):
		return false
	var n := mini(count, item_count(item_id))
	remove_item(item_id, n)
	EventBus.item_dropped.emit(item_id, n)
	return true


func drop_random_item() -> String:
	# 死亡惩罚：随机丢失一件物品（整叠）
	if inventory_counts.is_empty():
		return ""
	var ids := inventory_counts.keys()
	var item_id := str(ids[randi() % ids.size()])
	var n := item_count(item_id)
	remove_item(item_id, n)
	return item_id


func _shrink_hotbar_on_death() -> void:
	# 死亡后扩容失效：物品栏回到 5 格，扩容部分的物品转入背包（背包满则留在物品栏避免丢失）
	_ensure_slot_arrays()
	var overflow: Array[String] = []
	var i := hotbar.size() - 1
	while i >= HOTBAR_BASE:
		if hotbar[i] != "":
			overflow.append(hotbar[i])
			hotbar[i] = ""
		i -= 1
	hotbar.resize(HOTBAR_BASE)
	hotbar_slots = HOTBAR_BASE
	max_depth = 0
	for item_id in overflow:
		var index := slot_find_empty(false)
		if index >= 0:
			backpack[index] = item_id
		else:
			var free_hotbar := slot_find_empty(true)
			if free_hotbar >= 0:
				hotbar[free_hotbar] = item_id
	if not overflow.is_empty():
		EventBus.emit_toast("物品栏扩容失效，%d 件物品已转入背包" % overflow.size())
	EventBus.inventory_changed.emit()


func item_definition(item_id: String) -> Dictionary:
	return item_db.get(item_id, {})


# --- 门禁与区域 ---

func has_card(level: String) -> bool:
	return bool(cards.get(level, false))


func grant_card(level: String) -> void:
	cards[level] = true


func region_state(region_id: String) -> Dictionary:
	return region_states.get(region_id, {})


func set_alarm(level: int, region_id := "") -> void:
	alarm_level = clampi(level, 0, 2)
	if region_id != "" and region_states.has(region_id):
		region_states[region_id]["alarm"] = level
	EventBus.alarm_changed.emit(alarm_level, region_id)


func modify_containment(region_id: String, delta: float) -> void:
	if not region_states.has(region_id):
		return
	var state: Dictionary = region_states[region_id]
	var value := clampf(float(state["containment"]) + delta, 0.0, REGION_CONTAINMENT_MAX)
	state["containment"] = value
	EventBus.containment_changed.emit(region_id, value)
	_update_alarm_for(region_id, value)
	if value <= 0.0:
		_set_breached(region_id)


func _update_alarm_for(region_id: String, value: float) -> void:
	# 收容强度跌破阈值自动升级警报：<70 黄，<30 红
	var ratio := value / REGION_CONTAINMENT_MAX
	var target := 0
	if ratio < 0.3:
		target = 2
	elif ratio < 0.7:
		target = 1
	var state: Dictionary = region_states[region_id]
	if target > int(state.get("alarm", 0)):
		state["alarm"] = target
		alarm_level = target
		EventBus.alarm_changed.emit(target, region_id)
		if target == 2:
			EventBus.broadcast_received.emit(
				"[Site-19广播] %s 收容强度危急，警报升为红色。" % region_display_name(region_id), true
			)


func _set_breached(region_id: String) -> void:
	var state: Dictionary = region_states[region_id]
	if state.get("breached", false):
		return
	state["breached"] = true
	state["alarm"] = 2
	EventBus.region_breached.emit(region_id)
	EventBus.broadcast_received.emit(
		"[Site-19广播] %s 收容强度归零，区域收容失效。" % region_display_name(region_id), true
	)


func region_display_name(region_id: String) -> String:
	return {
		"dorm": "D级宿舍区",
		"light": "轻收容区",
		"heavy": "重收容区",
		"power": "地下供能层",
		"o5": "O5应急室",
	}.get(region_id, region_id)


# --- 存档 ---

func save_game() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"hp": hp,
		"max_hp": base_max_hp,
		"contamination": contamination,
		"hotbar": hotbar,
		"backpack": backpack,
		"inventory_counts": inventory_counts,
		"hotbar_slots": hotbar_slots,
		"max_depth": max_depth,
		"equipped_item": equipped_item,
		"cards": cards,
		"flags": flags,
		"region_states": region_states,
		"current_region": current_region,
		"unlocked_endings": unlocked_endings,
		"deaths": deaths,
		"play_time": play_time,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_game() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed
	var version := int(data.get("version", 0))
	if version < 1 or version > SAVE_VERSION:
		return false
	base_max_hp = float(data.get("max_hp", DEFAULT_MAX_HP))
	max_hp = base_max_hp * (KONAMI_HP_MULT if konami_active else 1.0)
	hp = minf(float(data.get("hp", max_hp)), max_hp)
	contamination = float(data.get("contamination", 0.0))
	hotbar.clear()
	backpack.clear()
	inventory_counts.clear()
	hotbar_slots = clampi(int(data.get("hotbar_slots", HOTBAR_BASE)), HOTBAR_BASE, HOTBAR_MAX)
	hotbar.resize(hotbar_slots)
	backpack.resize(BACKPACK_SIZE)
	if version >= 3:
		# v3：固定槽位存档，直接还原每个格子
		var saved_hotbar: Array = data.get("hotbar", [])
		for i in mini(saved_hotbar.size(), hotbar.size()):
			hotbar[i] = str(saved_hotbar[i])
		var saved_backpack: Array = data.get("backpack", [])
		for i in mini(saved_backpack.size(), backpack.size()):
			backpack[i] = str(saved_backpack[i])
		inventory_counts = data.get("inventory_counts", {})
	elif version == 2:
		# v2：紧凑数组，按分类重新填入固定槽位
		var saved_counts: Dictionary = data.get("inventory_counts", {})
		for item_id in data.get("inventory", []):
			_restore_item(str(item_id), int(saved_counts.get(str(item_id), 1)))
		for item_id in data.get("backpack", []):
			_restore_item(str(item_id), int(saved_counts.get(str(item_id), 1)))
	else:
		# v1：只有单栏 inventory
		var old_counts: Dictionary = data.get("inventory_counts", {})
		for item_id in data.get("inventory", []):
			_restore_item(str(item_id), int(old_counts.get(str(item_id), 1)))
	equipped_item = str(data.get("equipped_item", ""))
	max_depth = int(data.get("max_depth", 0))
	cards = data.get("cards", cards)
	flags = data.get("flags", {})
	region_states = data.get("region_states", region_states)
	current_region = str(data.get("current_region", ""))
	unlocked_endings.assign(data.get("unlocked_endings", []))
	deaths = int(data.get("deaths", 0))
	play_time = float(data.get("play_time", 0.0))
	dead = false
	EventBus.emit_hp_changed(hp, max_hp)
	EventBus.emit_contamination(contamination)
	EventBus.inventory_changed.emit()
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _load_item_db() -> void:
	var path := "res://data/items.json"
	if not FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		item_db = parsed.get("items", {})


# --- 流程控制 ---

func new_game() -> void:
	_reset_run_state()
	play_time = 0.0
	EventBus.emit_hp_changed(hp, max_hp)
	EventBus.emit_contamination(contamination)
	EventBus.inventory_changed.emit()


func revive() -> void:
	# D级重生：保留区域进度，随机丢失一件物品；物品栏扩容失效
	dead = false
	death_cause = ""
	hp = max_hp
	poison_dps = 0.0
	contamination = 0.0
	stun_time = 0.0
	slow_time = 0.0
	slow_ratio = 1.0
	invisibility_time = 0.0
	painkiller_time = 0.0
	speed_multiplier = 1.0
	cognitive_immunity = false
	_shrink_hotbar_on_death()
	var lost := drop_random_item()
	EventBus.emit_hp_changed(hp, max_hp)
	EventBus.emit_contamination(contamination)
	if lost != "":
		var def := item_definition(lost)
		EventBus.emit_toast("重生时丢失了：" + str(def.get("name", lost)))
	EventBus.player_respawned.emit()
