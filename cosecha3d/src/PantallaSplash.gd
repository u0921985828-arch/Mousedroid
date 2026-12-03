extends CanvasLayer
## Pantalla de splash inicial. Logo + fade.

var duracion: float = 3.0
var tiempo_transcurrido: float = 0.0


func _ready() -> void:
	_crear_splash()


func _crear_splash() -> void:
	"""Crear elemento splash."""
	var rect = ColorRect.new()
	rect.color = Color.BLACK
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	add_child(rect)

	# Logo (texto centrado)
	var label = Label.new()
	label.text = "COSECHA3D"
	label.anchor_left = 0.5
	label.anchor_top = 0.5
	label.offset_left = -100
	label.offset_top = -30
	label.add_theme_font_size_override("font_size", 60)
	var font_color = Color.WHITE
	label.add_theme_color_override("font_color", font_color)
	add_child(label)

	# Subtítulo
	var subtitulo = Label.new()
	subtitulo.text = "Farming Simulation"
	subtitulo.anchor_left = 0.5
	subtitulo.anchor_top = 0.5
	subtitulo.offset_left = -120
	subtitulo.offset_top = 40
	subtitulo.add_theme_font_size_override("font_size", 20)
	subtitulo.add_theme_color_override("font_color", Color.GRAY)
	add_child(subtitulo)


func _process(dt: float) -> void:
	tiempo_transcurrido += dt

	if tiempo_transcurrido >= duracion:
		_pasar_a_titulo()


func _pasar_a_titulo() -> void:
	"""Transición a pantalla de título."""
	get_tree().change_scene_to_file("res://src/PantallaTitulo.tscn")
