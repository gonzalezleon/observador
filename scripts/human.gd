extends Node3D
# Elige la animación según si el personaje está quieto, camina, corre, salta, se sienta o duerme.

# Personaje al que pertenece este modelo (se asigna en el Inspector)
@export var body: CharacterBody3D
# Nombres tal cual aparecen en el panel Animación
@export var idle_animation: String = "UAL1_Standard/Idle"
@export var walk_animation: String = "UAL1_Standard/Walk"
@export var run_animation: String = "UAL1_Standard/Jog_Fwd"
@export var jump_animation: String = "UAL1_Standard/Jump"
@export var sleep_animation: String = "sleep/mixamo_com"
@export var sit_animation: String = "UAL1_Standard/Sitting_Idle"
@export var talk_animation: String = "UAL1_Standard/Idle_Talking"
# Verdadero mientras charla
var is_talking: bool = false
# A partir de esta velocidad (metros por segundo) se ve corriendo
@export var run_threshold: float = 6.0
# Segundos que tarda en mezclar una animación con la otra
@export var blend_time: float = 0.2
# Corrige la altura al dormir en el piso (negativo = más abajo)
@export var floor_lie_height: float = -1.0

# Verdadero mientras está acostado
var is_lying: bool = false
# Dónde se acuesta (null = en el piso, donde está)
var lie_point: Node3D = null
# Verdadero mientras está sentado
var is_sitting: bool = false
# Dónde se sienta
var sit_point: Node3D = null
# Cómo estaba el modelo antes de acostarse o sentarse, para volver igual
var standing_transform: Transform3D

@onready var animation_player: AnimationPlayer = $Superhero_Male_FullBody/AnimationPlayer

# Acuesta el modelo. El cuerpo que choca y camina no se mueve
func lie_down(point: Node3D) -> void:
	save_standing_transform()
	is_lying = true
	lie_point = point

# Sienta el modelo. El cuerpo tampoco se mueve
func sit_down(point: Node3D) -> void:
	save_standing_transform()
	is_sitting = true
	sit_point = point

# Guarda la postura de pie, solo si todavía está de pie
func save_standing_transform() -> void:
	if not is_lying and not is_sitting:
		standing_transform = transform

# Devuelve el modelo a como estaba
func stand_up() -> void:
	if is_lying or is_sitting:
		is_lying = false
		is_sitting = false
		transform = standing_transform

func _process(_delta: float) -> void:
	if body == null:
		return

	# Velocidad sobre el piso, sin contar saltos ni caídas
	var floor_speed := Vector2(body.velocity.x, body.velocity.z).length()

	# Se revisa en orden: primero si duerme, está sentado o en el aire, después qué tan rápido va
	var animation := idle_animation
	if is_lying:
		animation = sleep_animation
		update_lying_position()
	elif is_sitting:
		animation = sit_animation
		move_to_point(sit_point)
	elif not body.is_on_floor():
		animation = jump_animation
	elif is_talking and animation_player.has_animation(talk_animation):
		animation = talk_animation
	elif floor_speed > run_threshold:
		animation = run_animation
	elif floor_speed > 0.1:
		animation = walk_animation

	# Solo cambia cuando hace falta, para no reiniciar la animación
	if animation_player.current_animation != animation:
		animation_player.play(animation, blend_time)

# Se actualiza en cada cuadro para poder ajustar los valores con el juego andando
func update_lying_position() -> void:
	if lie_point != null:
		move_to_point(lie_point)
	else:
		position.y = standing_transform.origin.y + floor_lie_height

# Lleva el modelo a un punto y lo orienta igual que ese punto
func move_to_point(point: Node3D) -> void:
	# La altura original compensa a los personajes más altos o más bajos
	global_position = point.global_position + Vector3.UP * standing_transform.origin.y
	global_rotation.y = point.global_rotation.y
