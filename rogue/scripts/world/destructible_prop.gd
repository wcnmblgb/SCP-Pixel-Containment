extends StaticBody2D
## 地图可破坏补给物（木桶 / 火把）：可被玩家武器打碎，不卡住玩家移动也不算怪物击杀

const XP_ORB_SCENE: PackedScene = preload("res://rogue/scenes/pickups/xp_orb.tscn")
const HEAL_APPLE_SCENE: PackedScene = preload("res://rogue/scenes/pickups/heal_apple.tscn")
const MAGNET_EMERALD_SCENE: PackedScene = preload("res://rogue/scenes/pickups/magnet_emerald.tscn")
const FREEZE_CLOCK_SCENE: PackedScene = preload("res://rogue/scenes/pickups/freeze_clock.tscn")

const BARREL_TEX: Texture2D = preload("res://assets/textures/blocks/wooden_barrel.png")
const TORCH_TEX: Texture2D = preload("res://assets/textures/blocks/torch_on.png")

@export_enum("barrel", "torch") var prop_kind: String = "barrel"

var hp: int = 10
var is_dead: bool = false
var _flash_timer: float = 0.0
var _glow_phase: float = 0.0
var _torch_light: PointLight2D = null

@onready var sprite: Sprite2D = $Sprite2D


func setup(kind: String) -> void:
	prop_kind = kind
	if is_inside_tree():
		_apply_kind()


func _ready() -> void:
	add_to_group("destructible")
	_glow_phase = randf() * TAU
	_apply_kind()


func _apply_kind() -> void:
	if prop_kind == "torch":
		hp = 5
		sprite.texture = TORCH_TEX
		sprite.scale = Vector2(1.0, 1.0)
		if _torch_light == null:
			_torch_light = PointLight2D.new()
			_torch_light.texture = RogueState.get_soft_light_texture()
			_torch_light.texture_scale = 1.4
			_torch_light.color = Color(1.0, 0.76, 0.38)
			_torch_light.blend_mode = Light2D.BLEND_MODE_ADD
			_torch_light.position = Vector2(0.0, -3.0)
			add_child(_torch_light)
	else:
		hp = 10
		sprite.texture = BARREL_TEX
		sprite.scale = Vector2(0.92, 0.92)
		if _torch_light != null:
			_torch_light.queue_free()
			_torch_light = null


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			sprite.modulate = Color.WHITE
	if prop_kind == "torch":
		_glow_phase += delta * 5.0
		if _torch_light != null:
			_torch_light.energy = (0.45 + 0.08 * sin(_glow_phase)) * RogueState.get_night_intensity()
		queue_redraw()


func _draw() -> void:
	if prop_kind == "torch":
		var pulse: float = 0.82 + 0.18 * sin(_glow_phase)
		draw_circle(Vector2(0, -3), 11.0 * pulse, Color(1.0, 0.72, 0.25, 0.16))


func take_damage(amount: int, _knockback: Vector2 = Vector2.ZERO, _color: Color = Color.WHITE, _dmg_kind: String = "melee") -> bool:
	if is_dead:
		return false
	hp -= amount
	_flash_timer = 0.10
	sprite.modulate = Color(1.8, 1.5, 1.2, 1.0)
	RogueAudio.play("wood_break", -11.0, 1.1, 0.12)
	if hp <= 0:
		_break_open()
	return true


func _break_open() -> void:
	is_dead = true
	set_deferred("collision_layer", 0)
	RogueAudio.play("wood_break", -6.0, 0.9, 0.08)
	call_deferred("_drop_loot")
	queue_free()


func _drop_loot() -> void:
	if not is_inside_tree():
		return
	var pickups := get_tree().get_first_node_in_group("pickups_container")
	if pickups == null:
		pickups = get_tree().current_scene
	if pickups == null:
		return

	var orb_val: int = 5 if prop_kind == "barrel" else 3
	var orb: Area2D = XP_ORB_SCENE.instantiate()
	orb.global_position = global_position + Vector2(randf_range(-4, 4), randf_range(-4, 4))
	pickups.add_child(orb)
	orb.setup(orb_val)

	var r: float = randf()
	if prop_kind == "barrel":
		if r < 0.04:
			_spawn_item(FREEZE_CLOCK_SCENE, pickups)
		elif r < 0.16:
			_spawn_item(MAGNET_EMERALD_SCENE, pickups)
		elif r < 0.50:
			_spawn_item(HEAL_APPLE_SCENE, pickups)
	else:
		if r < 0.25:
			_spawn_item(HEAL_APPLE_SCENE, pickups)


func _spawn_item(scene: PackedScene, parent: Node) -> void:
	var item: Area2D = scene.instantiate()
	item.global_position = global_position + Vector2(randf_range(-6, 6), randf_range(-6, 6))
	parent.add_child(item)
