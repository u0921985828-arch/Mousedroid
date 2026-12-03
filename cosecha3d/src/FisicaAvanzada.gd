extends Node3D
## Física realista: gravedad, fricción, pendientes, deformación.

var gravedad: float = 9.81
var friccion_suelo: float = 0.8
var friccion_aire: float = 0.1


func calcular_velocidad_pendiente(pendiente: float, velocidad: float) -> float:
	"""Ajustar velocidad según pendiente."""
	var factor = 1.0 - (pendiente * 0.3)
	return velocidad * factor


func aplicar_friccion(velocidad: Vector3, dt: float) -> Vector3:
	"""Aplicar fricción al movimiento."""
	return velocidad * pow(1.0 - friccion_suelo, dt)


func simular_deformacion_terreno(pos: Vector3, fuerza: float) -> Dictionary:
	"""Simular depresión en el terreno."""
	return {
		"centro": pos,
		"radio": fuerza * 0.5,
		"profundidad": fuerza * 0.1,
		"radio_suavizado": fuerza * 1.0
	}


func calcular_deslizamiento(pendiente: float, peso: float) -> Vector3:
	"""Calcular vector de deslizamiento."""
	if abs(pendiente) < 0.1:
		return Vector3.ZERO

	var angulo = asin(clampf(pendiente, -1.0, 1.0))
	return Vector3(sin(angulo), 0, cos(angulo)) * peso


func aplicar_amortiguacion(velocidad: Vector3, amortiguacion: float, dt: float) -> Vector3:
	"""Suavizar cambios de velocidad."""
	return velocidad.lerp(Vector3.ZERO, amortiguacion * dt)


func calcular_impacto(velocidad: Vector3, dureza: float = 1.0) -> float:
	"""Calcular magnitud de impacto."""
	return velocidad.length() * dureza
