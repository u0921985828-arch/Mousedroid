extends Camera3D
## Cámara 1ª persona dentro de la cabina. Sigue la cabeza del conductor.

var cabina: Node3D
var offset := Vector3(0.0, 0.0, 0.0)
var suavizado := 0.1


func _ready() -> void:
	cabina = get_parent()
	# Posición en el asiento (relativos a la cabina)
	position = Vector3(0, 1.0, -0.3)


func _process(dt: float) -> void:
	# Movimiento de cabeza con joystick derecho (look around)
	var look_input := Input.get_vector("ui_right", "ui_left", "ui_up", "ui_down")

	offset.x += look_input.y * 0.5
	offset.y += look_input.x * 0.5

	offset.x = clampf(offset.x, -0.5, 0.5)
	offset.y = clampf(offset.y, -0.5, 0.5)

	# Volver a posición neutra
	offset = offset.lerp(Vector3.ZERO, dt * suavizado)

	# Aplicar offset suave
	position = Vector3(offset.x, 1.0 + offset.y * 0.3, -0.3)
