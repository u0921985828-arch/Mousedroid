extends Node3D
## Script principal. Coordina SombraGI, Terreno, Cabina, Maquinas.

var sombra_gi: Node3D
var terreno: Node3D
var game_manager: Node


func _ready() -> void:
	_inicializar_sistemas()
	_crear_camara()
	print("✓ Juego cargado correctamente")


func _inicializar_sistemas() -> void:
	"""Inicializar todos los sistemas del juego."""
	# Iluminación y sombras
	sombra_gi = get_node_or_null("SombraGI")
	if not sombra_gi:
		push_error("SombraGI no encontrado en Main")

	# Terreno
	terreno = get_node_or_null("Terreno")
	if not terreno:
		push_error("Terreno no encontrado en Main")


func _crear_camara() -> void:
	"""Crear cámara principal."""
	var cam = Camera3D.new()
	cam.position = Vector3(50, 30, 50)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
	add_child(cam)
	cam.current = true


func _process(_dt: float) -> void:
	pass
