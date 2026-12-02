extends Node3D
## Cabina interior de máquina. 1ª persona con controles interactivos.
## Vista desde adentro: volante, palanca de velocidades, botones, pantalla.

const CabinaCamara := preload("res://src/CabinaCamara.gd")
const Controles := preload("res://src/Controles.gd")
const Pantalla := preload("res://src/Pantalla.gd")

var activa := false
var maquina: Node3D
var camara: Camera3D
var controles: Controles
var pantalla: Pantalla

var rpm := 0.0
var velocidad := 0.0
var marcha := 0  ## 1=adelante, -1=atrás, 0=neutro


func _ready() -> void:
	camara = Camera3D.new()
	camara.position = Vector3(0, 1.0, -0.3)  ## asiento conductor
	add_child(camara)

	controles = Controles.new()
	add_child(controles)

	pantalla = Pantalla.new()
	add_child(pantalla)

	pantalla.conectar(self)


func entrar(maq: Node3D) -> void:
	"""El jugador entra a la cabina."""
	maquina = maq
	activa = true
	camara.current = true
	controles.habilitar(true)


func salir() -> void:
	"""El jugador sale de la cabina."""
	activa = false
	camara.current = false
	controles.habilitar(false)


func _process(dt: float) -> void:
	if not activa:
		return

	# Entrada: acelerador/freno
	var accel := Input.get_axis("ui_down", "ui_up")
	rpm = lerpf(rpm, accel * 2500.0, dt * 2.0)
	rpm = maxf(rpm - 50.0 * dt, 0.0)  ## desaceleración natural

	# Marcha
	if Input.is_action_just_pressed("ui_right"):
		marcha = 1
	elif Input.is_action_just_pressed("ui_left"):
		marcha = -1
	elif Input.is_action_just_pressed("ui_accept"):
		marcha = 0

	# Velocidad (simplificada)
	if marcha != 0:
		velocidad = lerpf(velocidad, float(marcha) * rpm / 2500.0 * 20.0, dt * 0.5)
	else:
		velocidad = lerpf(velocidad, 0.0, dt * 1.0)

	# Transmitir a máquina
	if maquina:
		maquina.velocidad = velocidad

	# Actualizar pantalla
	pantalla.actualizar(rpm, velocidad, marcha)


func volante_girar(angulo: float) -> void:
	"""Girar volante (entrada táctil o joystick)."""
	if maquina:
		maquina.rotation.y += angulo * 0.02
