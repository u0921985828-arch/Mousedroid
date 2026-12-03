## Cálculos de posición y color solar.

static func elevacion(hora: float) -> float:
	"""Ángulo de elevación solar."""
	var angulo = sin((hora / 24.0) * PI - PI / 2.0)
	return max(0, angulo * 90)


static func azimuth(hora: float) -> float:
	"""Ángulo azimutal (N=0, E=90, S=180, O=270)."""
	return (hora / 24.0) * 360.0


static func color(hora: float) -> Color:
	"""Color dinámico según hora."""
	var factor = sin((hora / 24.0) * PI)

	if hora < 6:  # Noche
		return Color(0.1, 0.1, 0.2)
	elif hora < 12:  # Mañana
		return Color.WHITE.lerp(Color(1, 0.8, 0.6), (12 - hora) / 6.0)
	elif hora < 18:  # Tarde
		return Color(1, 0.8, 0.6).lerp(Color(1, 0.6, 0.4), (18 - hora) / 6.0)
	else:  # Atardecer/Noche
		return Color(1, 0.6, 0.4).lerp(Color(0.1, 0.1, 0.2), (hora - 18) / 6.0)


static func energia(hora: float) -> float:
	"""Intensidad lumínica."""
	var factor = sin((hora / 24.0) * PI)
	return max(0.3, factor)
