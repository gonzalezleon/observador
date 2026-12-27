extends Node3D
# Elige la animación según si el personaje está quieto, camina, corre o está en el aire.

# Personaje al que pertenece este modelo (se asigna en el Inspector)
@export var body: CharacterBody3D
# Nombres tal cual aparecen en el panel Animación
@export var idle_animation: String = "UAL1_Standard/Idle"
@export var walk_animation: String = "UAL1_Standard/Walk"
@export var run_animation: String = "UAL1_Standard/Jog_Fwd"
@export var jump_animation: String = "UAL1_Standard/Jump"
# A partir de esta velocidad (metros por segundo) se ve corriendo
@export var run_threshold: float = 6.0
# Segundos que tarda en mezclar una animación con la otra
@export var blend_time: float = 0.2

@onready var animation_player: AnimationPlayer = $Superhero_Male_FullBody/AnimationPlayer

func _process(_delta: float) -> void:
	if body == null:
		return

	# Velocidad sobre el piso, sin contar saltos ni caídas
	var floor_speed := Vector2(body.velocity.x, body.velocity.z).length()

	# Se revisa en orden: primero si está en el aire, después qué tan rápido va
	var animation := idle_animation
	if not body.is_on_floor():
		animation = jump_animation
	elif floor_speed > run_threshold:
		animation = run_animation
	elif floor_speed > 0.1:
		animation = walk_animation

	# Solo cambia cuando hace falta, para no reiniciar la animación
	if animation_player.current_animation != animation:
		animation_player.play(animation, blend_time)