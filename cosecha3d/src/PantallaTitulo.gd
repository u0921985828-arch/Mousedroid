extends CanvasLayer
## Pantalla de título con menú principal.

func _ready() -> void:
	_crear_menu()


func _crear_menu() -> void:
	"""Crear menú principal."""
	# Fondo
	var rect = ColorRect.new()
	rect.color = Color(0.1, 0.2, 0.1)
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	add_child(rect)

	# Título del juego
	var titulo = Label.new()
	titulo.text = "COSECHA3D"
	titulo.anchor_left = 0.5
	titulo.anchor_top = 0.2
	titulo.offset_left = -120
	titulo.offset_top = -40
	titulo.add_theme_font_size_override("font_size", 70)
	titulo.add_theme_color_override("font_color", Color(0, 1, 0))
	add_child(titulo)

	# Subtítulo
	var subtitulo = Label.new()
	subtitulo.text = "Simulación de Granja"
	subtitulo.anchor_left = 0.5
	subtitulo.anchor_top = 0.3
	subtitulo.offset_left = -80
	subtitulo.add_theme_font_size_override("font_size", 24)
	subtitulo.add_theme_color_override("font_color", Color.GRAY)
	add_child(subtitulo)

	# Botones
	_crear_boton("JUGAR", 0.5, _on_jugar_presionado)
	_crear_boton("CONTINUAR", 0.6, _on_continuar_presionado)
	_crear_boton("OPCIONES", 0.7, _on_opciones_presionado)
	_crear_boton("SALIR", 0.8, _on_salir_presionado)

	# Versión
	var version = Label.new()
	version.text = "v1.0.0-beta"
	version.anchor_left = 0.5
	version.anchor_bottom = 0.0
	version.offset_left = -50
	version.offset_bottom = -20
	version.add_theme_font_size_override("font_size", 12)
	version.add_theme_color_override("font_color", Color.GRAY)
	add_child(version)


func _crear_boton(texto: String, posicion_y: float, callback: Callable) -> void:
	"""Crear botón del menú."""
	var boton = Button.new()
	boton.text = texto
	boton.anchor_left = 0.5
	boton.anchor_top = posicion_y
	boton.offset_left = -80
	boton.offset_top = -20
	boton.custom_minimum_size = Vector2(160, 50)
	boton.add_theme_font_size_override("font_size", 24)

	# Estilo
	var stylebox = StyleBoxFlat.new()
	stylebox.bg_color = Color(0, 0.5, 0)
	boton.add_theme_stylebox_override("normal", stylebox)

	boton.pressed.connect(callback)
	add_child(boton)


func _on_jugar_presionado() -> void:
	"""Iniciar nuevo juego."""
	get_tree().change_scene_to_file("res://src/PantallaCarga.tscn")


func _on_continuar_presionado() -> void:
	"""Continuar partida guardada."""
	get_tree().change_scene_to_file("res://src/PantallaCarga.tscn")


func _on_opciones_presionado() -> void:
	"""Abrir opciones."""
	print("Opciones no implementadas aún")


func _on_salir_presionado() -> void:
	"""Salir del juego."""
	get_tree().quit()
