extends CharacterBody3D
# El NPC recorre una lista de destinos y, si tiene una necesidad, va a satisfacerla.

@export var movement_speed: float = 3.0
@export var gravity: float = 20.0

# Lista de destinos (Marker3D). Se llena desde el Inspector.
@export var destinations: Array[Node3D] = []

# Índice del destino actual (0 es el primero de la lista).
var current_destination_index: int = 0
# Necesidad que está atendiendo (null = ninguna)
var current_need: Need = null

# Referencia al nodo que calcula el camino.
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D
# Referencia al nodo que administra las necesidades.
@onready var needs: Node = $Needs

func _ready() -> void:
	# Esperamos un frame para que el mapa de navegación esté listo.
	await get_tree().physics_frame
	go_to_current_destination()

func go_to_current_destination() -> void:
	# Si la lista está vacía, no hacemos nada.
	if destinations.is_empty():
		return

	# Le decimos al agente adónde queremos ir.
	navigation_agent.target_position = destinations[current_destination_index].global_position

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

	if navigation_agent.is_navigation_finished():
		# Llegamos: nos frenamos.
		velocity.x = 0.0
		velocity.z = 0.0

		if current_need != null:
			# Está frente al objeto: se queda hasta saciarse.
			current_need.recover(delta)
			if current_need.value <= 0.0:
				current_need = null
				go_to_current_destination()
		elif destinations.size() > 1:
			# Pasamos al siguiente destino; al llegar al final, volvemos al primero.
			current_destination_index = (current_destination_index + 1) % destinations.size()
			go_to_current_destination()
	else:
		# El agente nos dice cuál es el próximo punto del camino.
		var next_position: Vector3 = navigation_agent.get_next_path_position()

		# Dirección hacia ese punto, ignorando la altura.
		var direction: Vector3 = next_position - global_position
		direction.y = 0.0
		direction = direction.normalized()

		velocity.x = direction.x * movement_speed
		velocity.z = direction.z * movement_speed

	move_and_slide()