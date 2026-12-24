extends Node
# Administra las necesidades del NPC (sus nodos hijos).

@onready var needs_label: Label3D = $"../NeedsLabel"

func _process(_delta: float) -> void:
	# Arma un renglón por cada necesidad
	var text := ""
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
