extends CharacterBody3D

@export var speed: float = 5.0
@export var sprint_speed: float = 9.0
@export var jump_velocity: float = 8.0
@export var gravity: float = 20.0
@export var rotation_speed: float = 12.0

@onready var camera_pivot: Node3D = $"../CameraPivot"
@onready var model: Node3D = $Modelo

func _physics_process(delta: float) -> void:
	# Aplicar gravedad cuando el personaje está en el aire.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Saltar con barra espaciadora ("ui_accept") solo si está en el suelo.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = jump_velocity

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

		move_and_slide()
