extends Node3D
## Script principal. Coordina SombraGI, Terreno, Maquina, HUD.

const Maquina := preload("res://src/Maquina.gd")
const HUD := preload("res://src/HUD.gd")

var sombra_gi: Node3D
var terreno: Node3D
var maquina: Node3D
var hud: CanvasLayer
var camara: Camera3D


func _ready() -> void:
	_inicializar_sistemas()
	_crear_camara()
	_crear_maquina()
	_crear_hud()
	print("✓ Juego cargado - Sistema completo")


func _inicializar_sistemas() -> void:
	"""Inicializar todos los sistemas del juego."""
	sombra_gi = get_node_or_null("SombraGI")
	if not sombra_gi:
		push_error("SombraGI no encontrado")

	terreno = get_node_or_null("Terreno")
	if not terreno:
		push_error("Terreno no encontrado")


func _crear_camara() -> void:
	"""Crear cámara principal."""
	camara = Camera3D.new()
	camara.position = Vector3(50, 30, 50)
	camara.look_at(Vector3(0, 0, 0), Vector3.UP)
	add_child(camara)
	camara.current = true


func _crear_maquina() -> void:
	"""Crear máquina jugable."""
	maquina = Maquina.new()
	maquina.position = Vector3(0, 5, 0)
	add_child(maquina)


func _crear_hud() -> void:
	"""Crear HUD en pantalla."""
	hud = HUD.new()
	add_child(hud)


func _process(_dt: float) -> void:
	# Actualizar cámara a seguir máquina
	if maquina and camara:
		var pos_maquina = maquina.global_position
		camara.global_position = pos_maquina + Vector3(30, 25, 30)
