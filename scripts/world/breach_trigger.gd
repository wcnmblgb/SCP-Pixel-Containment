extends Area2D
## 收容舱触发区：玩家靠近即在走廊触发收容失效（强制开门 + Boss 战）

signal player_entered(containment: Dictionary)

var containment: Dictionary = {}
var _fired := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1          # 只检测玩家层
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func setup(def: Dictionary) -> void:
	containment = def


func _on_body_entered(body: Node2D) -> void:
	if _fired:
		return
	if not body.is_in_group("player"):
		return
	_fired = true
	player_entered.emit(containment)


func rearm() -> void:
	_fired = false
