extends CanvasLayer
## HUD profesional. Sistema completo de información y controles.

const Dashboard := preload("res://src/Dashboard.gd")
const Minimap := preload("res://src/Minimap.gd")
const Iconos := preload("res://src/Iconos.gd")

var dashboard: Dashboard
var minimap: Minimap
var iconos: Iconos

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


func actualizar(r: float, v: float, t: float, c: float, m: int) -> void:
	rpm = r
	velocidad = v
	temperatura = t
	combustible = c
	marcha = m
	queue_redraw()


func cambiar_modo(m: int) -> void:
	mode = m % 3
	queue_redraw()


func _draw() -> void:
	var vp = get_viewport().get_visible_rect()

	match mode:
		0:
			_draw_normalidad(vp)
		1:
			_draw_cabina(vp)
		2:
			_draw_mapa(vp)


func _draw_normalidad(vp: Rect2i) -> void:
	# Panel inferior con información crítica
	draw_rect(Rect2(0, vp.size.y - 120, vp.size.x, 120), Color(0, 0, 0, 0.8))

	# Barra de divisiones
	draw_line(Vector2(0, vp.size.y - 120), Vector2(vp.size.x, vp.size.y - 120), Color.WHITE, 2.0)

	# Izquierda: indicadores
	var y_base = vp.size.y - 100
	dashboard.draw_speedometer(self, Vector2(80, y_base), 60, velocidad, 120)
	dashboard.draw_rpm_gauge(self, Vector2(200, y_base), 60, rpm, 2500)

	# Centro: estado máquina
	draw_string(ThemeDB.fallback_font, Vector2(vp.size.x / 2 - 100, y_base - 30),
		"TEMP: %.0f°C" % temperatura, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(vp.size.x / 2 - 100, y_base),
		"COMB: %.0f%%" % combustible, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

	# Derecha: mini-mapa
	minimap.draw_minimap(self, Vector2(vp.size.x - 200, vp.size.y - 120), 150, 100)


func _draw_cabina(vp: Rect2i) -> void:
	# Dashboard completo en vista cabina
	draw_rect(Rect2(0, 0, vp.size.x, vp.size.y), Color(0.05, 0.05, 0.05, 0.9))

	# Panel central - instrumentos principales
	var center = vp.size / 2
	var panel_w = 400
	var panel_h = 300

	draw_rect(Rect2(center.x - panel_w / 2, center.y - panel_h / 2, panel_w, panel_h),
		Color(0.1, 0.1, 0.12, 0.95))
	draw_rect(Rect2(center.x - panel_w / 2, center.y - panel_h / 2, panel_w, panel_h),
		Color(0.4, 0.4, 0.45), false, 3.0)

	# RPM grande
	dashboard.draw_rpm_gauge(self, Vector2(center.x - 150, center.y - 50), 100, rpm, 2500)

	# Velocidad grande
	dashboard.draw_speedometer(self, Vector2(center.x + 50, center.y - 50), 100, velocidad, 120)

	# Estado inferior
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 180, center.y + 100),
		"TEMPERATURA: %.0f°C" % temperatura, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 180, center.y + 130),
		"COMBUSTIBLE: %.0f%%" % combustible, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

	var marcha_txt = ["RETRO", "NEUTRO", "ADELANTE"][marcha + 1] if marcha >= -1 and marcha <= 1 else "ERROR"
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 180, center.y + 160),
		"MARCHA: %s" % marcha_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
		Color.YELLOW if marcha == 0 else Color.WHITE)


func _draw_mapa(vp: Rect2i) -> void:
	# Mapa completo
	draw_rect(Rect2(0, 0, vp.size.x, vp.size.y), Color.BLACK)
	draw_string(ThemeDB.fallback_font, Vector2(20, 20),
		"MAPA COMPLETO", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
