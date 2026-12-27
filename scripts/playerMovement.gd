extends CharacterBody3D
# Mueve al jugador y le permite satisfacer sus necesidades con la tecla E.

@export var speed: float = 5.0
@export var sprint_speed: float = 9.0
@export var jump_velocity: float = 8.0
@export var gravity: float = 20.0
@export var rotation_speed: float = 12.0
# A qué distancia (en metros) se puede usar un objeto
@export var interaction_distance: float = 2.0

# Necesidad que está satisfaciendo (null = ninguna)
var current_need: Need = null

@onready var camera_pivot: Node3D = $"../CameraPivot"
@onready var model: Node3D = $Human
@onready var needs: Node = $Needs
# Avisa a los NPCs dónde está el jugador para que lo esquiven
@onready var navigation_obstacle: NavigationObstacle3D = $NavigationObstacle3D

func _unhandled_input(event: InputEvent) -> void:
	# Al apretar E (una vez), intenta usar el objeto que esté cerca.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if is_on_floor():
			current_need = find_usable_need()

# Devuelve la necesidad del objeto más cercano, o null si no hay ninguno al alcance
func find_usable_need() -> Need:
	var closest_need: Need = null
	var closest_distance := interaction_distance

	# Por cada necesidad, revisa los objetos que la satisfacen.
	for need: Need in needs.get_children():
		for point: Node3D in get_tree().get_nodes_in_group(need.target_group):
			# Distancia sobre el piso, ignorando la altura.
			var offset := point.global_position - global_position
			offset.y = 0.0
			if offset.length() <= closest_distance:
				closest_need = need
				closest_distance = offset.length()

	return closest_need

func _physics_process(delta: float) -> void:
	# Aplicar gravedad cuando el personaje está en el aire.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Saltar con barra espaciadora ("ui_accept") solo si está en el suelo.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = jump_velocity
		current_need = null

	# Elegir velocidad base o sprint manteniendo Shift.
	var current_speed := sprint_speed if Input.is_key_pressed(KEY_SHIFT) else speed

	# Obtener la dirección de movimiento según los controles.
	var input_direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var camera_basis := Basis(Vector3.UP, camera_pivot.global_rotation.y)
	var direction := camera_basis * Vector3(input_direction.x, 0.0, input_direction.y)

	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed

	# Girar el modelo hacia la dirección de movimiento.
	if direction.length() > 0.01:
		var target_angle := atan2(-direction.x, -direction.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_angle, rotation_speed * delta)
		# Si se mueve, deja de comer o dormir.
		current_need = null

	# Mientras usa un objeto, la necesidad baja hasta llegar a cero.
	if current_need != null:
		current_need.recover(delta)
		if current_need.value <= 0.0:
			current_need = null

	move_and_slide()

	# Informa la velocidad para que los NPCs anticipen hacia dónde va el jugador.
	navigation_obstacle.velocity = velocity