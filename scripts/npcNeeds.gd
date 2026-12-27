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

# Devuelve la necesidad más alta que superó su umbral, o null si no hay ninguna
func get_most_urgent() -> Need:
	var most_urgent: Need = null
	for need: Need in get_children():
		if need.value >= need.threshold:
			if most_urgent == null or need.value > most_urgent.value:
				most_urgent = need
	return most_urgent
