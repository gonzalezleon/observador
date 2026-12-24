extends Node

# Cuánta hambre se suma por segundo (se edita en el Inspector)
@export var hunger_per_second: float = 2.0
# Cuánta hambre se quita por segundo mientras come
@export var eating_per_second: float = 20.0

# 0 = lleno, 100 = muerto de hambre
var hunger: float = 0.0

# El ".." significa "subir al nodo padre" y buscar ahí la etiqueta
@onready var hunger_label: Label3D = $"../HungerLabel"

func _process(delta: float) -> void:
	# Sube el hambre sin pasar de 100
	hunger = min(hunger + hunger_per_second * delta, 100.0)
	# Muestra el número sin decimales
	hunger_label.text = "Hambre: %d" % hunger

func eat(delta: float) -> void:
	# Baja el hambre sin pasar de 0
	hunger = max(hunger - eating_per_second * delta, 0.0)
