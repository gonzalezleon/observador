class_name UsableObject
extends Marker3D
# Punto de uso de un objeto (cama, heladera, silla). Lo usa uno solo a la vez.

# Cuánto baja la necesidad por segundo al usar este objeto
@export var recovery_per_second: float = 20.0
# Dónde se acuesta quien lo usa (vacío = no se acuesta)
@export var lie_point: Marker3D
# Dónde se sienta quien lo usa (vacío = no se sienta)
@export var sit_point: Marker3D

# Quién lo está usando (null = libre)
var user: Node3D = null

# Verdadero si está libre o si ya lo está usando quien pregunta
func is_free_for(who: Node3D) -> bool:
	return user == null or user == who

# Intenta ocuparlo. Devuelve falso si lo tiene otro
func occupy(who: Node3D) -> bool:
	if not is_free_for(who):
		return false
	user = who
	return true

# Solo lo libera quien lo está usando
func release(who: Node3D) -> void:
	if user == who:
		user = null

# Dirección que va desde el objeto hacia afuera, sin contar la altura
func get_exit_direction() -> Vector3:
	var direction := global_position - get_parent_node_3d().global_position
	direction.y = 0.0
	return direction.normalized()
