extends Node
## Sistema de misiones y progresión de juego.

class Mision:
	var id: String
	var titulo: String
	var descripcion: String
	var objetivo: int
	var progreso: int = 0
	var recompensa: int = 0
	var completada: bool = false

	func _init(p_id: String, p_titulo: String, p_desc: String, p_objetivo: int, p_recompensa: int) -> void:
		id = p_id
		titulo = p_titulo
		descripcion = p_desc
		objetivo = p_objetivo
		recompensa = p_recompensa


var misiones: Array[Mision] = []
var mision_activa: Mision = null


func _ready() -> void:
	_crear_misiones_iniciales()


func _crear_misiones_iniciales() -> void:
	"""Crear misiones tutoriales."""
	misiones.append(Mision.new(
		"m1_bienvenida",
		"Bienvenido a la granja",
		"Explora el campo y familiarízate con los controles",
		100,
		500
	))

	misiones.append(Mision.new(
		"m2_cosecha",
		"Tu primera cosecha",
		"Cosecha 5 sectores de maíz",
		5,
		1000
	))

	misiones.append(Mision.new(
		"m3_dinero",
		"Dinero para invertir",
		"Acumula 5000 monedas",
		5000,
		2000
	))

	misiones.append(Mision.new(
		"m4_maquina",
		"Nueva máquina",
		"Desbloquea una nueva maquinaria",
		1,
		3000
	))

	mision_activa = misiones[0]


func aceptar_mision(id: String) -> bool:
	"""Aceptar una misión."""
	for m in misiones:
		if m.id == id:
			mision_activa = m
			return true
	return false


func actualizar_progreso(cantidad: int) -> void:
	"""Actualizar progreso de misión activa."""
	if not mision_activa:
		return

	mision_activa.progreso += cantidad

	if mision_activa.progreso >= mision_activa.objetivo:
		completar_mision()


func completar_mision() -> int:
	"""Completar misión activa."""
	if not mision_activa or mision_activa.completada:
		return 0

	mision_activa.completada = true
	var recompensa = mision_activa.recompensa

	# Buscar siguiente misión
	for m in misiones:
		if not m.completada:
			mision_activa = m
			break

	return recompensa


func get_mision_actual() -> Dictionary:
	"""Obtener datos de misión actual."""
	if not mision_activa:
		return {}

	var porcentaje = int((float(mision_activa.progreso) / mision_activa.objetivo) * 100)

	return {
		"titulo": mision_activa.titulo,
		"descripcion": mision_activa.descripcion,
		"progreso": mision_activa.progreso,
		"objetivo": mision_activa.objetivo,
		"porcentaje": porcentaje,
		"recompensa": mision_activa.recompensa
	}


func get_estadisticas_misiones() -> Dictionary:
	"""Obtener estadísticas generales."""
	var completadas = 0
	var total = misiones.size()

	for m in misiones:
		if m.completada:
			completadas += 1

	return {
		"completadas": completadas,
		"total": total,
		"porcentaje": int((float(completadas) / total) * 100)
	}
