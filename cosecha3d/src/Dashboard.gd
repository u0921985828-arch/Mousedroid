extends Node
## Instrumentos del dashboard: tacómetro, velocímetro, gauges.

func draw_rpm_gauge(canvas: CanvasLayer, pos: Vector2, radius: float, rpm: float, max_rpm: float) -> void:
	"""Dibujar tacómetro circular."""
	# Círculo de fondo
	canvas.draw_circle(pos, radius, Color(0.15, 0.15, 0.15))
	canvas.draw_circle(pos, radius, Color(0.3, 0.3, 0.3), false, 2.0)

	# Escala (marcas)
	for i in range(0, int(max_rpm) + 1, 500):
		var angle = (float(i) / max_rpm) * PI - PI / 2
		var inner = pos + Vector2(cos(angle), sin(angle)) * (radius - 10)
		var outer = pos + Vector2(cos(angle), sin(angle)) * radius
		var color = Color.RED if i > max_rpm * 0.8 else Color.WHITE
		canvas.draw_line(inner, outer, color, 2.0)

	# Aguja
	var angle = (rpm / max_rpm) * PI - PI / 2
	var needle_end = pos + Vector2(cos(angle), sin(angle)) * (radius - 15)
	canvas.draw_line(pos, needle_end, Color.RED, 3.0)

	# Centro
	canvas.draw_circle(pos, 5, Color.WHITE)

	# Texto
	canvas.draw_string(ThemeDB.fallback_font, pos + Vector2(-30, radius - 15),
		"%.0f RPM" % rpm, HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color.WHITE)


func draw_speedometer(canvas: CanvasLayer, pos: Vector2, radius: float, speed: float, max_speed: float) -> void:
	"""Dibujar velocímetro circular."""
	# Círculo de fondo
	canvas.draw_circle(pos, radius, Color(0.15, 0.15, 0.15))
	canvas.draw_circle(pos, radius, Color(0.3, 0.3, 0.3), false, 2.0)

	# Escala
	for i in range(0, int(max_speed) + 1, 20):
		var angle = (float(i) / max_speed) * PI - PI / 2
		var inner = pos + Vector2(cos(angle), sin(angle)) * (radius - 8)
		var outer = pos + Vector2(cos(angle), sin(angle)) * radius
		var color = Color.ORANGE if i > max_speed * 0.8 else Color.WHITE
		canvas.draw_line(inner, outer, color, 1.5)

	# Aguja
	var angle = (speed / max_speed) * PI - PI / 2
	var needle_end = pos + Vector2(cos(angle), sin(angle)) * (radius - 12)
	canvas.draw_line(pos, needle_end, Color.GREEN, 3.0)

	# Centro
	canvas.draw_circle(pos, 5, Color.WHITE)

	# Texto
	canvas.draw_string(ThemeDB.fallback_font, pos + Vector2(-25, radius - 12),
		"%.0f km/h" % speed, HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color.WHITE)


func draw_progress_bar(canvas: CanvasLayer, pos: Vector2, width: float, height: float,
	value: float, label: String, color: Color) -> void:
	"""Barra de progreso horizontal."""
	# Fondo
	canvas.draw_rect(Rect2(pos, Vector2(width, height)), Color(0.1, 0.1, 0.1))

	# Relleno
	var fill_width = width * (value / 100.0)
	canvas.draw_rect(Rect2(pos, Vector2(fill_width, height)), color)

	# Borde
	canvas.draw_rect(Rect2(pos, Vector2(width, height)), Color.WHITE, false, 1.0)

	# Texto
	canvas.draw_string(ThemeDB.fallback_font, pos + Vector2(10, height / 2 - 7),
		"%s: %.0f%%" % [label, value], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


func draw_digital_display(canvas: CanvasLayer, pos: Vector2, width: float, height: float,
	text: String, value: float = 0.0) -> void:
	"""Display digital tipo LCD."""
	# Panel
	canvas.draw_rect(Rect2(pos, Vector2(width, height)), Color(0.05, 0.1, 0.05))
	canvas.draw_rect(Rect2(pos, Vector2(width, height)), Color(0.3, 0.6, 0.3), false, 1.0)

	# Texto
	var display_text = "%s: %.1f" % [text, value] if value != 0.0 else text
	canvas.draw_string(ThemeDB.fallback_font, pos + Vector2(width / 2 - 40, height / 2 - 7),
		display_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(0.4, 1.0, 0.4))
