class_name Need
extends Node
# Una necesidad (hambre, sueño, etc.). Cada nodo con este script es una.

# Nombre que se muestra sobre la cabeza
@export var display_name: String = "Hambre"
# Cuánto sube por segundo
@export var increase_per_second: float = 2.0
# A partir de qué valor el NPC va a satisfacerla
@export var threshold: float = 60.0
# Grupo del objeto que la satisface
@export var target_group: String = "food"
# Textos que se muestran mientras va y mientras la satisface
@export var going_text: String = "Yendo a comer"
@export var using_text: String = "Comiendo"

# 0 = satisfecho, 100 = máximo
var value: float = 0.0

func _process(delta: float) -> void:
	value = min(value + increase_per_second * delta, 100.0)

# La velocidad de recuperación la decide el objeto que se usa
func recover(delta: float, amount_per_second: float) -> void:
	value = max(value - amount_per_second * delta, 0.0)
