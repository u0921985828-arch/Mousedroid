extends Node
## Gestor de estados del HUD. Modos y transiciones.

signal mode_changed(new_mode: int)
signal visibility_changed(visible: bool)

enum HUDMode {
	NORMAL = 0,
	CABIN = 1,
	MAP = 2,
	FULLSCREEN = 3
}

var current_mode: int = HUDMode.NORMAL
var is_visible: bool = true
var transition_time: float = 0.3
var transition_progress: float = 0.0
var is_transitioning: bool = false
var target_mode: int = HUDMode.NORMAL


func _process(dt: float) -> void:
	if is_transitioning:
		transition_progress += dt / transition_time
		if transition_progress >= 1.0:
			current_mode = target_mode
			is_transitioning = false
			transition_progress = 1.0
			mode_changed.emit(current_mode)


func set_mode(mode: int) -> void:
	"""Cambiar modo con transición."""
	if mode == current_mode:
		return

	target_mode = mode % 4
	is_transitioning = true
	transition_progress = 0.0


func cycle_mode() -> void:
	"""Ciclar entre modos."""
	set_mode((current_mode + 1) % 4)


func toggle_visibility() -> void:
	"""Mostrar/ocultar HUD."""
	is_visible = !is_visible
	visibility_changed.emit(is_visible)


func get_alpha() -> float:
	"""Obtener alpha basado en transición."""
	if is_transitioning:
		return lerpf(0.0, 1.0, transition_progress)
	return 1.0


func get_mode_name() -> String:
	"""Nombre del modo actual."""
	match current_mode:
		HUDMode.NORMAL:
			return "NORMAL"
		HUDMode.CABIN:
			return "CABINA"
		HUDMode.MAP:
			return "MAPA"
		HUDMode.FULLSCREEN:
			return "PANTALLA COMPLETA"
	return "DESCONOCIDO"
