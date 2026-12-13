extends Area2D
## 骷髅射手发射的敌方骨箭：命中玩家造成伤害，撞墙销毁

var direction: Vector2 = Vector2.RIGHT
var speed: float = 135.0
var damage: int = 2
var _life: float = 2.5


func setup(dir: Vector2, dmg: int) -> void:
	direction = dir.normalized()
	damage = dmg
	rotation = direction.angle() + PI * 0.25


func _ready() -> void:
	add_to_group("enemy_attack")
	body_entered.connect(_on_body_entered)
	modulate = Color(1.0, 0.65, 0.65, 1.0)  # 微红标识敌方箭矢，便于玩家走位躲避


func _physics_process(delta: float) -> void:
	if RogueState.is_game_over:
		queue_free()
		return
	if RogueState.enemy_freeze_timer > 0.0:
		return
	position += direction * speed * delta
	_life -= delta
	if _life <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is TileMapLayer:
		queue_free()


func on_hit_player() -> void:
	set_deferred("monitoring", false)
	queue_free()
