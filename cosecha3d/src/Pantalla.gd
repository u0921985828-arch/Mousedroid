extends Control
## Pantalla del dashboard de la cabina. Muestra RPM, velocidad, marcha.

var cabina: Node3D
var rpm := 0.0
var velocidad := 0.0
var marcha := 0


func _ready() -> void:
	pass


func conectar(cab: Node3D) -> void:
	cabina = cab


func actualizar(r: float, v: float, m: int) -> void:
	rpm = r
	velocidad = v
	marcha = m


func _draw() -> void:
	if not cabina:
		return

	var vp_size := get_viewport().get_visible_rect().size
	var margin := 20.0

	# Panel inferior derecho (cabina info)
	draw_rect(Rect2(vp_size.x - 200, vp_size.y - 100, 180, 80), Color(0, 0, 0, 0.7))

	# RPM
	draw_string(
		ThemeDB.fallback_font,
		Vector2(vp_size.x - 180, vp_size.y - 80),
		"RPM: %.0f" % rpm,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		16,
		Color.WHITE
	)

	# Velocidad
	draw_string(
		ThemeDB.fallback_font,
		Vector2(vp_size.x - 180, vp_size.y - 60),
		"V: %.1f km/h" % velocidad,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		16,
		Color.WHITE
	)

	# Marcha
	var marcha_str: String = ["N", "F", "A"][marcha + 1]
	draw_string(
		ThemeDB.fallback_font,
		Vector2(vp_size.x - 180, vp_size.y - 40),
		"M: %s" % marcha_str,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		16,
		Color.WHITE
	)

	queue_redraw()
