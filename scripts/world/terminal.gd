extends Area2D
## 终端/机关：公告、发电机维修、应急收容协议、蛇之手涂鸦

var region_id := ""
var kind := "notice"
var label := "终端"
var text := ""
var contamination := 0.0
var durability_cost := 5
var used := false


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true


func setup(rid: String, def: Dictionary) -> void:
	region_id = rid
	kind = str(def.get("kind", "notice"))
	label = str(def.get("label", "终端"))
	text = str(def.get("text", ""))
	contamination = float(def.get("contamination", 0.0))
	durability_cost = int(def.get("durability_cost", 5))


func interact_prompt(_player: Node) -> String:
	if kind == "generator" and bool(GameState.flags.get("power_on", false)):
		return "主发电机正在运转"
	if kind == "notice" and contamination > 0.0 and used:
		return "再读 " + label + "（已无新的认知危害）"
	return "使用 " + label


func interact(_player: Node) -> void:
	match kind:
		"generator":
			_use_generator()
		"protocol":
			_use_protocol()
		"snake":
			_use_snake()
		_:
			_use_notice()


func _use_notice() -> void:
	AudioManager.play("click", -6)
	if contamination <= 0.0:
		EventBus.emit_toast(text if text != "" else label + "：无响应")
		return
	if used:
		# 认知危害只在第一次接触时生效，不能反复刷污染
		EventBus.emit_toast("你已经受过一次刺激，这些符号不再让你产生反应。")
		return
	used = true
	GameState.add_contamination(contamination)
	EventBus.broadcast_received.emit("[Site-19广播] " + text, true)


func _use_generator() -> void:
	if bool(GameState.flags.get("power_on", false)):
		EventBus.emit_toast("主发电机已恢复供能")
		return
	var tool := ""
	if GameState.has_item("multitool"):
		tool = "multitool"
	elif GameState.has_item("alloy_tool"):
		tool = "alloy_tool"
	if tool == "":
		EventBus.emit_toast("需要多功能工具才能维修发电机")
		return
	var def := GameState.item_definition(tool)
	var key := "durability_" + tool
	var durability := float(GameState.flags.get(key, float(def.get("durability", 100))))
	if durability < durability_cost:
		EventBus.emit_toast("工具耐久不足")
		return
	GameState.flags[key] = durability - durability_cost
	GameState.flags["power_on"] = true
	GameState.modify_containment(region_id, 5.0)
	AudioManager.play("levelup", -4)
	EventBus.broadcast_received.emit("[Site-19广播] 主发电机已修复，O5应急电梯供能恢复。", false)
	EventBus.emit_toast("发电机修复完成，工具耐久 -%d" % durability_cost)


func _use_protocol() -> void:
	if not bool(GameState.flags.get("power_on", false)):
		EventBus.emit_toast("供能未恢复，应急收容协议无法启动")
		return
	if not GameState.has_card("o5"):
		EventBus.emit_toast("需要 O5 门禁卡")
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.has_method("show_choice"):
		return
	hud.show_choice("应急收容协议", [
		{"id": "restart", "text": "重启全站收容"},
		{"id": "nuke", "text": "触发核爆"},
		{"id": "cancel", "text": "取消"},
	], func(option_id: String) -> void:
		if option_id in ["restart", "nuke"]:
			EventBus.ending_triggered.emit(option_id)
	)


func _use_snake() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.has_method("show_choice"):
		return
	hud.show_choice("蛇之手涂鸦", [
		{"id": "join", "text": "加入蛇之手"},
		{"id": "leave", "text": "离开"},
	], func(option_id: String) -> void:
		if option_id == "join":
			EventBus.ending_triggered.emit("snake")
	)
