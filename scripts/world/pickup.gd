extends Area2D
## 地面掉落物：悬浮 + 绕竖轴旋转（参考 Minecraft 掉落物），靠近按 E 拾取

var item_id := ""
var count := 1
var _float_time := 0.0
var _base_y := 0.0
var _display_name := ""
var _base_scale := Vector2(0.85, 0.85)

@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true
	z_index = 1


func setup(id: String, amount := 1) -> void:
	item_id = id
	count = maxi(amount, 1)
	# 在最终位置确定后再记录基准高度，避免掉落物被动画拉回原点
	_base_y = position.y
	var def := GameState.item_definition(id)
	_display_name = str(def.get("name", id))
	var icon := str(def.get("icon", ""))
	if icon != "" and ResourceLoader.exists(icon):
		_sprite.texture = load(icon) as Texture2D
	_sprite.modulate = Color(str(def.get("tint", "#ffffff")))
	_base_scale = Vector2(0.85, 0.85)
	_sprite.scale = _base_scale


func interact_prompt(_player: Node) -> String:
	if item_id == "":
		return ""
	if count > 1:
		return "拾取 %s ×%d" % [_display_name, count]
	return "拾取 " + _display_name


func interact(_player: Node) -> void:
	if item_id == "":
		return
	if not GameState.add_item(item_id, count):
		EventBus.emit_toast("背包与物品栏都满了，无法拾取 " + _display_name)
		return
	EventBus.emit_toast("获得：" + _display_name + ("" if count <= 1 else " ×%d" % count))
	AudioManager.play("orb", -12)
	queue_free()


func _process(delta: float) -> void:
	if _sprite == null:
		return
	_float_time += delta
	# 上下轻微悬浮
	position.y = _base_y - 3.0 + sin(_float_time * 2.6) * 2.0
	# 绕竖轴旋转：横向压扁 + 翻转，模拟 MC 掉落物的自转
	var phase := cos(_float_time * 2.2)
	var squash := 0.15 + 0.85 * absf(phase)
	_sprite.scale = Vector2(_base_scale.x * squash, _base_scale.y)
	_sprite.flip_h = phase < 0.0
