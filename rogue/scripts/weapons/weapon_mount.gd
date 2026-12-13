extends Node2D
## 模块化武器挂点容器：根据 RogueState.weapons 动态激活并刷新各武器等级

var _weapon_nodes: Dictionary = {}


func _ready() -> void:
	RogueState.weapons_changed.connect(_sync_weapons)
	_sync_weapons()


func _sync_weapons() -> void:
	# 清理已被替换或移除的旧武器节点
	for existing_wid: String in _weapon_nodes.keys():
		if RogueState.get_weapon_level(existing_wid) <= 0:
			var old_node: Node = _weapon_nodes[existing_wid]
			if is_instance_valid(old_node):
				old_node.set_process(false)
				old_node.set_process_input(false)
				if old_node.has_method("clear_pending_bursts"):
					old_node.clear_pending_bursts()
				old_node.queue_free()
			_weapon_nodes.erase(existing_wid)

	for wid: String in RogueState.weapons.keys():
		var lv: int = RogueState.get_weapon_level(wid)
		if lv > 0 and not _weapon_nodes.has(wid):
			var node: Node = _create_weapon_node(wid)
			if node != null:
				add_child(node)
				_weapon_nodes[wid] = node
		if _weapon_nodes.has(wid) and _weapon_nodes[wid].has_method("set_weapon_level"):
			_weapon_nodes[wid].set_weapon_level(lv)


func _create_weapon_node(wid: String) -> Node:
	var script_map: Dictionary = {
		"sword": "res://rogue/scripts/weapons/sword_weapon.gd",
		"ranged": "res://rogue/scripts/weapons/ranged_weapon.gd",
		"axe": "res://rogue/scripts/weapons/axe_weapon.gd",
		"spear": "res://rogue/scripts/weapons/spear_weapon.gd",
		"fireball": "res://rogue/scripts/weapons/fireball_weapon.gd",
		"poison_potion": "res://rogue/scripts/weapons/potion_weapon.gd",
		"blaze_aura": "res://rogue/scripts/weapons/blaze_aura_weapon.gd",
		"trident": "res://rogue/scripts/weapons/trident_weapon.gd",
		"mace": "res://rogue/scripts/weapons/mace_weapon.gd",
		"sonic_boom": "res://rogue/scripts/weapons/sonic_boom_weapon.gd",
		"evo_inferno_meteor": "res://rogue/scripts/weapons/evo_inferno_meteor_weapon.gd",
		"evo_soul_resonance": "res://rogue/scripts/weapons/evo_soul_resonance_weapon.gd",
		"evo_dragon_breath": "res://rogue/scripts/weapons/evo_dragon_breath_weapon.gd",
		"evo_storm_trident": "res://rogue/scripts/weapons/evo_storm_trident_weapon.gd",
		"evo_starfall_mace": "res://rogue/scripts/weapons/evo_starfall_mace_weapon.gd"
	}
	var path: String = script_map.get(wid, "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var script_res: Script = load(path)
	var weapon_node := Node2D.new()
	weapon_node.name = wid.capitalize().replace(" ", "")
	weapon_node.set_script(script_res)
	return weapon_node
