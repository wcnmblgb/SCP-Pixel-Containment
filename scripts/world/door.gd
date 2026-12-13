extends Area2D
class_name Door
## 舱门：需要对应门禁权限，开门时可以触发区域切换

signal entered(target_region: String)

const LEVEL_NAMES := {
	"d": "D级门禁卡",
	"researcher": "研究员门禁卡",
	"mtf": "MTF队长卡",
	"o5": "O5门禁卡",
}

var region_id := ""
var level := ""
var label := "舱门"
var to_region := ""
var open := false

@onready var _blocker: StaticBody2D = $Blocker
@onready var _visual: Sprite2D = $Visual
@onready var _top: Sprite2D = $Top

# 门贴图统一来自 MC 原版材质：木门 / 铁门
const TEX_OAK_BOTTOM := "res://assets/textures/blocks/oak_door_bottom.png"
const TEX_OAK_TOP := "res://assets/textures/blocks/oak_door_top.png"
const TEX_IRON_BOTTOM := "res://assets/textures/blocks/iron_door_bottom.png"
const TEX_IRON_TOP := "res://assets/textures/blocks/iron_door_top.png"


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true


func setup(def: Dictionary) -> void:
	level = str(def.get("level", ""))
	label = str(def.get("label", "舱门"))
	to_region = str(def.get("to_region", ""))
	_apply_textures()


func _apply_textures() -> void:
	var iron := level == "mtf" or level == "o5"
	var bottom := TEX_IRON_BOTTOM if iron else TEX_OAK_BOTTOM
	var top := TEX_IRON_TOP if iron else TEX_OAK_TOP
	if ResourceLoader.exists(bottom):
		_visual.texture = load(bottom) as Texture2D
	if ResourceLoader.exists(top):
		_top.texture = load(top) as Texture2D


func interact_prompt(_player: Node) -> String:
	if open:
		return ""
	if level != "" and not GameState.has_card(level):
		return "开启 %s（需要 %s）" % [label, LEVEL_NAMES.get(level, level)]
	return "开启 " + label


func interact(_player: Node) -> void:
	if open:
		return
	if level != "" and not GameState.has_card(level):
		AudioManager.play("click", -10)
		EventBus.emit_toast("权限不足：" + str(LEVEL_NAMES.get(level, level)))
		return
	if to_region == "o5" and not bool(GameState.flags.get("power_on", false)):
		AudioManager.play("click", -10)
		EventBus.emit_toast("O5 电梯未供能，先修复地下发电机")
		return
	if to_region != "" and bool(GameState.flags.get("breach_active", false)):
		AudioManager.play("click", -10)
		EventBus.emit_toast("收容失效尚未解决：走廊封锁闸门已落下")
		return
	# 红警报时研究员级门自动锁死
	if level == "researcher" and int(GameState.region_state(region_id).get("alarm", 0)) == 2:
		AudioManager.play("click", -10)
		EventBus.emit_toast("红色警报：该门已自动锁死")
		return
	_open()


func force_open() -> void:
	## 收容失效：门禁被强制解除，门直接打开（不受权限与警报限制）
	if open:
		return
	level = ""
	_open()


func _open() -> void:
	open = true
	_blocker.set_deferred("collision_layer", 0)
	AudioManager.play("click", -4)
	# 门板像滑门一样向上收起并淡出
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_visual, "modulate:a", 0.15, 0.2)
	tween.tween_property(_top, "modulate:a", 0.15, 0.2)
	tween.tween_property(_visual, "position:y", 8.0, 0.2)
	tween.tween_property(_top, "position:y", -8.0, 0.2)
	if to_region != "":
		await get_tree().create_timer(0.22).timeout
		entered.emit(to_region)
