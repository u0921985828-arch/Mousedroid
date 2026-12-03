extends Node3D
## Animaciones de máquina: ruedas, brazos cosechador, bandas transportadoras.

var ruedas: Array[Node3D] = []
var cosechador: Node3D
var banda: Node3D

var rpm_actual: float = 0.0
var velocidad_actual: float = 0.0


func _ready() -> void:
	# Crear ruedas simuladas
	for i in range(4):
		var rueda = Node3D.new()
		rueda.name = "Rueda_%d" % i
		add_child(rueda)
		ruedas.append(rueda)


func _process(dt: float) -> void:
	# Animar ruedas
	for rueda in ruedas:
		rueda.rotation.x += (rpm_actual / 60.0) * dt


func actualizar_rpm(rpm: float) -> void:
	"""Actualizar RPM para animaciones."""
	rpm_actual = rpm


func actualizar_velocidad(vel: float) -> void:
	"""Actualizar velocidad para animaciones."""
	velocidad_actual = vel


func animar_cosecha(intensidad: float) -> void:
	"""Animar brazo cosechador."""
	# 0.0 a 1.0
	pass
