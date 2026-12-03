extends Node3D
## Sistema de animaciones avanzadas para máquinas y objetos.

var tween: Tween
var animando: bool = false


func animar_ruedas(node: Node3D, rpm: float, dt: float) -> void:
	"""Animar rotación de ruedas."""
	var velocidad_angular = (rpm / 60.0) * TAU
	node.rotation.z += velocidad_angular * dt


func animar_brazo_cosechador(node: Node3D, posicion: float) -> void:
	"""Animar brazo de cosecha (0.0 a 1.0)."""
	posicion = clampf(posicion, 0.0, 1.0)

	if tween:
		tween.kill()

	tween = create_tween()
	tween.set_trans(Tween.TRANS_SMOOTH)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(node, "rotation:x", posicion * PI / 4, 0.5)


func animar_entrada_salida_cabina(camera: Camera3D, entrando: bool) -> void:
	"""Animar transición a cabina."""
	if tween:
		tween.kill()

	tween = create_tween()
	tween.set_trans(Tween.TRANS_EXPO)
	tween.set_ease(Tween.EASE_OUT)

	if entrando:
		# Acercar cámara
		tween.tween_property(camera, "position", Vector3(0, 1.5, 0.5), 1.0)
	else:
		# Alejar cámara
		tween.tween_property(camera, "position", Vector3(0, 20, 20), 1.0)


func pulso_visual(node: Node3D, escala_max: float = 1.2, duracion: float = 0.3) -> void:
	"""Efecto de pulso."""
	if tween:
		tween.kill()

	tween = create_tween()
	tween.set_loops(1)
	tween.set_trans(Tween.TRANS_SINE)

	tween.tween_property(node, "scale", Vector3.ONE * escala_max, duracion / 2)
	tween.tween_property(node, "scale", Vector3.ONE, duracion / 2)


func agitar(node: Node3D, intensidad: float = 0.1, duracion: float = 0.5) -> void:
	"""Efecto de agitación."""
	if tween:
		tween.kill()

	var pos_original = node.position

	tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_loops(int(duracion * 10))

	tween.tween_property(node, "position",
		pos_original + Vector3(randf_range(-intensidad, intensidad), 0, 0), 0.05)


func desvanecimiento_entrada(node: Node3D, duracion: float = 1.0) -> void:
	"""Desvanecer entrada."""
	if tween:
		tween.kill()

	var material = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.alpha_scissor = BaseMaterial3D.ALPHA_SCISSOR_DISCARD

	if node is MeshInstance3D:
		node.material_override = material

	var alpha = 0.0
	tween = create_tween()
	tween.tween_method(func(value: float):
		alpha = value
		if node.material_override:
			node.material_override.albedo_color.a = value
	, 0.0, 1.0, duracion)
