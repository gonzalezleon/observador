extends CharacterBody3D
# El NPC elige qué hacer en su tiempo libre y, si tiene una necesidad, va a satisfacerla.
# Mientras camina, esquiva a los otros NPCs.

# --- Ajustes (se editan en el Inspector) ---
# Ficha del personaje
@export var data: NpcData

@export_group("Movimiento")
@export var movement_speed: float = 3.0
@export var gravity: float = 20.0
# Qué tan rápido gira el modelo hacia donde camina
@export var rotation_speed: float = 12.0

@export_group("Objetos")
# Cuántos metros se aleja de un objeto al terminar de usarlo
@export var exit_distance: float = 3.5
# A cuántos metros se da cuenta de que un objeto está ocupado
@export var notice_distance: float = 3.0
# Capas de colisión que tapan la vista (la 2 son las paredes y el piso)
@export_flags_3d_physics var sight_mask: int = 2
# Segundos que espera antes de volver a un objeto que encontró ocupado
@export var retry_delay: float = 5.0

@export_group("Dormir en el piso")
# Sueño que recupera por segundo en el piso (la mitad que en la cama)
@export var floor_recovery_per_second: float = 10.0
# Con cuánto sueño se despierta si duerme en el piso
@export var floor_wake_value: float = 50.0
# No se desploma a menos de estos metros de un objeto, para no taparlo
@export var clear_distance: float = 1.5

@export_group("Social")
# A cuántos metros saluda a otro
@export var greet_distance: float = 2.5
# Segundos que dura el saludo
@export var greet_duration: float = 1.5
# Segundos hasta volver a saludar al mismo
@export var greet_cooldown: float = 60.0
# A qué distancia se ponen a charlar
@export var talk_distance: float = 1.8
# Segundos hasta volver a buscar al mismo para charlar
@export var talk_cooldown: float = 30.0

# --- Estado (cambia mientras se juega) ---
# Actividades del tiempo libre
enum Activity { WALK, REST, LOOK, SIT, TALK }
var current_activity: Activity = Activity.REST
# Segundos que faltan para elegir otra cosa (arranca con una pausa corta)
var activity_time: float = 0.5
# Hacia dónde mira cuando está mirando alrededor
var look_angle: float = 0.0
var random := RandomNumberGenerator.new()

# Necesidad que está atendiendo (null = ninguna)
var current_need: Need = null
# Objeto al que va o que está usando (null = ninguno)
var current_object: UsableObject = null
# Objetos que encontró ocupados y cuántos segundos falta para reintentar
var busy_memory: Dictionary = {}
# Verdadero mientras duerme en el piso
var sleeping_on_floor: bool = false
# Verdadero mientras está sentado
var is_sitting: bool = false

# Segundos que le quedan al saludo actual
var greet_time: float = 0.0
var greet_target: Node3D = null
# Lo que dice al reaccionar
var greet_text: String = ""
# A quiénes saludó hace poco
var greeted: Dictionary = {}

# Con quién quiere charlar o está charlando
var talk_partner: Node3D = null
var is_talking: bool = false
# Salen de la ficha
var accept_chance: float = 0.7
var talk_time: float = 8.0
# Con quiénes charló (o le dijeron que no) hace poco
var talked: Dictionary = {}

# --- Nodos ---
# Calcula el camino
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D
# Administra las necesidades
@onready var needs: Node = $Needs
# Modelo que se ve
@onready var model: Node3D = $Human

func _ready() -> void:
	apply_data()
	# Activamos la evasión: el agente corrige nuestra velocidad para no chocar.
	navigation_agent.avoidance_enabled = true
	navigation_agent.max_speed = movement_speed
	# Cuando termina de calcular la velocidad corregida, llama a esta función.
	navigation_agent.velocity_computed.connect(_on_velocity_computed)
	# Así los NPCs se pueden encontrar entre ellos
	add_to_group("npc")

# Atiende la necesidad urgente más alta que tenga un objeto para probar
func go_to_urgent_need() -> void:
	for need: Need in needs.get_urgent_needs():
		var object := find_object(need.target_group)
		if object != null:
			# Si estaba sentado (o yendo a un asiento), primero lo suelta
			stop_using()
			current_need = need
			current_object = object
			navigation_agent.target_position = object.global_position
			return

# Devuelve el objeto más cercano del grupo, salteando los que recuerda ocupados.
# No sabe si está libre: eso lo descubre al acercarse.
func find_object(group: String) -> UsableObject:
	var closest: UsableObject = null
	var closest_distance := INF
	for object: UsableObject in get_tree().get_nodes_in_group(group):
		var distance := global_position.distance_to(object.global_position)
		if not busy_memory.has(object) and distance < closest_distance:
			closest = object
			closest_distance = distance
	return closest

# Elige un asiento al azar, salteando los que recuerda ocupados
func find_seat() -> UsableObject:
	var seats: Array[UsableObject] = []
	for seat: UsableObject in get_tree().get_nodes_in_group("seat"):
		if not busy_memory.has(seat):
			seats.append(seat)
	if seats.is_empty():
		return null
	return seats[random.randi_range(0, seats.size() - 1)]

# Si está lo bastante cerca y lo ocupa otro, lo recuerda y desiste
func check_if_busy() -> void:
	if current_object == null or current_object.is_free_for(self):
		return

	# Distancia sobre el piso, ignorando la altura
	var offset := current_object.global_position - global_position
	offset.y = 0.0
	# Solo se entera si está cerca y no hay una pared en el medio
	if offset.length() <= notice_distance and can_see(current_object):
		busy_memory[current_object] = retry_delay
		stop_using()
		choose_activity()

# Traza una línea hasta el objeto: si no choca con una pared, lo ve
func can_see(object: Node3D) -> bool:
	var target := object.global_position
	# La línea va horizontal, a la altura del cuerpo
	target.y = global_position.y
	var query := PhysicsRayQueryParameters3D.create(global_position, target, sight_mask)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

# Descuenta el tiempo de cada recuerdo y olvida los que ya se cumplieron
func update_memory(memory: Dictionary, delta: float) -> void:
	for key in memory.keys():
		memory[key] -= delta
		if memory[key] <= 0.0:
			memory.erase(key)

# Con el sueño al máximo va a una cama y, si no tiene a cuál ir, duerme en el piso
func check_exhaustion() -> void:
	var sleep: Need = needs.get_node("Sleep")
	if sleep.value < 100.0:
		return
	# Si está satisfaciendo otra necesidad, primero termina (de un asiento sí se levanta)
	if current_need != null and current_object.user == self:
		return
	# Si ya va camino a una cama, sigue
	if current_need == sleep:
		return

	var bed := find_object(sleep.target_group)
	if bed != null:
		stop_using()
		current_need = sleep
		current_object = bed
		navigation_agent.target_position = bed.global_position
	elif not is_near_object():
		stop_using()
		sleeping_on_floor = true
		model.lie_down(null)
		navigation_agent.target_position = global_position

# Verdadero si está pegado a algún objeto que satisface una necesidad
func is_near_object() -> bool:
	for need: Need in needs.get_children():
		for object: UsableObject in get_tree().get_nodes_in_group(need.target_group):
			var offset := object.global_position - global_position
			offset.y = 0.0
			if offset.length() < clear_distance:
				return true
	return false

# Duerme donde está hasta recuperar lo suficiente
func sleep_on_floor(delta: float) -> void:
	var sleep: Need = needs.get_node("Sleep")
	sleep.recover(delta, floor_recovery_per_second)
	needs.action = "Durmiendo en el piso"
	stand_still()

	if sleep.value <= floor_wake_value:
		sleeping_on_floor = false
		model.stand_up()
		choose_activity()

# Deja de usar el objeto y lo libera
func stop_using() -> void:
	if current_object != null:
		current_object.release(self)
	current_object = null
	current_need = null
	is_sitting = false
	model.stand_up()
	greet_time = 0.0
	end_talk()
	talk_partner = null

# Terminó de usar el objeto: lo libera y se aleja para dejar el lugar
func finish_using() -> void:
	var exit_point := current_object.global_position \
			+ current_object.get_exit_direction() * exit_distance
	stop_using()
	current_activity = Activity.WALK
	navigation_agent.target_position = exit_point
	activity_time = exit_distance / movement_speed * 1.5 + 2.0

func _physics_process(delta: float) -> void:
	# Gravedad: si no estamos en el piso, caemos.
	if not is_on_floor():
		velocity.y -= gravity * delta

	update_memory(busy_memory, delta)
	update_memory(greeted, delta)
	update_memory(talked, delta)

	# Dormido en el piso no hace nada más
	if sleeping_on_floor:
		sleep_on_floor(delta)
		return

	check_exhaustion()
	if sleeping_on_floor:
		return

	if current_need == null:
		look_for_greeting()
		if greet_time > 0.0:
			greet(delta)
			return
		if current_need == null and talk_partner != null:
			if is_talking:
				talk(delta)
				return
			follow_partner()

	check_if_busy()

	# Si está libre y alguna necesidad es urgente, va a atenderla.
	if current_need == null:
		go_to_urgent_need()

	check_exhaustion()
	if sleeping_on_floor:
		return

	# Velocidad que queremos tener (cero si ya llegamos).
	var desired_velocity: Vector3 = Vector3.ZERO

	if navigation_agent.is_navigation_finished():
		if current_need != null:
			# Está frente al objeto: lo ocupa y se queda hasta saciarse.
			if current_object.occupy(self):
				if current_object.lie_point != null:
					model.lie_down(current_object.lie_point)
				current_need.recover(delta, current_object.recovery_per_second)
				if current_need.value <= 0.0:
					finish_using()
		else:
			if current_activity == Activity.LOOK:
				model.rotation.y = lerp_angle(model.rotation.y, look_angle, 3.0 * delta)
			# Llegó al asiento: lo ocupa y se queda un rato
			if current_activity == Activity.SIT and not is_sitting \
					and current_object != null and current_object.occupy(self):
				is_sitting = true
				model.sit_down(current_object.sit_point)
				activity_time = random.randf_range(8.0, 15.0)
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
	# Si venía de un asiento, se levanta y lo libera
	stop_using()

	var weights := PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0])
	if data != null:
		weights = PackedFloat32Array([data.walk_weight, data.rest_weight,
				data.look_weight, data.sit_weight, data.talk_weight])
	current_activity = random.rand_weighted(weights) as Activity

	# Si quiere sentarse y no tiene a cuál ir, descansa de pie
	if current_activity == Activity.SIT:
		current_object = find_seat()
		if current_object == null:
			current_activity = Activity.REST

	# Si quiere charlar y no hay nadie libre, descansa
	if current_activity == Activity.TALK:
		talk_partner = find_partner()
		if talk_partner == null:
			current_activity = Activity.REST

	match current_activity:
		Activity.WALK:
			# Un punto al azar de la zona caminable.
			go_to_free_time_point(NavigationServer3D.map_get_random_point(
					navigation_agent.get_navigation_map(), 1, false))
		Activity.SIT:
			go_to_free_time_point(current_object.global_position)
		Activity.TALK:
			go_to_free_time_point(talk_partner.global_position)
		Activity.REST:
			activity_time = random.randf_range(3.0, 7.0)
			navigation_agent.target_position = global_position
		Activity.LOOK:
			activity_time = random.randf_range(1.5, 3.0)
			look_angle = random.randf_range(-PI, PI)
			navigation_agent.target_position = global_position

# Camina a un punto, con un tiempo máximo para llegar
func go_to_free_time_point(point: Vector3) -> void:
	# Godot mide la distancia en 3D: el destino tiene que estar a la altura del cuerpo
	point.y = global_position.y
	navigation_agent.target_position = point
	# Lo que debería tardar, más un margen
	activity_time = global_position.distance_to(point) / movement_speed * 1.5 + 2.0

# Libre, de pie y sin otra charla
func is_available() -> bool:
	return current_need == null and not sleeping_on_floor \
			and not is_sitting and not is_talking

func can_greet() -> bool:
	return is_available() and greet_time <= 0.0

# Busca a alguien cerca y a la vista para saludarse
func look_for_greeting() -> void:
	if not can_greet():
		return
	for other in get_tree().get_nodes_in_group("npc"):
		if other == self or greeted.has(other) or not other.can_greet():
			continue
		if global_position.distance_to(other.global_position) <= greet_distance \
				and can_see(other):
			start_greeting(other)
			other.start_greeting(self)
			return

func start_greeting(other: Node3D) -> void:
	react(other, "¡Hola!")
	greeted[other] = greet_cooldown

# Se frena un momento, mira al otro y dice algo
func react(other: Node3D, text: String) -> void:
	greet_target = other
	greet_time = greet_duration
	greet_text = text

# Se frena, mira al otro y saluda
func greet(delta: float) -> void:
	greet_time -= delta
	face(greet_target, delta)
	needs.action = greet_text
	navigation_agent.avoidance_priority = 1.0
	navigation_agent.velocity = Vector3.ZERO

# Gira el modelo para mirar a otro
func face(target: Node3D, delta: float) -> void:
	var direction := target.global_position - global_position
	model.rotation.y = lerp_angle(model.rotation.y,
			atan2(-direction.x, -direction.z), rotation_speed * delta)

# Elige al azar a alguien que esté libre
func find_partner() -> Node3D:
	var options: Array[Node3D] = []
	for other in get_tree().get_nodes_in_group("npc"):
		if other != self and not talked.has(other) and other.is_available():
			options.append(other)
	if options.is_empty():
		return null
	return options[random.randi_range(0, options.size() - 1)]

# Camina hacia el otro y, al llegar, empieza la charla
func follow_partner() -> void:
	if not talk_partner.is_available():
		choose_activity()
		return

	var point := talk_partner.global_position
	point.y = global_position.y
	navigation_agent.target_position = point

	if global_position.distance_to(talk_partner.global_position) <= talk_distance \
			and can_see(talk_partner):
		var other := talk_partner
		if other.accepts_talk(self):
			start_talk(other)
			other.start_talk(self)
		else:
			talked[other] = talk_cooldown
			other.talked[self] = talk_cooldown
			choose_activity()
			react(other, "Uh, bueno...")
			other.react(self, "Ahora no")

# Si también lo estaba buscando, acepta seguro
func accepts_talk(other: Node3D) -> bool:
	return talk_partner == other or random.randf() < accept_chance

func start_talk(other: Node3D) -> void:
	stop_using()
	current_activity = Activity.TALK
	talk_partner = other
	is_talking = true
	model.is_talking = true
	# Cada uno se cansa a su tiempo
	activity_time = talk_time * random.randf_range(0.7, 1.3)
	greeted[other] = greet_cooldown
	talked[other] = talk_cooldown
	navigation_agent.target_position = global_position

func talk(delta: float) -> void:
	face(talk_partner, delta)
	needs.action = "Charlando"
	navigation_agent.avoidance_priority = 1.0
	navigation_agent.velocity = Vector3.ZERO
	activity_time -= delta
	if activity_time <= 0.0:
		choose_activity()

# Corta la charla de los dos
func end_talk() -> void:
	if not is_talking:
		return
	is_talking = false
	model.is_talking = false
	var other := talk_partner
	talk_partner = null
	other.end_talk()
	# Si lo dejaron con ganas de seguir, se queja
	if other.activity_time > 2.0:
		other.react(self, "¡Pero no terminé!")
	# El otro elige qué hacer después
	other.activity_time = 0.0

# El jugador le quiere hablar
func invite(player: Node3D) -> void:
	# Si está ocupado, ni contesta
	if not is_available():
		return
	if not talked.has(player) and accepts_talk(player):
		start_talk(player)
		player.start_talk(self)
	else:
		talked[player] = talk_cooldown
		react(player, "Ahora no")
	
# Se queda quieto, con prioridad para que los demás lo rodeen
func stand_still() -> void:
	navigation_agent.avoidance_priority = 1.0
	navigation_agent.velocity = Vector3.ZERO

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
	accept_chance = data.accept_chance
	talk_time = data.talk_time
	needs.character_name = data.display_name
	needs.get_node("Hunger").minutes_to_threshold = data.hunger_minutes
	needs.get_node("Sleep").minutes_to_threshold = data.sleep_minutes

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
			Activity.SIT:
				needs.action = "Sentado" if is_sitting else "Yendo a sentarse"
			Activity.TALK:
				needs.action = "Buscando charla"
	elif navigation_agent.is_navigation_finished():
		needs.action = current_need.using_text
	else:
		needs.action = current_need.going_text
