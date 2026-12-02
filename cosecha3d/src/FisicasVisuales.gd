extends Node3D
## Efectos visuales de física: polvo, deformación terreno, agua.

var particulas_polvo: GPUParticles3D
var particulas_agua: GPUParticles3D
var deformacion_terreno: TerrainData


func _ready() -> void:
	_setup_particles()


func _setup_particles() -> void:
	# Polvo al moverse
	particulas_polvo = GPUParticles3D.new()
	var material_polvo = ParticleProcessMaterial.new()
	material_polvo.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material_polvo.emission_box_extents = Vector3(1.0, 0.1, 1.0)
	material_polvo.initial_velocity_min = -2.0
	material_polvo.initial_velocity_max = 2.0
	material_polvo.gravity = Vector3(0, -1.0, 0)
	material_polvo.lifetime_randomness = 0.5

	particulas_polvo.process_material = material_polvo
	particulas_polvo.amount = 128
	particulas_polvo.lifetime = 2.0
	add_child(particulas_polvo)

	# Agua (lluvia, charcos)
	particulas_agua = GPUParticles3D.new()
	var material_agua = ParticleProcessMaterial.new()
	material_agua.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material_agua.initial_velocity_min = -1.0
	material_agua.initial_velocity_max = 1.0
	material_agua.gravity = Vector3(0, -9.81, 0)

	particulas_agua.process_material = material_agua
	particulas_agua.amount = 256
	particulas_agua.lifetime = 1.0
	add_child(particulas_agua)


func activar_polvo(pos: Vector3) -> void:
	"""Activar efecto de polvo en posición."""
	particulas_polvo.global_position = pos
	particulas_polvo.emitting = true


func activar_agua(pos: Vector3, volumen: float) -> void:
	"""Activar efecto de agua."""
	particulas_agua.global_position = pos
	particulas_agua.amount = int(volumen * 256)
	particulas_agua.emitting = true


func deformar_terreno(pos: Vector3, radio: float, profundidad: float) -> void:
	"""Deformar terreno en área (pisadas, ruedas)."""
	# Usar raycast para encontrar altura
	var query = PhysicsRayQueryParameters3D.create(pos + Vector3(0, 10, 0), pos)
	var result = get_world_3d().direct_space_state.intersect_ray(query)

	if result:
		# Crear depresión en terreno
		var deform_pos = result.position
		# Aquí iría la lógica de deformación del terreno
		pass
