extends CanvasLayer
## Pantalla del dashboard de la cabina. Muestra RPM, velocidad, marcha.

var cabina: Node3D
var rpm := 0.0
var velocidad := 0.0
var marcha := 0
var canvas_control: Control


func _ready() -> void:
	# Crear Control hijo que hará el dibujo
	canvas_control = Control.new()
	canvas_control.anchors_preset = Control.PRESET_FULL_RECT
	canvas_control.custom_minimum_size = get_viewport_rect().size
	add_child(canvas_control)
	canvas_control.draw.connect(_on_canvas_draw)


func conectar(cab: Node3D) -> void:
	cabina = cab


func actualizar(r: float, v: float, m: int) -> void:
	rpm = r
	velocidad = v
	marcha = m
	if canvas_control:
		canvas_control.queue_redraw()


func _on_canvas_draw() -> void:
	if not cabina:
		return

	var vp_size := canvas_control.get_rect().size
	var margin := 20.0

	# Panel inferior derecho (cabina info)
	canvas_control.draw_rect(Rect2(vp_size.x - 200, vp_size.y - 100, 180, 80), Color(0, 0, 0, 0.7))

	# RPM
	canvas_control.draw_string(
		ThemeDB.fallback_font,
		Vector2(vp_size.x - 180, vp_size.y - 80),
		"RPM: %.0f" % rpm,
		0,
		-1,
		16,
		Color.WHITE
	)

	# Velocidad
	canvas_control.draw_string(
		ThemeDB.fallback_font,
		Vector2(vp_size.x - 180, vp_size.y - 60),
		"V: %.1f km/h" % velocidad,
		0,
		-1,
		16,
		Color.WHITE
	)

	# Marcha
	var marcha_str: String = ["N", "F", "A"][marcha + 1]
	canvas_control.draw_string(
		ThemeDB.fallback_font,
		Vector2(vp_size.x - 180, vp_size.y - 40),
		"M: %s" % marcha_str,
		0,
		-1,
		16,
		Color.WHITE
	)
