extends CanvasLayer
## HUD profesional. Sistema completo de información y controles.

const Dashboard := preload("res://src/Dashboard.gd")
const Minimap := preload("res://src/Minimap.gd")
const Iconos := preload("res://src/Iconos.gd")

var dashboard: Dashboard
var minimap: Minimap
var iconos: Iconos
var canvas_control: Control

var mode: int = 0  # 0=normalidad, 1=cabina, 2=mapa completo
var rpm := 0.0
var velocidad := 0.0
var temperatura := 60.0
var combustible := 100.0
var marcha := 0


func _ready() -> void:
	dashboard = Dashboard.new()
	minimap = Minimap.new()
	iconos = Iconos.new()

	# Crear Control hijo que hará el dibujo
	canvas_control = Control.new()
	canvas_control.anchors_preset = Control.PRESET_FULL_RECT
	canvas_control.custom_minimum_size = get_viewport_rect().size
	add_child(canvas_control)
	canvas_control.draw.connect(_on_canvas_draw)


func actualizar(r: float, v: float, t: float, c: float, m: int) -> void:
	rpm = r
	velocidad = v
	temperatura = t
	combustible = c
	marcha = m
	if canvas_control:
		canvas_control.queue_redraw()


func cambiar_modo(m: int) -> void:
	mode = m % 3
	if canvas_control:
		canvas_control.queue_redraw()


func _on_canvas_draw() -> void:
	var vp = canvas_control.get_rect()

	match mode:
		0:
			_draw_normalidad(vp)
		1:
			_draw_cabina(vp)
		2:
			_draw_mapa(vp)


func _draw_normalidad(vp: Rect2) -> void:
	# Panel inferior con información crítica
	canvas_control.draw_rect(Rect2(0, vp.size.y - 120, vp.size.x, 120), Color(0, 0, 0, 0.8))

	# Barra de divisiones
	canvas_control.draw_line(Vector2(0, vp.size.y - 120), Vector2(vp.size.x, vp.size.y - 120), Color.WHITE, 2.0)

	# Izquierda: indicadores
	var y_base = vp.size.y - 100
	dashboard.draw_speedometer(canvas_control, Vector2(80, y_base), 60, velocidad, 120)
	dashboard.draw_rpm_gauge(canvas_control, Vector2(200, y_base), 60, rpm, 2500)

	# Centro: estado máquina
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(vp.size.x / 2 - 100, y_base - 30),
		"TEMP: %.0f°C" % temperatura, 0, -1, 18, Color.WHITE)
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(vp.size.x / 2 - 100, y_base),
		"COMB: %.0f%%" % combustible, 0, -1, 18, Color.WHITE)

	# Derecha: mini-mapa
	minimap.draw_minimap(canvas_control, Vector2(vp.size.x - 200, vp.size.y - 120), 150, 100)


func _draw_cabina(vp: Rect2) -> void:
	# Dashboard completo en vista cabina
	canvas_control.draw_rect(Rect2(0, 0, vp.size.x, vp.size.y), Color(0.05, 0.05, 0.05, 0.9))

	# Panel central - instrumentos principales
	var center = vp.size / 2
	var panel_w = 400
	var panel_h = 300

	canvas_control.draw_rect(Rect2(center.x - panel_w / 2, center.y - panel_h / 2, panel_w, panel_h),
		Color(0.1, 0.1, 0.12, 0.95))
	canvas_control.draw_rect(Rect2(center.x - panel_w / 2, center.y - panel_h / 2, panel_w, panel_h),
		Color(0.4, 0.4, 0.45), false, 3.0)

	# RPM grande
	dashboard.draw_rpm_gauge(canvas_control, Vector2(center.x - 150, center.y - 50), 100, rpm, 2500)

	# Velocidad grande
	dashboard.draw_speedometer(canvas_control, Vector2(center.x + 50, center.y - 50), 100, velocidad, 120)

	# Estado inferior
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(center.x - 180, center.y + 100),
		"TEMPERATURA: %.0f°C" % temperatura, 0, -1, 20, Color.WHITE)
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(center.x - 180, center.y + 130),
		"COMBUSTIBLE: %.0f%%" % combustible, 0, -1, 20, Color.WHITE)

	var marcha_txt = ["RETRO", "NEUTRO", "ADELANTE"][marcha + 1] if marcha >= -1 and marcha <= 1 else "ERROR"
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(center.x - 180, center.y + 160),
		"MARCHA: %s" % marcha_txt, 0, -1, 20,
		Color.YELLOW if marcha == 0 else Color.WHITE)


func _draw_mapa(vp: Rect2) -> void:
	# Mapa completo
	canvas_control.draw_rect(Rect2(0, 0, vp.size.x, vp.size.y), Color.BLACK)
	canvas_control.draw_string(ThemeDB.fallback_font, Vector2(20, 20),
		"MAPA COMPLETO", 0, -1, 24, Color.WHITE)
