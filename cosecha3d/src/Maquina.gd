extends Node3D
## Máquina principal (tractor/cosechadora). Física + controles + cabina integrada.

const Cabina := preload("res://src/Cabina.gd")

var rpm: float = 0.0
var velocidad: float = 0.0
var temperatura: float = 60.0
var combustible: float = 100.0
var marcha: int = 0

var cabina: Cabina
var en_cabina: bool = false


func _ready() -> void:
	cabina = Cabina.new()
	add_child(cabina)


func _process(dt: float) -> void:
	# Física simplificada
	if en_cabina:
		_actualizar_desde_cabina(dt)

	# Desgaste
	combustible = maxf(combustible - 0.01 * (rpm / 2500.0), 0)
	temperatura = lerpf(temperatura, 60.0 + (rpm / 2500.0) * 100, dt * 0.1)


func _actualizar_desde_cabina(dt: float) -> void:
	var accel = Input.get_axis("ui_down", "ui_up")
	rpm = lerpf(rpm, accel * 2500.0, dt * 2.0)
	velocidad = lerpf(velocidad, (rpm / 2500.0) * 60.0, dt * 1.0)


func entrar_cabina() -> void:
	"""Entrar en la cabina."""
	en_cabina = true
	cabina.entrar(self)


func salir_cabina() -> void:
	"""Salir de la cabina."""
	en_cabina = false
	rpm = 0.0
	velocidad = 0.0


func get_estado() -> Dictionary:
	"""Obtener estado de la máquina."""
	return {
		"rpm": rpm,
		"velocidad": velocidad,
		"temperatura": temperatura,
		"combustible": combustible,
		"marcha": marcha,
		"en_cabina": en_cabina
	}
