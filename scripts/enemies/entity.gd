extends CharacterBody2D
class_name Entity
## 实体基类：生命、受击反馈、击退、眩晕/束缚、默认追击与接触伤害

const DAMAGE_NUMBER_SCENE := preload("res://scenes/effects/damage_number.tscn")

# 用现有方块小人素材拼出 SCP 实体外观（后续可替换为专属像素图）
const VISUALS := {
	"scp_173": {"sheet": "res://assets/textures/entities/zombie_sheet.png", "tint": "#C8C8C8", "scale": 1.15},
	"scp_096": {"sheet": "res://assets/textures/entities/skeleton_sheet.png", "tint": "#F2F0E8", "scale": 1.3},
	"scp_106": {"sheet": "res://assets/textures/entities/enderman_sheet.png", "tint": "#4A3050", "scale": 1.2},
	"scp_049": {"sheet": "res://assets/textures/entities/witch_sheet.png", "tint": "#1E1E24", "scale": 1.2},
	"scp_939": {"sheet": "res://assets/textures/entities/cave_spider_sheet.png", "tint": "#C04040", "scale": 1.3},
	"mtf": {"sheet": "res://assets/textures/entities/skeleton_iron_sheet.png", "tint": "#3A3A46", "scale": 1.2},
	"scp_131": {"sheet": "res://assets/textures/entities/scp131_sheet.png", "tint": "#F0FFFF", "scale": 1.15},
	"scp_049_2": {"sheet": "res://assets/textures/entities/zombie_sheet.png", "tint": "#80C080", "scale": 1.1},
	"flesh_beast": {"sheet": "res://assets/textures/entities/zombie_sheet.png", "tint": "#C03030", "scale": 1.3},
}

var entity_id := ""
var display_name := ""
var grade := "C"
var threat := ""
var max_hp := 10.0
var hp := 10.0
var unkillable := false
var base_speed := 40.0
var melee_damage := 10.0
var containment_kill := 5.0
var rare_drop := ""

var stunned := 0.0
var bound := 0.0
var _knockback := Vector2.ZERO
var _anim_time := 0.0
var _facing := 1
var _touch_cd := 0.0
var _base_scale := Vector2.ONE

@onready var sprite: Sprite2D = $Sprite2D
@onready var shadow: Sprite2D = $Shadow


func setup(id: String, def: Dictionary) -> void:
	entity_id = id
	display_name = str(def.get("name", id))
	grade = str(def.get("grade", "C"))
	threat = str(def.get("threat", "C"))
	max_hp = float(def.get("hp", 10))
	hp = max_hp
	unkillable = bool(def.get("unkillable", false))
	base_speed = float(def.get("speed", 40.0))
	melee_damage = float(def.get("melee", 10.0))
	containment_kill = float(def.get("containment_kill", 5.0))
	rare_drop = str(def.get("rare_drop", ""))
	_apply_visual()


func _ready() -> void:
	add_to_group("entity")
	shadow.texture = ShadowHelper.ellipse(30, 14, 0.38)


func _apply_visual() -> void:
	var visual: Dictionary = VISUALS.get(entity_id, {})
	if visual.is_empty():
		return
	var sheet := str(visual.get("sheet", ""))
	if sheet != "" and ResourceLoader.exists(sheet):
		sprite.texture = load(sheet) as Texture2D
	sprite.modulate = Color(str(visual.get("tint", "#ffffff")))
	var s := float(visual.get("scale", 1.0))
	sprite.scale = Vector2(s, s)
	_base_scale = sprite.scale


func _physics_process(delta: float) -> void:
	_anim_time += delta
	_touch_cd = maxf(_touch_cd - delta, 0.0)

	if bound > 0.0:
		bound = maxf(bound - delta, 0.0)
		velocity = Vector2.ZERO
		move_and_slide()
		sprite.modulate.a = 0.55
		return
	sprite.modulate.a = 1.0

	if stunned > 0.0:
		stunned = maxf(stunned - delta, 0.0)
		_apply_knockback(delta)
		return

	_behavior(delta)
	_animate()


func _behavior(delta: float) -> void:
	var target := _get_player()
	if target == null:
		_apply_knockback(delta)
		return
	var dir := (target.global_position - global_position).normalized()
	velocity = dir * base_speed + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 480.0 * delta)
	move_and_slide()
	_try_contact_damage(target)


func _apply_knockback(delta: float) -> void:
	velocity = _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 480.0 * delta)
	move_and_slide()


func _draw() -> void:
	# 头顶血条：受伤后才显示，让玩家打怪时能直接看到掉血
	if max_hp <= 0.0 or hp >= max_hp or hp <= 0.0:
		return
	var width := 30.0
	var height := 4.0
	var top := -24.0
	draw_rect(Rect2(-width * 0.5, top, width, height), Color(0.05, 0.05, 0.07, 0.85))
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	var fill := Color("#F2545B") if ratio < 0.35 else Color("#F2C14E") if ratio < 0.7 else Color("#5BD463")
	draw_rect(Rect2(-width * 0.5 + 1.0, top + 1.0, (width - 2.0) * ratio, height - 2.0), fill)


func _attack_feedback() -> void:
	# 攻击玩家时弹一下，给出明确的攻击动作反馈
	if sprite == null:
		return
	var tween := create_tween()
	tween.tween_property(sprite, "scale", _base_scale * 1.25, 0.06)
	tween.tween_property(sprite, "scale", _base_scale, 0.14)


func _try_contact_damage(target: Node2D) -> void:
	if _touch_cd > 0.0 or melee_damage <= 0.0:
		return
	if global_position.distance_to(target.global_position) > 22.0:
		return
	_touch_cd = 1.0
	_attack_feedback()
	GameState.damage(melee_damage, display_name)
	AudioManager.play("hurt", -8)


func _get_player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _animate() -> void:
	if not is_zero_approx(velocity.x):
		_facing = 1 if velocity.x > 0.0 else -1
	sprite.flip_h = _facing < 0
	if sprite.hframes > 1:
		sprite.frame = int(_anim_time / 0.16) % sprite.hframes


func take_damage(amount: float, kind := "melee", dir := Vector2.ZERO) -> void:
	if unkillable:
		_flash()
		AudioManager.play("hit", -12)
		return
	hp -= amount
	_flash()
	_spawn_number(amount)
	AudioManager.play("hit", -8)
	queue_redraw()
	if dir != Vector2.ZERO:
		_knockback = dir.normalized() * 120.0
	if kind == "taser":
		stunned = 2.0
	if hp <= 0.0:
		_die()


func _flash() -> void:
	sprite.modulate = Color(3, 3, 3, 1)
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.18)
	# 闪白结束后恢复实体本色
	tween.tween_callback(_restore_tint)


func _restore_tint() -> void:
	var visual: Dictionary = VISUALS.get(entity_id, {})
	if not visual.is_empty():
		sprite.modulate = Color(str(visual.get("tint", "#ffffff")))


func _spawn_number(amount: float) -> void:
	var number := DAMAGE_NUMBER_SCENE.instantiate()
	number.amount = int(amount)
	number.start_pos = global_position + Vector2(0, -14)
	get_parent().add_child.call_deferred(number)


func _die() -> void:
	GameState.modify_containment(GameState.current_region, -containment_kill)
	EventBus.entity_killed.emit(entity_id, GameState.current_region, grade)
	if rare_drop != "":
		GameState.add_item(rare_drop)
	EventBus.emit_toast("%s 已被收容" % display_name)
	AudioManager.play("zombie_death", -6)
	queue_free()


func bind_entity(seconds: float) -> void:
	bound = maxf(bound, seconds)


func stun_entity(seconds: float) -> void:
	stunned = maxf(stunned, seconds)


func is_small() -> bool:
	return grade != "S" and threat != "S"


func blocks_taser() -> bool:
	return entity_id == "scp_173"
