extends Area2D
## 凋灵魔王发射的黑骷髅头：飞行至边界或命中玩家时引发范围紫色凋灵爆炸

const EXPLOSION_WAVE_SCRIPT: Script = preload("res://rogue/scripts/effects/explosion_wave.gd")
const BLAST_RADIUS: float = 34.0

var direction: Vector2 = Vector2.RIGHT
var speed: float = 115.0
var damage: int = 3
var life_time: float = 4.2
var _pulse_time: float = 0.0
var _exploded: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("enemy_attack")
	body_entered.connect(_on_body_entered)


func setup(dir: Vector2, dmg: int = 3, spd: float = 115.0) -> void:
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	damage = dmg
	speed = spd
	if is_inside_tree() and sprite != null:
		sprite.flip_h = direction.x < 0.0


func _physics_process(delta: float) -> void:
	if RogueState.is_game_over:
		queue_free()
		return
	if RogueState.enemy_freeze_timer > 0.0:
		sprite.modulate = Color(0.55, 0.92, 1.45, 1.0)
		return

	_pulse_time += delta
	var glow: float = 0.88 + 0.24 * sin(_pulse_time * 12.0)
	sprite.modulate = Color(glow, 0.72 * glow, 1.15 * glow, 1.0)
	sprite.flip_h = direction.x < 0.0

	global_position += direction * speed * delta
	life_time -= delta
	var limit: float = RogueState.MAP_HALF_PX
	if life_time <= 0.0 or absf(global_position.x) > limit or absf(global_position.y) > limit:
		_explode_and_free(false)


func _on_body_entered(body: Node2D) -> void:
	if body is TileMapLayer:
		_explode_and_free(false)


func on_hit_player() -> void:
	_explode_and_free(true)


func _explode_and_free(already_hit_player: bool) -> void:
	if _exploded:
		return
	_exploded = true
	var effects := get_tree().get_first_node_in_group("effects_container")
	if effects == null:
		effects = get_tree().current_scene
	if effects != null:
		var wave := Node2D.new()
		wave.set_script(EXPLOSION_WAVE_SCRIPT)
		wave.global_position = global_position
		wave.z_index = 24
		effects.add_child(wave)
		wave.setup(BLAST_RADIUS, Color(0.68, 0.25, 0.95), Color(0.95, 0.45, 1.0))

	if not already_hit_player:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null and is_instance_valid(player):
			if global_position.distance_squared_to(player.global_position) <= BLAST_RADIUS * BLAST_RADIUS:
				if player.has_method("apply_explosion_damage"):
					player.apply_explosion_damage(damage, global_position)
	queue_free()
