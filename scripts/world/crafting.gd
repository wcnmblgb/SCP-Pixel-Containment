extends Area2D
## 合成台：用 3 个收容合金锭制作心灵遮断头盔

const ALLOY_COST := 3
var used := false


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true


func interact_prompt(_player: Node) -> String:
	return "合成台：3 收容合金锭 -> 心灵遮断头盔"


func interact(_player: Node) -> void:
	if GameState.has_item("scp148_helmet"):
		EventBus.emit_toast("你已拥有心灵遮断头盔")
		return
	if GameState.item_count("scp148_alloy") < ALLOY_COST:
		EventBus.emit_toast("材料不足：需要 3 个收容合金锭")
		return
	if GameState.backpack_full():
		EventBus.emit_toast("背包已满，无法放入合成品")
		return
	for i in ALLOY_COST:
		GameState.remove_item("scp148_alloy")
	GameState.add_item("scp148_helmet")
	AudioManager.play("anvil_buy", -4)
	EventBus.emit_toast("合成完成：心灵遮断头盔")
