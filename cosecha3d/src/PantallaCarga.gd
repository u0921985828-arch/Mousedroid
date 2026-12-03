extends CanvasLayer
## Pantalla de carga con barra de progreso.

var progreso: float = 0.0
var velocidad_carga: float = 0.5


func _ready() -> void:
	_crear_ui_carga()


func _crear_ui_carga() -> void:
	"""Crear elementos de carga."""
	# Fondo
	var rect = ColorRect.new()
	rect.color = Color(0.05, 0.05, 0.05)
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	add_child(rect)

	# Título
	var titulo = Label.new()
	titulo.text = "CARGANDO..."
	titulo.anchor_left = 0.5
	titulo.anchor_top = 0.4
	titulo.offset_left = -80
	titulo.offset_top = -30
	titulo.add_theme_font_size_override("font_size", 40)
	titulo.add_theme_color_override("font_color", Color.WHITE)
	add_child(titulo)

	# Barra de progreso
	var barra_bg = ColorRect.new()
	barra_bg.color = Color(0.2, 0.2, 0.2)
	barra_bg.anchor_left = 0.25
	barra_bg.anchor_top = 0.5
	barra_bg.anchor_right = 0.75
	barra_bg.offset_top = 30
	barra_bg.custom_minimum_size = Vector2(0, 20)
	add_child(barra_bg)

	# Relleno
	var barra_relleno = ColorRect.new()
	barra_relleno.name = "BarraRelleno"
	barra_relleno.color = Color(0, 1, 0)
	barra_relleno.anchor_left = 0.25
	barra_relleno.anchor_top = 0.5
	barra_relleno.offset_top = 30
	barra_relleno.custom_minimum_size = Vector2(0, 20)
	add_child(barra_relleno)

	# Porcentaje
	var porcentaje = Label.new()
	porcentaje.name = "Porcentaje"
	porcentaje.anchor_left = 0.5
	porcentaje.anchor_top = 0.5
	porcentaje.offset_top = 60
	porcentaje.add_theme_font_size_override("font_size", 20)
	porcentaje.add_theme_color_override("font_color", Color.WHITE)
	add_child(porcentaje)


func _process(dt: float) -> void:
	progreso += velocidad_carga * dt
	progreso = minf(progreso, 1.0)

	# Actualizar barra
	var barra = get_node("BarraRelleno")
	if barra:
		barra.size.x = (get_viewport().get_visible_rect().size.x * 0.5) * progreso

	# Actualizar porcentaje
	var porcent = get_node("Porcentaje")
	if porcent:
		porcent.text = "%d%%" % int(progreso * 100)

	if progreso >= 1.0:
		_carga_completada()


func _carga_completada() -> void:
	"""Transición al juego principal."""
	get_tree().change_scene_to_file("res://src/Main.tscn")
