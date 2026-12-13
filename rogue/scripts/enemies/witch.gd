extends EnemyBase
## 女巫精英：10 分钟正午降临，投掷范围爆裂飞溅药水并留下短暂毒区；半血会喝药回血

const WITCH_POTION_SCENE: PackedScene = preload("res://rogue/scenes/projectiles/witch_potion.tscn")

@export var preferred_range: float = 135.0
@export var retreat_range: float = 75.0
@export var throw_interval: float = 2.1

var _throw_timer: float = 1.4
var _drank_heal_potion: bool = false

@onready var hp_fill: ColorRect = $EliteHpBar/Fill


func _ready() -> void:
	is_elite = true
	elite_kind = "witch"
	super._ready()
	_refresh_hp_bar()


func apply_wave_scaling(hp_mult: float) -> void:
	super.apply_wave_scaling(hp_mult)
	if is_inside_tree():
		_refresh_hp_bar()


func _compute_move_velocity(to_player: Vector2, dist: float, delta: float) -> Vector2:
	var dir: Vector2 = to_player.normalized()
	_throw_timer -= delta
	if _throw_timer <= 0.0 and dist <= preferred_range + 75.0:
		_throw_timer = 1.65 if _drank_heal_potion else throw_interval
		_throw_potions(dir)

	if dist < retreat_range:
		return -dir * (move_speed * 0.85)
	elif dist <= preferred_range:
		return dir.rotated(PI * 0.5 * signf(_wander_bias if _wander_bias != 0.0 else 1.0)) * (move_speed * 0.45)
	return dir * move_speed


func _throw_potions(_dir: Vector2) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var container := get_tree().get_first_node_in_group("projectiles_container")
	if container == null:
		container = get_tree().current_scene
	if container == null:
		return

	RogueAudio.play("throw", -6.0, 0.95, 0.08)
	var count: int = 2 if _drank_heal_potion else 1
	for i in range(count):
		var pot := WITCH_POTION_SCENE.instantiate()
		var scatter := Vector2.ZERO if i == 0 else Vector2(randf_range(-28.0, 28.0), randf_range(-28.0, 28.0))
		container.add_child(pot)
		pot.setup(global_position + Vector2(0, -4), _player.global_position + scatter, 7, 38.0, 3.2)


func _on_damaged_hook() -> void:
	if not _drank_heal_potion and hp > 0 and hp <= max_hp / 2:
		_drank_heal_potion = true
		var heal_amt: int = mini(650, max_hp - hp)
		hp += heal_amt
		RogueAudio.play("witch_drink", -5.0, 1.0, 0.05)
		RogueState.spawn_floating_notice.emit(global_position + Vector2(0, -24), "女巫饮用治疗药水 +%d" % heal_amt, Color(0.95, 0.45, 0.85), "res://assets/textures/items/splash_potion_poison.png")
	_refresh_hp_bar()


func _refresh_hp_bar() -> void:
	var ratio: float = clampf(float(hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)
	hp_fill.size.x = 22.0 * ratio
