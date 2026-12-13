extends Node2D
## 伤害与提示飘字节点：支持附带原版像素小图标，通过 Tween 向上弹出并渐隐销毁

@onready var icon_rect: TextureRect = $Row/Icon
@onready var label: Label = $Row/Label


func setup(text: String, color: Color = Color.WHITE, scale_factor: float = 1.0, icon_path: String = "") -> void:
	if not is_inside_tree():
		await ready
	if not is_inside_tree():
		return
	label.text = text
	label.modulate = color
	if not icon_path.is_empty():
		var tex := load(icon_path) as Texture2D
		if tex != null:
			icon_rect.texture = tex
			icon_rect.visible = true
		else:
			icon_rect.visible = false
	else:
		icon_rect.visible = false

	scale = Vector2.ONE * scale_factor * 0.36
	position += Vector2(randf_range(-5.0, 5.0), randf_range(-6.0, -2.0))

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position", position + Vector2(randf_range(-6.0, 6.0), -18.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.55).set_delay(0.15)
	tween.chain().tween_callback(queue_free)
