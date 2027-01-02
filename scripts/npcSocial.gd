class_name NpcSocial
extends Node
# Maneja lo social del NPC: saludos y charlas.

# --- Ajustes (se editan en el Inspector) ---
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

# El NPC al que pertenece este nodo
@onready var npc: Npc = get_parent()

# Descuenta las esperas para volver a saludar o charlar
func update_cooldowns(delta: float) -> void:
	npc.update_memory(greeted, delta)
	npc.update_memory(talked, delta)

# Avanza lo social. Devuelve verdadero si el NPC no tiene que hacer nada más en este cuadro
func process(delta: float) -> bool:
	look_for_greeting()
	if greet_time > 0.0:
		greet(delta)
		return true
	if talk_partner != null:
		if is_talking:
			talk(delta)
			return true
		follow_partner()
	return false

# Corta el saludo y la charla
func reset() -> void:
	greet_time = 0.0
	end_talk()
	talk_partner = null

func can_greet() -> bool:
	return npc.is_available() and greet_time <= 0.0

# Busca a alguien cerca y a la vista para saludarse
func look_for_greeting() -> void:
	if not can_greet():
		return
	for other: Npc in get_tree().get_nodes_in_group("npc"):
		if other == npc or greeted.has(other) or not other.social.can_greet():
			continue
		if npc.global_position.distance_to(other.global_position) <= greet_distance \
				and npc.can_see(other):
			start_greeting(other)
			other.social.start_greeting(npc)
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
	npc.needs.action = greet_text
	npc.stand_still()

# Gira el modelo para mirar a otro
func face(target: Node3D, delta: float) -> void:
	var direction := target.global_position - npc.global_position
	npc.model.rotation.y = lerp_angle(npc.model.rotation.y,
			atan2(-direction.x, -direction.z), npc.rotation_speed * delta)

# Elige al azar a alguien que esté libre
func find_partner() -> Node3D:
	var options: Array[Node3D] = []
	for other: Npc in get_tree().get_nodes_in_group("npc"):
		if other != npc and not talked.has(other) and other.is_available():
			options.append(other)
	if options.is_empty():
		return null
	return options[npc.random.randi_range(0, options.size() - 1)]

# Camina hacia el otro y, al llegar, empieza la charla
func follow_partner() -> void:
	if not talk_partner.is_available():
		npc.choose_activity()
		return

	var point := talk_partner.global_position
	point.y = npc.global_position.y
	npc.navigation_agent.target_position = point

	if npc.global_position.distance_to(talk_partner.global_position) <= talk_distance \
			and npc.can_see(talk_partner):
		var other := talk_partner
		if other.social.accepts_talk(npc):
			start_talk(other)
			other.social.start_talk(npc)
		else:
			talked[other] = talk_cooldown
			other.social.talked[npc] = talk_cooldown
			npc.choose_activity()
			react(other, "Uh, bueno...")
			other.react(npc, "Ahora no")

# Si también lo estaba buscando, acepta seguro
func accepts_talk(other: Node3D) -> bool:
	return talk_partner == other or npc.random.randf() < accept_chance

func start_talk(other: Node3D) -> void:
	npc.stop_using()
	npc.current_activity = Npc.Activity.TALK
	talk_partner = other
	is_talking = true
	npc.model.is_talking = true
	# Cada uno se cansa a su tiempo
	npc.activity_time = talk_time * npc.random.randf_range(0.7, 1.3)
	greeted[other] = greet_cooldown
	talked[other] = talk_cooldown
	npc.navigation_agent.target_position = npc.global_position

func talk(delta: float) -> void:
	face(talk_partner, delta)
	npc.needs.action = "Charlando"
	npc.stand_still()
	npc.activity_time -= delta
	if npc.activity_time <= 0.0:
		npc.choose_activity()

# Corta la charla de los dos
func end_talk() -> void:
	if not is_talking:
		return
	is_talking = false
	npc.model.is_talking = false
	var other := talk_partner
	talk_partner = null
	other.end_talk()
	# Si lo dejaron con ganas de seguir, se queja
	if other.activity_time > 2.0:
		other.react(npc, "¡Pero no terminé!")
	# El otro elige qué hacer después
	other.activity_time = 0.0

# El jugador le quiere hablar
func invite(player: Node3D) -> void:
	# Si está ocupado, ni contesta
	if not npc.is_available():
		return
	if not talked.has(player) and accepts_talk(player):
		start_talk(player)
		player.start_talk(npc)
	else:
		talked[player] = talk_cooldown
		react(player, "Ahora no")
