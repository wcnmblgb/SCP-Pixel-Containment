extends Area2D
## 储物箱：交互后从区域战利品表随机给一件物品

var loot: Array = []
var used := false

@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true


func setup(items: Array) -> void:
	loot = items


func interact_prompt(_player: Node) -> String:
	return "" if used else "搜索储物箱"


func interact(_player: Node) -> void:
	if used or loot.is_empty():
		return
	var item_id := str(loot[randi() % loot.size()])
	var def := GameState.item_definition(item_id)
	if not GameState.add_item(item_id):
		EventBus.emit_toast("背包与物品栏已满，无法拿取：" + str(def.get("name", item_id)))
		return
	used = true
	AudioManager.play("chest", -6)
	EventBus.emit_toast("获得：" + str(def.get("name", item_id)))
	_sprite.modulate = Color(0.45, 0.45, 0.5, 0.85)
