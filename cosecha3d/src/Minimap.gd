extends Node
## Mini-mapa con posición del jugador y puntos de interés.

func draw_minimap(canvas: CanvasLayer, pos: Vector2, width: float, height: float,
	player_pos: Vector3 = Vector3.ZERO, zoom: float = 0.1) -> void:
	"""Dibujar mini-mapa."""
	# Fondo del mapa
	canvas.draw_rect(Rect2(pos, Vector2(width, height)), Color(0.1, 0.1, 0.12))
	canvas.draw_rect(Rect2(pos, Vector2(width, height)), Color(0.4, 0.4, 0.45), false, 2.0)

	# Grid
	for x in range(0, int(width), 20):
		canvas.draw_line(pos + Vector2(x, 0), pos + Vector2(x, height), Color(0.2, 0.2, 0.2), 0.5)
	for y in range(0, int(height), 20):
		canvas.draw_line(pos + Vector2(0, y), pos + Vector2(width, y), Color(0.2, 0.2, 0.2), 0.5)

	# Centro: posición del jugador
	var center = pos + Vector2(width / 2, height / 2)
	canvas.draw_circle(center, 6, Color.GREEN)
	canvas.draw_circle(center, 6, Color.WHITE, false, 1.0)

	# Brújula (norte arriba)
	canvas.draw_line(center, center + Vector2(0, -15), Color.RED, 2.0)
	canvas.draw_string(ThemeDB.fallback_font, center + Vector2(-8, -20), "N",
		HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color.RED)

	# Coordenadas
	canvas.draw_string(ThemeDB.fallback_font, pos + Vector2(5, height - 20),
		"X: %.0f Z: %.0f" % [player_pos.x, player_pos.z],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)


func draw_field_map(canvas: CanvasLayer, pos: Vector2, width: float, height: float,
	sectors_harvested: int, total_sectors: int) -> void:
	"""Mapa de campo con sectores."""
	# Panel
	canvas.draw_rect(Rect2(pos, Vector2(width, height)), Color(0.05, 0.1, 0.05))
	canvas.draw_rect(Rect2(pos, Vector2(width, height)), Color(0.2, 0.5, 0.2), false, 2.0)

	# Grid de sectores (6x6)
	var sector_w = width / 6
	var sector_h = height / 6

	for y in range(6):
		for x in range(6):
			var sector_pos = pos + Vector2(x * sector_w, y * sector_h)
			var sector_idx = y * 6 + x

			# Color según estado
			var color = Color(0.1, 0.3, 0.1) if sector_idx < sectors_harvested else Color(0.3, 0.2, 0.1)
			canvas.draw_rect(Rect2(sector_pos, Vector2(sector_w, sector_h)), color)
			canvas.draw_rect(Rect2(sector_pos, Vector2(sector_w, sector_h)), Color.WHITE, false, 1.0)

	# Texto de progreso
	canvas.draw_string(ThemeDB.fallback_font, pos + Vector2(5, height + 5),
		"PROGRESO: %d / %d" % [sectors_harvested, total_sectors],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
