extends Node
## Sistema de guardado/carga de progreso.

const SAVE_PATH = "user://cosecha3d_save.dat"

var progreso: Dictionary = {
	"tiempo_jugado": 0.0,
	"dinero": 0,
	"campos_cosechados": 0,
	"cultivos_plantados": 0,
	"nivel": 1,
	"maquinas_desbloqueadas": [],
	"ultimas_coordenadas": Vector3.ZERO
}


func _ready() -> void:
	cargar()


func guardar() -> bool:
	"""Guardar progreso."""
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false

	var json = JSON.stringify(progreso)
	file.store_string(json)
	return true


func cargar() -> bool:
	"""Cargar progreso guardado."""
	if not FileAccess.file_exists(SAVE_PATH):
		return false

	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false

	var json_str = file.get_as_text()
	var json = JSON.new()

	if json.parse(json_str) == OK:
		progreso = json.data
		return true

	return false


func actualizar_tiempo(dt: float) -> void:
	"""Actualizar tiempo jugado."""
	progreso["tiempo_jugado"] += dt

	if int(progreso["tiempo_jugado"]) % 60 == 0:
		guardar()


func agregar_dinero(cantidad: int) -> void:
	"""Sumar dinero."""
	progreso["dinero"] += cantidad
	guardar()


func incrementar_campos_cosechados() -> void:
	"""Incrementar contador."""
	progreso["campos_cosechados"] += 1
	guardar()


func get_progreso() -> Dictionary:
	"""Obtener datos de progreso."""
	return progreso.duplicate()


func reset_progreso() -> void:
	"""Reiniciar juego."""
	progreso = {
		"tiempo_jugado": 0.0,
		"dinero": 0,
		"campos_cosechados": 0,
		"cultivos_plantados": 0,
		"nivel": 1,
		"maquinas_desbloqueadas": [],
		"ultimas_coordenadas": Vector3.ZERO
	}
	guardar()
