extends Node2D
## 收容失效封锁闸门：Boss 未击败前挡住走廊，收容成功后向上收起

var region_id := ""
var containment_id := ""
var is_open := false

@onready var _blocker: StaticBody2D = $Blocker
@onready var _segments: Node2D = $Segments
@onready var _warn: ColorRect = $Warn

var _built := false


func _ready() -> void:
	_build_visual()


func setup(rid: String, cid: String) -> void:
	region_id = rid
	containment_id = cid


func _build_visual() -> void:
	if _built:
		return
	_built = true
	var tex: Texture2D = null
	var path := "res://assets/textures/blocks/iron_door_bottom.png"
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	for i in 3:
		var seg := Sprite2D.new()
		seg.texture = tex
		seg.position = Vector2(0, -16 + i * 16)
		seg.modulate = Color(0.72, 0.78, 0.9)
		_segments.add_child(seg)
	# 顶部与底部的红色警示横条
	_warn.color = Color(0.9, 0.2, 0.2, 0.85)
	_warn.position = Vector2(-8, -24)
	_warn.size = Vector2(16, 3)


func open_gate() -> void:
	if is_open:
		return
	is_open = true
	_blocker.set_deferred("collision_layer", 0)
	_blocker.set_deferred("collision_mask", 0)
	AudioManager.play("click", -3, 0.7)
	if _warn != null:
		_warn.visible = false
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_segments, "position:y", -54.0, 0.45)
	tween.tween_property(_segments, "modulate:a", 0.0, 0.5)
	tween.tween_property(self, "modulate:a", 0.6, 0.5)
	EventBus.gate_state_changed.emit(region_id, containment_id, true)


func close_gate() -> void:
	if not is_open:
		return
	is_open = false
	_blocker.set_deferred("collision_layer", 4)
	_blocker.set_deferred("collision_mask", 0)
	_segments.position = Vector2.ZERO
	_segments.modulate.a = 1.0
	modulate.a = 1.0
	if _warn != null:
		_warn.visible = true
	EventBus.gate_state_changed.emit(region_id, containment_id, false)
