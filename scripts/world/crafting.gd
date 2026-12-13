extends Area2D
## 合成台：按稀有度分级的合成配方（铁锭 → 金锭 → 钻石 → 下界合金锭）

const RECIPES := [
	{
		"id": "iron_medkit",
		"name": "医疗包 x1",
		"need": {"scrap_iron": 3},
		"give": [{"item": "medkit", "count": 1}],
		"grade": "C",
	},
	{
		"id": "gold_diamond",
		"name": "SCP-148 心灵遮断合金 x1",
		"need": {"alloy_ingot": 3},
		"give": [{"item": "scp148_alloy", "count": 1}],
		"grade": "B",
	},
	{
		"id": "diamond_helmet",
		"name": "心灵遮断头盔 x1",
		"need": {"scp148_alloy": 3},
		"give": [{"item": "scp148_helmet", "count": 1}],
		"grade": "A",
	},
	{
		"id": "netherite_helmet",
		"name": "下界合金遮断头盔 x1",
		"need": {"netherite_alloy": 3},
		"give": [{"item": "netherite_helmet", "count": 1}],
		"grade": "S",
	},
]


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true


func interact_prompt(_player: Node) -> String:
	return "合成台：按 E 打开配方（铁锭→金锭→钻石→下界合金）"


func _recipe_available(recipe: Dictionary) -> bool:
	var need: Dictionary = recipe.get("need", {})
	for item_id in need:
		if GameState.item_count(str(item_id)) < int(need[item_id]):
			return false
	return true


func _recipe_text(recipe: Dictionary) -> String:
	var parts: Array[String] = []
	var need: Dictionary = recipe.get("need", {})
	for item_id in need:
		var def := GameState.item_definition(str(item_id))
		parts.append("%s x%d" % [str(def.get("name", item_id)), int(need[item_id])])
	var ok := "可合成" if _recipe_available(recipe) else "材料不足"
	return "%s  ←  %s（%s）" % [str(recipe.get("name", "")), " + ".join(parts), ok]


func interact(_player: Node) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	var options: Array = []
	for recipe in RECIPES:
		options.append({"id": str(recipe["id"]), "text": _recipe_text(recipe)})
	options.append({"id": "cancel", "text": "离开合成台"})
	AudioManager.play("click", -8)
	if hud == null or not hud.has_method("show_choice"):
		_try_craft(str(RECIPES[0]["id"]))
		return
	hud.show_choice("合成台", options, func(option_id: String) -> void:
		_try_craft(option_id)
	)


func _try_craft(recipe_id: String) -> void:
	if recipe_id == "cancel":
		return
	for recipe in RECIPES:
		if str(recipe["id"]) != recipe_id:
			continue
		if not _recipe_available(recipe):
			EventBus.emit_toast("材料不足：" + _recipe_text(recipe))
			return
		# 先检查产物能不能放得下（背包满时不让材料白白消失）
		for entry in recipe.get("give", []):
			var item := str(entry.get("item", ""))
			if GameState.has_item(item):
				continue
			if GameState.is_hotbar_item(item):
				if GameState.hotbar_full():
					EventBus.emit_toast("物品栏已满，无法放入合成品")
					return
			elif GameState.backpack_full():
				EventBus.emit_toast("背包已满，无法放入合成品")
				return
		var need: Dictionary = recipe.get("need", {})
		for item_id in need:
			GameState.remove_item(str(item_id), int(need[item_id]))
		for entry in recipe.get("give", []):
			GameState.add_item(str(entry.get("item", "")), int(entry.get("count", 1)))
		AudioManager.play("anvil_buy", -4)
		EventBus.emit_toast("合成完成：" + str(recipe.get("name", "")))
		return
