extends Entity
class_name Scp049
## SCP-049：瘟疫医生，接触后造成重伤，被击杀的玩家会转化为 049-2

func setup(id: String, def: Dictionary) -> void:
	super.setup(id, def)
	base_speed = 45.0
	melee_damage = 25.0
