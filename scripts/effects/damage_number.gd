extends Node2D
## 伤害数字飘字：向上飘起并淡出，结束后自毁

var amount := 0
var start_pos := Vector2.ZERO

@onready var _label: Label = $Label


func _ready() -> void:
	_label.text = str(amount)
	global_position = start_pos
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "global_position:y", start_pos.y - 22.0, 0.55)
	tween.tween_property(self, "modulate:a", 0.0, 0.55)
	tween.set_parallel(false)
	tween.tween_callback(queue_free)
