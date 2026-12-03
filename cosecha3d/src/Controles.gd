extends Node3D
## Controles interactivos dentro de la cabina: volante, palanca, botones.

var activos := false


func _ready() -> void:
	pass


func habilitar(on: bool) -> void:
	activos = on


func _process(_dt: float) -> void:
	if not activos:
		return

	# Volante: girar con joystick izquierdo X
	var volante_input := Input.get_axis("ui_left", "ui_right")
	if absf(volante_input) > 0.1:
		get_parent().volante_girar(volante_input)

	# Cambio de marcha con botones
	if Input.is_action_just_pressed("ui_down"):
		pass  ## atrás
	elif Input.is_action_just_pressed("ui_up"):
		pass  ## adelante
	elif Input.is_action_just_pressed("ui_accept"):
		pass  ## neutro


func _input(ev: InputEvent) -> void:
	if not activos or ev is not InputEventScreenTouch:
		return

	# Touch en zona del volante para girar
	if ev.pressed:
		var screen_pos: Vector2 = ev.position
		# Dividir pantalla: izq=girar, der=velocidad
		if screen_pos.x < get_viewport().get_visible_rect().size.x / 2:
			pass  ## girar
		else:
			pass  ## acelerador
