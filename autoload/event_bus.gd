extends Node
## 全局事件总线：系统之间只通过信号通信，保持低耦合

# 玩家状态
signal hp_changed(value: float, max_value: float)
signal contamination_changed(value: float)
signal player_damaged(amount: float, cause: String)
signal player_died(cause: String)
signal player_respawned()

# 物品与交互
signal inventory_changed()
signal inventory_toggled(open: bool)  # 背包面板开关（触屏按键据此在暂停时保留「背包」键）
signal item_used(item_id: String, ok: bool, message: String)
signal item_picked(item_id: String)
signal item_dropped(item_id: String, count: int)
signal interact_prompt_changed(text: String)
signal pickup_toast(text: String)

# 区域与收容
signal region_entered(region_id: String, display_name: String)
signal containment_changed(region_id: String, value: float)
signal alarm_changed(level: int, region_id: String)
signal region_breached(region_id: String)
signal door_state_changed(door_id: String, open: bool)

# 实体
signal entity_killed(entity_id: String, region_id: String, grade: String)
signal entity_alerted(entity_id: String, region_id: String)
signal hallucination_triggered()

# 收容舱 Boss 战（靠近收容舱 -> 收容失效 -> 击败才开路）
signal breach_zone_entered(region_id: String, containment: Dictionary)
signal breach_started(region_id: String, containment_id: String, display_name: String, max_hp: float)
signal breach_hp_changed(region_id: String, containment_id: String, hp: float, max_hp: float)
signal breach_cleared(region_id: String, containment_id: String, display_name: String)
signal gate_state_changed(region_id: String, containment_id: String, open: bool)

# 叙事
signal broadcast_received(text: String, urgent: bool)
signal objective_changed(text: String)
signal ending_triggered(ending_id: String)
signal game_paused_changed(paused: bool)


func emit_hp_changed(value: float, max_value: float) -> void:
	hp_changed.emit(value, max_value)


func emit_contamination(value: float) -> void:
	contamination_changed.emit(value)


func emit_prompt(text: String) -> void:
	interact_prompt_changed.emit(text)


func emit_toast(text: String) -> void:
	pickup_toast.emit(text)
