extends Area2D
## 通风管道：进入后移动速度降为 3 m/s

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		body.in_vent = true


func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		body.in_vent = false
