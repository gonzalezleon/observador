extends CharacterBody3D
# El NPC recorre una lista de destinos y, si tiene una necesidad, va a satisfacerla.
# Mientras camina, esquiva a los otros NPCs.

@export var movement_speed: float = 3.0
@export var gravity: float = 20.0
# Qué tan rápido gira el modelo hacia donde camina
@export var rotation_speed: float = 12.0
# Actividades del tiempo libre
enum Activity { WALK, REST, LOOK }
var current_activity: Activity = Activity.REST
# Segundos que faltan para elegir otra cosa (arranca con una pausa corta)
var activity_time: float = 0.5
# Hacia dónde mira cuando está mirando alrededor
var look_angle: float = 0.0
var random := RandomNumberGenerator.new()
# Ficha del personaje
@export var data: NpcData

# Necesidad que está atendiendo (null = ninguna)
var current_need: Need = null

# Referencia al nodo que calcula el camino.
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D
# Referencia al nodo que administra las necesidades.
@onready var needs: Node = $Needs
# Referencia al modelo que se ve.
@onready var model: Node3D = $Human

func _ready() -> void:
	apply_data()
	# Activamos la evasión: el agente corrige nuestra velocidad para no chocar.
	navigation_agent.avoidance_enabled = true
	navigation_agent.max_speed = movement_speed
	# Cuando termina de calcular la velocidad corregida, llama a esta función.
	navigation_agent.velocity_computed.connect(_on_velocity_computed)

func go_to_need(need: Need) -> void:
	# Busca el primer objeto del grupo que satisface la necesidad.
	var point: Node3D = get_tree().get_first_node_in_group(need.target_group)
	if point == null:
		return

	current_need = need
	navigation_agent.target_position = point.global_position

func _physics_process(delta: float) -> void:
	# Gravedad: si no estamos en el piso, caemos.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Si está libre y alguna necesidad es urgente, va a atenderla.
	if current_need == null:
		var urgent_need: Need = needs.get_most_urgent()
		if urgent_need != null:
			go_to_need(urgent_need)

	# Velocidad que queremos tener (cero si ya llegamos).
	var desired_velocity: Vector3 = Vector3.ZERO

	if navigation_agent.is_navigation_finished():
		if current_need != null:
			# Está frente al objeto: se queda hasta saciarse.
			current_need.recover(delta)
			if current_need.value <= 0.0:
				current_need = null
				choose_activity()
		else:
			if current_activity == Activity.LOOK:
				model.rotation.y = lerp_angle(model.rotation.y, look_angle, 3.0 * delta)
				# Cuando se acaba el tiempo, elige otra cosa
			activity_time -= delta
			# Si era un paseo, ya llegó: elige enseguida
			if current_activity == Activity.WALK or activity_time <= 0.0:
				choose_activity()

		# Quieto tiene más prioridad: los que caminan son los que lo rodean.
		navigation_agent.avoidance_priority = 1.0
	else:
		# Dirección hacia el próximo punto del camino, ignorando la altura.
		var direction: Vector3 = navigation_agent.get_next_path_position() - global_position
		direction.y = 0.0
		desired_velocity = direction.normalized() * movement_speed
		navigation_agent.avoidance_priority = 0.5
		# Si el paseo tarda demasiado, lo abandona
		if current_need == null:
			activity_time -= delta
			if activity_time <= 0.0:
				choose_activity()

	update_action_text()
	# Le pasamos la velocidad deseada al agente para que la corrija.
	navigation_agent.velocity = desired_velocity

# Sortea una actividad según los pesos de la ficha
func choose_activity() -> void:
	var weights := PackedFloat32Array([1.0, 1.0, 1.0])
	if data != null:
		weights = PackedFloat32Array([data.walk_weight, data.rest_weight, data.look_weight])
	current_activity = random.rand_weighted(weights) as Activity

	match current_activity:
		Activity.WALK:
			# Un punto al azar de la zona caminable.
			navigation_agent.target_position = NavigationServer3D.map_get_random_point(
					navigation_agent.get_navigation_map(), 1, false)
			# Tiempo máximo para llegar: lo que debería tardar, más un margen
			var distance := global_position.distance_to(navigation_agent.target_position)
			activity_time = distance / movement_speed * 1.5 + 2.0
		Activity.REST:
			activity_time = random.randf_range(3.0, 7.0)
			navigation_agent.target_position = global_position
		Activity.LOOK:
			activity_time = random.randf_range(1.5, 3.0)
			look_angle = random.randf_range(-PI, PI)
			navigation_agent.target_position = global_position

func _on_velocity_computed(safe_velocity: Vector3) -> void:
	# Si ya llegamos, no dejamos que la evasión nos corra del lugar.
	if navigation_agent.is_navigation_finished():
		safe_velocity = Vector3.ZERO

	velocity.x = safe_velocity.x
	velocity.z = safe_velocity.z
	move_and_slide()

	# Girar el modelo hacia donde se está moviendo.
	if Vector2(velocity.x, velocity.z).length() > 0.1:
		var target_angle := atan2(-velocity.x, -velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, 
			target_angle, rotation_speed * get_physics_process_delta_time())

# Copia los datos de la ficha al NPC
func apply_data() -> void:
	if data == null:
		return

	movement_speed = data.movement_speed
	needs.character_name = data.display_name
	needs.get_node("Hunger").increase_per_second = data.hunger_per_second
	needs.get_node("Sleep").increase_per_second = data.sleep_per_second

	# En 3D la escala agranda o achica desde el centro del nodo.
	# Como los pies están 1 m más abajo, se corrige la altura para que no flote.
	model.scale = Vector3.ONE * data.height_scale
	model.position.y = data.height_scale - 1.0

	# Cada parte del modelo recibe una copia de su material, teñida
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(i).duplicate() as StandardMaterial3D
			if material != null:
				material.albedo_color = data.color
				mesh.set_surface_override_material(i, material)

# Elige el texto según lo que está haciendo
func update_action_text() -> void:
	if current_need == null:
		match current_activity:
			Activity.WALK:
				needs.action = "Paseando"
			Activity.REST:
				needs.action = "Descansando"
			Activity.LOOK:
				needs.action = "Mirando alrededor"
	elif navigation_agent.is_navigation_finished():
		needs.action = current_need.using_text
	else:
		needs.action = current_need.going_text