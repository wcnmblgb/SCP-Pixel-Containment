class_name ItemUse
extends RefCounted
## 道具使用逻辑：按 items.json 的 type 分发效果与副作用

const TASER_RADIUS := 52.0
const CHAIN_RADIUS := 48.0


static func use(item_id: String, player: Player) -> Dictionary:
	var def := GameState.item_definition(item_id)
	if def.is_empty():
		return {"ok": false, "message": "未知物品"}
	match str(def.get("type", "")):
		"keycard":
			return _use_keycard(def)
		"heal":
			return _use_heal(item_id, def)
		"heal_buff":
			return _use_heal_buff(item_id, def)
		"cure":
			return _use_cure(item_id)
		"battery":
			return _use_battery(item_id)
		"taser":
			return _use_taser(item_id, def, player)
		"chains":
			return _use_chains(item_id, player)
		"hat":
			return _use_hat(item_id, def)
		"ring":
			return _use_ring(item_id, def)
		"panacea":
			return _use_panacea(item_id, def)
		"summon_potion":
			return _use_summon(item_id, def, player)
		"helmet":
			return _use_helmet(item_id, def)
		"amnestic":
			return _use_amnestic(item_id, def)
		"tool":
			return {"ok": false, "message": "对舱门或通风口按 E 使用工具"}
		"material":
			return {"ok": false, "message": "制作材料，需在合成台使用"}
		"protocol":
			return {"ok": false, "message": "需在O5应急室终端使用"}
		_:
			return {"ok": false, "message": "该物品暂无法直接使用"}


static func _use_keycard(def: Dictionary) -> Dictionary:
	var level := str(def.get("level", ""))
	if level == "":
		return {"ok": false, "message": "无效门禁卡"}
	if GameState.has_card(level):
		return {"ok": true, "message": "已拥有该门禁权限"}
	GameState.grant_card(level)
	AudioManager.play("click", -6)
	return {"ok": true, "message": "已获得门禁权限：" + str(def.get("name", level))}


static func _use_heal(item_id: String, def: Dictionary) -> Dictionary:
	if GameState.hp >= GameState.max_hp:
		return {"ok": false, "message": "生命已满"}
	GameState.heal(float(def.get("heal", 40)))
	GameState.remove_item(item_id)
	AudioManager.play("potion", -6)
	return {"ok": true, "message": "使用医疗包，恢复生命"}


static func _use_heal_buff(item_id: String, def: Dictionary) -> Dictionary:
	GameState.heal(float(def.get("heal", 15)))
	GameState.painkiller_time = float(def.get("duration", 30.0))
	GameState.remove_item(item_id)
	AudioManager.play("potion", -8)
	return {"ok": true, "message": "使用止痛药，30 秒内忽略减速"}


static func _use_cure(item_id: String) -> Dictionary:
	GameState.clear_poison()
	GameState.remove_item(item_id)
	return {"ok": true, "message": "饮用净化水，中毒已清除"}


static func _use_battery(item_id: String) -> Dictionary:
	var charges := int(GameState.flags.get("taser_charges", 3))
	if charges >= 3:
		return {"ok": false, "message": "电击枪电量已满"}
	GameState.flags["taser_charges"] = charges + 1
	GameState.remove_item(item_id)
	return {"ok": true, "message": "电击枪电量 +1"}


static func _use_taser(item_id: String, def: Dictionary, player: Player) -> Dictionary:
	var charges := int(GameState.flags.get("taser_charges", 3))
	if charges <= 0:
		return {"ok": false, "message": "电击枪没电了，需要电池"}
	var target := _nearest_entity(player, TASER_RADIUS)
	if target == null:
		return {"ok": false, "message": "附近没有可电击目标"}
	if target.has_method("blocks_taser") and bool(target.blocks_taser()):
		return {"ok": false, "message": "电击对SCP-173无效"}
	GameState.flags["taser_charges"] = charges - 1
	if target.has_method("take_damage"):
		target.take_damage(float(def.get("damage", 15)) * GameState.damage_multiplier, "taser", Vector2.ZERO)
	if target.has_method("stun_entity"):
		target.stun_entity(float(def.get("stun", 2.0)))
	AudioManager.play("freeze", -6)
	return {"ok": true, "message": "电击命中，目标眩晕 2 秒（剩余 %d 发）" % GameState.flags["taser_charges"]}


static func _use_chains(item_id: String, player: Player) -> Dictionary:
	var target := _nearest_entity(player, CHAIN_RADIUS)
	if target == null:
		return {"ok": false, "message": "附近没有可束缚目标"}
	if target.has_method("is_small") and not bool(target.is_small()):
		return {"ok": false, "message": "对大型/Keter级实体无效"}
	if target.has_method("bind_entity"):
		target.bind_entity(3.0)
	else:
		return {"ok": false, "message": "该目标无法被束缚"}
	GameState.remove_item(item_id)
	AudioManager.play("click", -6)
	return {"ok": true, "message": "收容锁链生效，目标被束缚 3 秒"}


static func _use_hat(item_id: String, def: Dictionary) -> Dictionary:
	var now := Time.get_ticks_msec() / 1000.0
	var ready_at := float(GameState.flags.get("hat_ready_at", 0.0))
	if now < ready_at:
		return {"ok": false, "message": "遗忘帽冷却中（剩余 %d 秒）" % int(ready_at - now)}
	GameState.invisibility_time = float(def.get("invisible", 30.0))
	GameState.flags["hat_ready_at"] = now + float(def.get("cooldown", 300.0))
	GameState.add_contamination(float(def.get("contamination", 15)))
	AudioManager.play("enderman_teleport", -8)
	return {"ok": true, "message": "戴上遗忘帽，实体将忽略你 30 秒"}


static func _use_ring(_item_id: String, def: Dictionary) -> Dictionary:
	if bool(GameState.flags.get("ring_wearing", false)):
		GameState.flags["ring_wearing"] = false
		GameState.cognitive_immunity = false
		GameState.poison_dps = 0.0
		return {"ok": true, "message": "取下玉戒指，中毒停止"}
	GameState.flags["ring_wearing"] = true
	GameState.cognitive_immunity = true
	GameState.poison_dps = float(def.get("poison", 0.5))
	return {"ok": true, "message": "佩戴玉戒指：免疫精神控制，持续中毒"}


static func _use_panacea(item_id: String, def: Dictionary) -> Dictionary:
	GameState.hp = GameState.max_hp
	GameState.clear_poison()
	GameState.contamination = 0.0
	GameState.immunity_time = float(def.get("immunity", 120.0))
	GameState.remove_item(item_id)
	AudioManager.play("use_totem", -4)
	EventBus.emit_hp_changed(GameState.hp, GameState.max_hp)
	EventBus.emit_contamination(GameState.contamination)
	return {"ok": true, "message": "SCP-500 生效：负面清除，120 秒免疫"}


static func _use_summon(item_id: String, def: Dictionary, player: Player) -> Dictionary:
	GameState.add_contamination(float(def.get("contamination", 40)))
	var game := player.get_tree().get_first_node_in_group("game_controller")
	if game != null and game.has_method("spawn_entity_at"):
		game.spawn_entity_at(str(def.get("spawn", "flesh_beast")), player.global_position + Vector2(20, 0))
	else:
		return {"ok": false, "message": "当前区域无法召唤实体"}
	GameState.remove_item(item_id)
	AudioManager.play("wither_spawn", -6)
	return {"ok": true, "message": "血肉实体已被召唤，污染值 +40"}


static func _use_helmet(item_id: String, def: Dictionary) -> Dictionary:
	var item_name := str(def.get("name", "头盔"))
	if bool(GameState.flags.get("helmet_wearing", false)):
		GameState.flags["helmet_wearing"] = false
		GameState.cognitive_immunity = false
		GameState.armor_ratio = 1.0
		var factor := float(GameState.flags.get("helmet_factor", 1.0))
		GameState.speed_multiplier = clampf(GameState.speed_multiplier / maxf(0.2, factor), 0.3, 2.0)
		GameState.flags["helmet_factor"] = 1.0
		GameState.flags["helmet_item"] = ""
		return {"ok": true, "message": "取下" + item_name}
	GameState.flags["helmet_wearing"] = true
	GameState.flags["helmet_item"] = item_id
	GameState.cognitive_immunity = true
	var factor := (1.0 - float(def.get("speed_penalty", 0.1))) * (1.0 + float(def.get("speed_bonus", 0.0)))
	GameState.flags["helmet_factor"] = factor
	GameState.speed_multiplier = clampf(GameState.speed_multiplier * factor, 0.3, 2.0)
	GameState.armor_ratio = clampf(1.0 - float(def.get("armor_bonus", 0.0)), 0.1, 1.0)
	var speed_text := ""
	if float(def.get("speed_bonus", 0.0)) > 0.0:
		speed_text = "，速度 +%d%%" % int(float(def.get("speed_bonus")) * 100.0)
	elif float(def.get("speed_penalty", 0.0)) > 0.0:
		speed_text = "，速度 -%d%%" % int(float(def.get("speed_penalty")) * 100.0)
	return {"ok": true, "message": "戴上%s：免疫认知危害%s" % [item_name, speed_text]}


static func _use_amnestic(item_id: String, def: Dictionary) -> Dictionary:
	GameState.add_contamination(float(def.get("contamination", 20)))
	GameState.flags["map_marks"] = []
	GameState.remove_item(item_id)
	AudioManager.play("potion", -8)
	return {"ok": true, "message": "记忆消除完成，地图标记已清空"}


static func _nearest_entity(player: Player, radius: float) -> Node:
	var best: Node = null
	var best_dist := radius * radius
	for node in player.get_tree().get_nodes_in_group("entity"):
		if not is_instance_valid(node):
			continue
		var dist := player.global_position.distance_squared_to(node.global_position)
		if dist < best_dist:
			best_dist = dist
			best = node
	return best
