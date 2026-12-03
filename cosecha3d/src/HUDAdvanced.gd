extends CanvasLayer
## HUD avanzado. Alertas, estado tareas, overlay contextual.

class Alert:
	var message: String
	var type: int  # 0=info, 1=warning, 2=error, 3=success
	var time_left: float
	var duration: float

	func _init(msg: String, alert_type: int, dur: float = 3.0) -> void:
		message = msg
		type = alert_type
		duration = dur
		time_left = dur


var alerts: Array[Alert] = []
var active_task: String = ""
var task_progress: float = 0.0
var fps: int = 0
var debug_mode: bool = false
var canvas_control: Control


func _ready() -> void:
	# Crear Control hijo que hará el dibujo
	canvas_control = Control.new()
	canvas_control.anchors_preset = Control.PRESET_FULL_RECT
	canvas_control.custom_minimum_size = get_viewport_rect().size
	add_child(canvas_control)
	canvas_control.draw.connect(_on_canvas_draw)


func _process(dt: float) -> void:
	# Actualizar alertas
	var i = 0
	while i < alerts.size():
		alerts[i].time_left -= dt
		if alerts[i].time_left <= 0:
			alerts.remove_at(i)
		else:
			i += 1

	# FPS
	fps = Engine.get_frames_per_second()
	if canvas_control:
		canvas_control.queue_redraw()


func add_alert(message: String, alert_type: int = 0, duration: float = 3.0) -> void:
	"""Añadir alerta a la cola."""
	alerts.append(Alert.new(message, alert_type, duration))


func set_task(task_name: String, progress: float = 0.0) -> void:
	"""Establecer tarea activa."""
	active_task = task_name
	task_progress = clampi(progress, 0, 100)


func clear_task() -> void:
	"""Limpiar tarea activa."""
	active_task = ""
	task_progress = 0.0


func _on_canvas_draw() -> void:
	var vp = canvas_control.get_rect()

	# Alertas (top-center)
	_draw_alerts(vp)

	# Estado de tarea (bottom-left)
	if active_task != "":
		_draw_task_progress(vp)

	# Debug info (top-right)
	if debug_mode:
		_draw_debug_info(vp)


func _draw_alerts(vp: Rect2) -> void:
	"""Dibujar alertas en la parte superior central."""
	var y_offset = 40

	for alert in alerts:
		var alpha = alert.time_left / alert.duration

		# Color según tipo
		var color = Color.WHITE
		match alert.type:
			0:  # Info
				color = Color.CYAN
			1:  # Warning
				color = Color.YELLOW
			2:  # Error
				color = Color.RED
			3:  # Success
				color = Color.GREEN

		color.a = alpha

		# Panel
		var text_width = 300
		var x = vp.size.x / 2 - text_width / 2
		canvas_control.draw_rect(Rect2(x - 10, y_offset - 15, text_width + 20, 30),
			Color(0, 0, 0, alpha * 0.7))
		canvas_control.draw_rect(Rect2(x - 10, y_offset - 15, text_width + 20, 30),
			color, false, 2.0)

		# Texto
		canvas_control.draw_string(ThemeDB.fallback_font, Vector2(x, y_offset),
			alert.message, 1, text_width, 14, color)

		y_offset += 40


func _draw_task_progress(vp: Rect2) -> void:
	"""Dibujar progreso de tarea actual."""
	var x = 20
	var y = vp.size.y - 80
	var width = 300
	var height = 60

	# Panel
	canvas_control.draw_rect(Rect2(x, y, width, height), Color(0, 0, 0, 0.8))
	canvas_control.draw_rect(Rect2(x, y, width, height), Color(0.3, 0.6, 0.3), false, 2.0)

	# Título
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(x + 10, y + 10),
		"TAREA: %s" % active_task, 0, -1, 14, Color.WHITE)

	# Barra de progreso
	var bar_x = x + 10
	var bar_y = y + 30
	var bar_width = width - 20
	var bar_height = 15

	canvas_control.draw_rect(Rect2(bar_x, bar_y, bar_width, bar_height), Color(0.1, 0.1, 0.1))
	var fill_width = bar_width * (task_progress / 100.0)
	canvas_control.draw_rect(Rect2(bar_x, bar_y, fill_width, bar_height), Color(0.4, 1.0, 0.4))
	canvas_control.draw_rect(Rect2(bar_x, bar_y, bar_width, bar_height), Color.WHITE, false, 1.0)

	# Porcentaje
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(bar_x + bar_width / 2 - 15, bar_y + 2),
		"%.0f%%" % task_progress, 0, -1, 12, Color.WHITE)


func _draw_debug_info(vp: Rect2) -> void:
	"""Dibujar información de debug."""
	var x = vp.size.x - 180
	var y = 10

	# Panel
	canvas_control.draw_rect(Rect2(x, y, 170, 80), Color(0, 0, 0, 0.8))
	canvas_control.draw_rect(Rect2(x, y, 170, 80), Color(0.5, 0.5, 0.5), false, 1.0)

	# Información
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(x + 5, y + 5),
		"FPS: %d" % fps, 0, -1, 12, Color.GREEN)
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(x + 5, y + 20),
		"MEM: %.1f MB" % (OS.get_static_memory_usage() / 1024.0 / 1024.0),
		0, -1, 12, Color.GREEN)
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(x + 5, y + 35),
		"DELTA: %.3f ms" % (get_process_delta_time() * 1000.0),
		0, -1, 12, Color.GREEN)
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(x + 5, y + 50),
		"NODES: %d" % get_tree().get_node_count(),
		0, -1, 12, Color.GREEN)
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(x + 5, y + 65),
		"DEBUG: ON",
		0, -1, 12, Color.YELLOW)


func toggle_debug() -> void:
	"""Alternar modo debug."""
	debug_mode = !debug_mode
	if canvas_control:
		canvas_control.queue_redraw()
