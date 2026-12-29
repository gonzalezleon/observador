extends Node
# Administra las necesidades del NPC (sus nodos hijos).

@onready var needs_label: Label3D = $"../NeedsLabel"

# Nombre del personaje (vacío en el jugador)
var character_name: String = ""
# Lo que está haciendo (vacío en el jugador)
var action: String = ""

func _process(_delta: float) -> void:
	# Nombre, acción y después un renglón por cada necesidad
	var text := ""
	if not character_name.is_empty():
		text += character_name + "\n"
	if not action.is_empty():
		text += action + "\n"
	for need: Need in get_children():
		text += "%s: %d\n" % [need.display_name, need.value]
	needs_label.text = text

# Devuelve las necesidades que superaron su umbral, de la más alta a la más baja
func get_urgent_needs() -> Array[Need]:
	var urgent: Array[Need] = []
	for need: Need in get_children():
		if need.value >= need.threshold:
			urgent.append(need)
	urgent.sort_custom(func(a: Need, b: Need) -> bool: return a.value > b.value)
	return urgent
