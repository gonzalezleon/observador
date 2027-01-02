extends CharacterBody3D
# Mueve al jugador y le permite usar objetos (comer, dormir, sentarse) con la tecla E.

@export var speed: float = 5.0
@export var sprint_speed: float = 9.0
@export var jump_velocity: float = 8.0
@export var gravity: float = 20.0
@export var rotation_speed: float = 12.0
# A qué distancia (en metros) se puede usar un objeto
@export var interaction_distance: float = 2.0
# Con el sueño en 100 se mueve a esta fracción de su velocidad
@export var tired_speed_factor: float = 0.5

# Necesidad que está satisfaciendo (null = ninguna)
var current_need: Need = null
# Objeto que está usando (null = ninguno)
var current_object: UsableObject = null
# Con quién está charlando
var talk_partner: Node3D = null
var is_talking: bool = false
# El NPC lo consulta al cortar la charla
var activity_time: float = 0.0
@onready var camera_pivot: Node3D = $"../CameraPivot"
@onready var model: Node3D = $Human
@onready var needs: Node = $Needs
# Avisa a los NPCs dónde está el jugador para que lo esquiven
@onready var navigation_obstacle: NavigationObstacle3D = $NavigationObstacle3D

func _unhandled_input(event: InputEvent) -> void:
	# Al apretar E (una vez), intenta usar el objeto que esté cerca.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if is_on_floor():
			start_using()

# Ocupa el objeto libre más cercano que esté al alcance
func start_using() -> void:
	# Si está charlando, la E corta la charla
	if is_talking:
		stop_using()
		return
	stop_using()
	var closest_distance := interaction_distance

	# Por cada necesidad, revisa los objetos que la satisfacen.
	for need: Need in needs.get_children():
		for object: UsableObject in get_tree().get_nodes_in_group(need.target_group):
			var distance := get_floor_distance(object)
			if object.is_free_for(self) and distance <= closest_distance:
				current_need = need
				current_object = object
				closest_distance = distance

	# Los asientos no satisfacen ninguna necesidad.
	for seat: UsableObject in get_tree().get_nodes_in_group("seat"):
		var distance := get_floor_distance(seat)
		if seat.is_free_for(self) and distance <= closest_distance:
			current_need = null
			current_object = seat
			closest_distance = distance

	if current_object != null:
		current_object.occupy(self)
		if current_object.lie_point != null:
			model.lie_down(current_object.lie_point)
		elif current_object.sit_point != null:
			model.sit_down(current_object.sit_point)
	else:
		talk_to_nearest()

# Distancia sobre el piso, ignorando la altura
func get_floor_distance(object: Node3D) -> float:
	var offset := object.global_position - global_position
	offset.y = 0.0
	return offset.length()

# Deja de usar el objeto y lo libera
func stop_using() -> void:
	leave_talk()
	if current_object != null:
		current_object.release(self)
	current_object = null
	current_need = null
	model.stand_up()

func _physics_process(delta: float) -> void:
	# Aplicar gravedad cuando el personaje está en el aire.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Saltar con barra espaciadora ("ui_accept") solo si está en el suelo.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = jump_velocity
		stop_using()

	# Elegir velocidad base o sprint manteniendo Shift.
	var current_speed := sprint_speed if Input.is_key_pressed(KEY_SHIFT) else speed

	# Agotado se mueve más lento
	if needs.get_node("Sleep").value >= 100.0:
		current_speed *= tired_speed_factor

	# Obtener la dirección de movimiento según los controles.
	var input_direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var camera_basis := Basis(Vector3.UP, camera_pivot.global_rotation.y)
	var direction := camera_basis * Vector3(input_direction.x, 0.0, input_direction.y)

	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed

	# Girar el modelo hacia la dirección de movimiento.
	if direction.length() > 0.01:
		# Primero deja de usar el objeto (se levanta) y después gira.
		stop_using()
		var target_angle := atan2(-direction.x, -direction.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_angle, rotation_speed * delta)

	# Mientras usa un objeto, la necesidad baja hasta llegar a cero.
	if current_need != null:
		current_need.recover(delta, current_object.recovery_per_second)
		if current_need.value <= 0.0:
			stop_using()

	# Mientras charla, mira al otro
	if is_talking:
		var to_partner := talk_partner.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y,
				atan2(-to_partner.x, -to_partner.z), rotation_speed * delta)

	# Sentado o acostado no se mueve por física (sin colisión se caería)
	if model.is_posed():
		velocity = Vector3.ZERO
	else:
		move_and_slide()

	# Informa la velocidad para que los NPCs anticipen hacia dónde va el jugador.
	navigation_obstacle.velocity = velocity

	# Le habla al NPC más cercano que esté al alcance y a la vista
func talk_to_nearest() -> void:
	var closest: Node3D = null
	var closest_distance := interaction_distance
	for npc in get_tree().get_nodes_in_group("npc"):
		var distance := get_floor_distance(npc)
		if distance <= closest_distance and npc.can_see(self):
			closest = npc
			closest_distance = distance
	if closest != null:
		closest.invite(self)

func start_talk(other: Node3D) -> void:
	talk_partner = other
	is_talking = true
	model.is_talking = true
	needs.action = "Charlando"

func end_talk() -> void:
	if not is_talking:
		return
	is_talking = false
	model.is_talking = false
	needs.action = ""
	var other := talk_partner
	talk_partner = null
	other.end_talk()

# Se va por decisión propia: el otro puede quejarse
func leave_talk() -> void:
	if not is_talking:
		return
	var other := talk_partner
	var wanted_more: bool = other.activity_time > 2.0
	end_talk()
	other.activity_time = 0.0
	if wanted_more:
		other.react(self, "¡Pero no terminé!")