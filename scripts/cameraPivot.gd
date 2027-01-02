extends Node3D

@export var sensitivity: float = 0.003
@export var target: Node3D
@export var offset: Vector3 = Vector3(0.0, 0.5, 0.0) # Altura base en el cuerpo
@export var shoulder_offset: Vector3 = Vector3(0.7, 0.2, 0.0) # Hombro derecho
@export var distance: float = 2 # Distancia de la cámara
@export var first_person_offset: Vector3 = Vector3(0.0, 0.6, 0) # Altura de los ojos
# Sentado o acostado: cuánto más arriba del hueso de la cabeza están los ojos
@export var head_offset: Vector3 = Vector3(0.0, 0.1, 0.0)
@export var min_pitch_deg: float = -60.0
@export var max_pitch_deg: float = 30.0

@onready var spring_arm: SpringArm3D = $SpringArm3D
# Modelo del jugador, para ocultarlo en primera persona
@onready var player_model: Node3D = $"../Body/Human"

var is_first_person: bool = false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	top_level = true
	_apply_camera_mode()

func _process(_delta: float) -> void:
	if target:
		var active_offset := first_person_offset if is_first_person else offset
		global_position = target.global_position + active_offset
		# En primera persona, sentado o acostado, sigue a la cabeza
		if is_first_person and player_model.is_posed():
			global_position = player_model.get_head_position() + head_offset

	if not is_first_person and spring_arm:
		spring_arm.position = shoulder_offset
		spring_arm.spring_length = distance

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * sensitivity
		rotation.x -= event.relative.y * sensitivity
		rotation.x = clamp(rotation.x, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		is_first_person = not is_first_person
		_apply_camera_mode()

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _apply_camera_mode() -> void:
	if not spring_arm:
		return

	# En primera persona no se dibuja el modelo propio
	player_model.visible = not is_first_person

	if is_first_person:
		spring_arm.position = Vector3.ZERO
		spring_arm.spring_length = 0.0
	else:
		spring_arm.position = shoulder_offset
		spring_arm.spring_length = distance