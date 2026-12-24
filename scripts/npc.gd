extends CharacterBody3D
# El NPC recorre una lista de destinos y, si tiene hambre, va a la heladera.

@export var movement_speed: float = 3.0
@export var gravity: float = 20.0

# Lista de destinos (Marker3D). Se llena desde el Inspector.
@export var destinations: Array[Node3D] = []

# Punto frente a la heladera. Se asigna desde el Inspector.
@export var fridge_point: Node3D
# A partir de cuánta hambre va a comer
@export var hunger_threshold: float = 60.0

# Índice del destino actual (0 es el primero de la lista).
var current_destination_index: int = 0
# Indica si ya decidió ir a la heladera
var going_to_fridge: bool = false

# Referencia al nodo que calcula el camino.
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D
# Referencia al nodo que guarda el hambre.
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

func go_to_fridge() -> void:
	going_to_fridge = true
	navigation_agent.target_position = fridge_point.global_position

func _physics_process(delta: float) -> void:
	# Gravedad: si no estamos en el piso, caemos.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Si tiene hambre y todavía no está yendo, cambia de destino.
	if not going_to_fridge and fridge_point != null and needs.hunger >= hunger_threshold:
		go_to_fridge()

	if navigation_agent.is_navigation_finished():
		# Llegamos: nos frenamos.
		velocity.x = 0.0
		velocity.z = 0.0

		if going_to_fridge:
			# Está frente a la heladera: come hasta saciarse.
			needs.eat(delta)
			if needs.hunger <= 0.0:
				going_to_fridge = false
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