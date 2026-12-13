extends Area2D
## 玩家发射的远程弹幕（支持猎手弓羽箭、1~4 级高穿透弩箭与 5 级爆炸烟花箭；爆炸仅触发一次）

const EXPLOSION_WAVE_SCRIPT: Script = preload("res://rogue/scripts/effects/explosion_wave.gd")
const ARROW_TEX: Texture2D = preload("res://assets/textures/items/arrow.png")
const FIREWORK_TEX: Texture2D = preload("res://assets/textures/items/firework_rocket.png")

var direction: Vector2 = Vector2.RIGHT
var speed: float = 230.0
var damage: int = 8
var pierce_left: int = 1
var knockback_force: float = 55.0
var is_crossbow_bolt: bool = false
var explode_damage: int = 0
var explode_radius: float = 0.0
var burn_duration: float = 0.0
var burn_dps: int = 4

var _has_exploded: bool = false
var _hit_ids: Dictionary = {}
var _lifetime: float = 1.6

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_apply_visual()


func setup(
	dir: Vector2,
	dmg: int,
	pierce: int,
	bolt_mode: bool = false,
	exp_dmg: int = 0,
	exp_rad: float = 0.0,
	b_dur: float = 0.0,
	b_dmg: int = 4
) -> void:
	direction = dir.normalized()
	damage = dmg
	pierce_left = pierce
	is_crossbow_bolt = bolt_mode
	explode_damage = exp_dmg
	explode_radius = exp_rad
	burn_duration = b_dur
	burn_dps = b_dmg
	if is_crossbow_bolt:
		speed = 285.0
		knockback_force = 75.0
	if is_inside_tree():
		_apply_visual()


func _apply_visual() -> void:
	var is_firework: bool = is_crossbow_bolt and explode_damage > 0 and explode_radius > 0.0
	if is_firework:
		# firework_rocket.png 原图尖端朝正上方（-PI/2），因此加 PI/2 严格对准射击方向
		rotation = direction.angle() + PI * 0.5
		if sprite != null:
			sprite.texture = FIREWORK_TEX
			sprite.scale = Vector2(0.85, 0.85)
			sprite.modulate = Color(1.15, 0.92, 0.82, 1.0)
	else:
		# arrow.png 原图朝向右上 45°（-PI/4），因此加 PI/4 对齐移动方向
		rotation = direction.angle() + PI * 0.25
		if sprite != null:
			sprite.texture = ARROW_TEX
			sprite.scale = Vector2(0.75, 0.75)
			sprite.modulate = Color(1.38, 0.62, 0.25, 1.0) if burn_duration > 0.0 else Color.WHITE


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is TileMapLayer:
		if is_crossbow_bolt and not _has_exploded and explode_damage > 0 and explode_radius > 0.0:
			_trigger_single_explosion()
		queue_free()
		return
	if (not body.is_in_group("enemy") and not body.is_in_group("destructible")) or body.get("is_dead") == true:
		return
	var id: int = body.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids[id] = true

	var hit_applied: bool = false
	if body.has_method("take_damage"):
		var has_boom: bool = is_crossbow_bolt and explode_damage > 0 and explode_radius > 0.0
		var text_col := Color(1.0, 0.78, 0.35) if has_boom else (Color(1.0, 0.55, 0.22) if burn_duration > 0.0 else (Color(0.82, 0.94, 1.0) if is_crossbow_bolt else Color.WHITE))
		hit_applied = bool(body.take_damage(damage, direction * knockback_force, text_col, "projectile"))
	if hit_applied and burn_duration > 0.0 and body.has_method("apply_burn"):
		body.apply_burn(burn_duration, burn_dps)
	if hit_applied:
		RogueAudio.play("hit", -11.0, 1.15, 0.12)

	# 重弩箭命中首目标时触发唯一一次瞬时范围爆炸（非持续 DOT）
	if is_crossbow_bolt and not _has_exploded and explode_damage > 0 and explode_radius > 0.0:
		_trigger_single_explosion()

	pierce_left -= 1
	if pierce_left <= 0:
		set_deferred("monitoring", false)
		queue_free()


func _trigger_single_explosion() -> void:
	_has_exploded = true
	RogueAudio.play("explode", -9.0, 1.25, 0.08)

	var effects := get_tree().get_first_node_in_group("effects_container")
	if effects == null:
		effects = get_tree().current_scene
	if effects != null:
		var wave := Node2D.new()
		wave.set_script(EXPLOSION_WAVE_SCRIPT)
		wave.global_position = global_position
		wave.z_index = 22
		effects.add_child(wave)
		wave.setup(explode_radius, Color(1.0, 0.52, 0.25), Color(1.0, 0.85, 0.35))

	var r2: float = explode_radius * explode_radius
	for group_name: String in ["enemy", "destructible"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(node) or node.get("is_dead") == true:
				continue
			var n2d := node as Node2D
			if n2d.global_position.distance_squared_to(global_position) <= r2:
				if n2d.has_method("take_damage"):
					var push_dir: Vector2 = (n2d.global_position - global_position).normalized()
					n2d.take_damage(explode_damage, push_dir * 85.0, Color(1.0, 0.55, 0.2), "projectile")
