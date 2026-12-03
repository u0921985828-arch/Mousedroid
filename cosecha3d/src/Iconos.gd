extends Node
## Iconos dibujados por código. Sin emojis.

func draw_icon_fuel(canvas: CanvasLayer, pos: Vector2, size: float, color: Color) -> void:
	"""Icono de combustible (tanque)."""
	var w = size / 3
	var h = size
	# Tanque
	canvas.draw_rect(Rect2(pos.x - w / 2, pos.y, w, h * 0.8), color, false, 2.0)
	# Tapa
	canvas.draw_rect(Rect2(pos.x - w / 4, pos.y - 5, w / 2, 5), color, false, 2.0)


func draw_icon_temperature(canvas: CanvasLayer, pos: Vector2, size: float, color: Color) -> void:
	"""Icono de temperatura (termómetro)."""
	var r = size / 4
	# Bulbo
	canvas.draw_circle(pos, r, color)
	# Tubo
	canvas.draw_line(pos - Vector2(0, r), pos - Vector2(0, size), color, 2.0)


func draw_icon_speed(canvas: CanvasLayer, pos: Vector2, size: float, color: Color) -> void:
	"""Icono de velocidad (punta de flecha)."""
	var points = PackedVector2Array([
		pos + Vector2(0, -size / 2),
		pos + Vector2(size / 3, size / 3),
		pos + Vector2(0, size / 4),
		pos + Vector2(-size / 3, size / 3)
	])
	canvas.draw_colored_polygon(points, color)


func draw_icon_rpm(canvas: CanvasLayer, pos: Vector2, size: float, color: Color) -> void:
	"""Icono de RPM (círculo con puntos)."""
	canvas.draw_circle(pos, size / 2, color, false, 2.0)
	# Tres puntos alrededor
	for i in range(3):
		var angle = (i / 3.0) * TAU
		var p = pos + Vector2(cos(angle), sin(angle)) * (size / 3)
		canvas.draw_circle(p, 2, color)


func draw_icon_location(canvas: CanvasLayer, pos: Vector2, size: float, color: Color) -> void:
	"""Icono de posición (alfiler)."""
	var r = size / 2
	# Punta
	canvas.draw_line(pos, pos + Vector2(0, size), color, 2.0)
	# Círculo
	canvas.draw_circle(pos - Vector2(0, size / 2), r, color, false, 2.0)


func draw_icon_battery(canvas: CanvasLayer, pos: Vector2, size: float, percent: float, color: Color) -> void:
	"""Icono de batería/combustible."""
	var w = size / 2
	var h = size
	# Cuerpo
	canvas.draw_rect(Rect2(pos.x - w / 2, pos.y, w, h), color, false, 2.0)
	# Relleno
	var fill_h = h * (percent / 100.0)
	canvas.draw_rect(Rect2(pos.x - w / 2 + 2, pos.y + h - fill_h, w - 4, fill_h), color)
	# Terminal
	canvas.draw_line(pos + Vector2(-w / 4, -3), pos + Vector2(w / 4, -3), color, 2.0)


func draw_icon_warning(canvas: CanvasLayer, pos: Vector2, size: float, color: Color) -> void:
	"""Icono de advertencia (triángulo)."""
	var points = PackedVector2Array([
		pos + Vector2(0, -size / 2),
		pos + Vector2(size / 2, size / 2),
		pos + Vector2(-size / 2, size / 2)
	])
	canvas.draw_colored_polygon(points, color)
	# Signo de exclamación adentro
	canvas.draw_circle(pos, 2, Color.BLACK)


func draw_icon_ok(canvas: CanvasLayer, pos: Vector2, size: float, color: Color) -> void:
	"""Icono de OK (check)."""
	var points = PackedVector2Array([
		pos + Vector2(-size / 3, 0),
		pos + Vector2(-size / 6, size / 3),
		pos + Vector2(size / 2, -size / 3)
	])
	canvas.draw_polyline(points, color, 3.0)


func draw_icon_arrow(canvas: CanvasLayer, pos: Vector2, size: float, direction: int, color: Color) -> void:
	"""Icono de flecha. Direction: 0=arriba, 1=derecha, 2=abajo, 3=izquierda."""
	var angle = (direction * PI / 2.0)
	var end = pos + Vector2(cos(angle), sin(angle)) * size
	canvas.draw_line(pos, end, color, 3.0)

	# Punta
	var perp_angle = angle + PI / 4
	var tip1 = end + Vector2(cos(perp_angle), sin(perp_angle)) * (size / 3)
	var tip2 = end + Vector2(cos(perp_angle + PI / 2), sin(perp_angle + PI / 2)) * (size / 3)
	canvas.draw_line(end, tip1, color, 2.0)
	canvas.draw_line(end, tip2, color, 2.0)
