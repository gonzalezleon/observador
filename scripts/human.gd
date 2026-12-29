extends Node3D
# Elige la animación según si el personaje está quieto, camina, corre, salta o duerme.

# Personaje al que pertenece este modelo (se asigna en el Inspector)
@export var body: CharacterBody3D
# Nombres tal cual aparecen en el panel Animación
@export var idle_animation: String = "UAL1_Standard/Idle"
@export var walk_animation: String = "UAL1_Standard/Walk"
@export var run_animation: String = "UAL1_Standard/Jog_Fwd"
@export var jump_animation: String = "UAL1_Standard/Jump"
@export var sleep_animation: String = "sleep/mixamo_com"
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
# Cómo estaba el modelo antes de acostarse, para volver igual
var standing_transform: Transform3D

@onready var animation_player: AnimationPlayer = $Superhero_Male_FullBody/AnimationPlayer

# Acuesta el modelo. El cuerpo que choca y camina no se mueve
func lie_down(point: Node3D) -> void:
	if not is_lying:
		standing_transform = transform
		is_lying = true
	lie_point = point

# Devuelve el modelo a como estaba
func stand_up() -> void:
	if is_lying:
		is_lying = false
		transform = standing_transform

func _process(_delta: float) -> void:
	if body == null:
		return

	# Velocidad sobre el piso, sin contar saltos ni caídas
	var floor_speed := Vector2(body.velocity.x, body.velocity.z).length()

	# Se revisa en orden: primero si duerme o está en el aire, después qué tan rápido va
	var animation := idle_animation
	if is_lying:
		animation = sleep_animation
		update_lying_position()
	elif not body.is_on_floor():
		animation = jump_animation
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
		# La altura original compensa a los personajes más altos o más bajos
		global_position = lie_point.global_position + Vector3.UP * standing_transform.origin.y
		global_rotation.y = lie_point.global_rotation.y
	else:
		position.y = standing_transform.origin.y + floor_lie_height
