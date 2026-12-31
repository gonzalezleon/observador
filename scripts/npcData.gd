class_name NpcData
extends Resource
# Ficha de un personaje: solo datos, se edita desde el Inspector.

@export var display_name: String = "NPC"
# Metros por segundo
@export var movement_speed: float = 3.0
# Escala del modelo (1 = tamaño normal)
@export var height_scale: float = 1.0
# Color que tiñe al modelo (blanco = sin cambios)
@export var color: Color = Color.WHITE
# Cada cuántos minutos le da hambre y sueño
@export var hunger_minutes: float = 4.0
@export var sleep_minutes: float = 7.0
# Preferencias en el tiempo libre: más alto = lo elige más seguido
@export var walk_weight: float = 1.0
@export var rest_weight: float = 1.0
@export var look_weight: float = 1.0
@export var sit_weight: float = 1.0
@export var talk_weight: float = 1.0
# Probabilidad de aceptar una charla (0 = nunca, 1 = siempre)
@export_range(0.0, 1.0) var accept_chance: float = 0.7
# Segundos que aguanta charlando
@export var talk_time: float = 8.0