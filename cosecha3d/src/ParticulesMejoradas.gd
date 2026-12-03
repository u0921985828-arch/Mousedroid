extends Node3D
## Sistema de partículas visuales mejorado.

func crear_efecto_polvo(pos: Vector3, intensidad: float = 1.0) -> GPUParticles3D:
	"""Crear efecto de polvo realista."""
	var particles = GPUParticles3D.new()
	particles.position = pos

	var material = ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 0.5 * intensidad

	material.initial_velocity_min = -2.0 * intensidad
	material.initial_velocity_max = 2.0 * intensidad
	material.gravity = Vector3(0, -1.0, 0)
	material.lifetime_randomness = 0.5
	material.damping_min = 0.5
	material.damping_max = 1.0

	particles.process_material = material
	particles.amount = int(50 * intensidad)
	particles.lifetime = 3.0
	particles.speed_scale = 1.0

	return particles


func crear_efecto_lluvia(area_size: Vector3, intensidad: float = 1.0) -> GPUParticles3D:
	"""Crear efecto de lluvia."""
	var particles = GPUParticles3D.new()

	var material = ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = area_size / 2

	material.initial_velocity_min = -0.5
	material.initial_velocity_max = -5.0
	material.gravity = Vector3(0, -20.0, 0)
	material.lifetime_randomness = 0.3

	particles.process_material = material
	particles.amount = int(100 * intensidad)
	particles.lifetime = 2.0

	return particles


func crear_efecto_humo(pos: Vector3, duracion: float = 2.0) -> GPUParticles3D:
	"""Crear efecto de humo."""
	var particles = GPUParticles3D.new()
	particles.position = pos

	var material = ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 0.3

	material.initial_velocity_min = -1.0
	material.initial_velocity_max = 1.0
	material.gravity = Vector3(0, 1.0, 0)
	material.lifetime_randomness = 0.4
	material.scale_min = 0.5
	material.scale_max = 2.0

	particles.process_material = material
	particles.amount = 30
	particles.lifetime = duracion

	return particles


func crear_efecto_impacto(pos: Vector3, color: Color = Color.WHITE) -> Node3D:
	"""Crear efecto visual de impacto."""
	var root = Node3D.new()
	root.position = pos

	# Destello
	var mesh = SphereMesh.new()
	mesh.radius = 0.2
	var destello = MeshInstance3D.new()
	destello.mesh = mesh

	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission = color
	destello.material_override = mat

	root.add_child(destello)

	# Anillo expansivo
	var anillo_mesh = TorusMesh.new()
	anillo_mesh.radius = 0.5
	anillo_mesh.height = 0.1
	var anillo = MeshInstance3D.new()
	anillo.mesh = anillo_mesh

	var mat_anillo = StandardMaterial3D.new()
	mat_anillo.albedo_color = color
	mat_anillo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	anillo.material_override = mat_anillo

	root.add_child(anillo)

	return root


func crear_efecto_explosion(pos: Vector3, radio: float = 5.0) -> Node3D:
	"""Crear efecto de explosión."""
	var root = Node3D.new()
	root.position = pos

	# Esfera central
	var core = SphereMesh.new()
	core.radius = 0.3
	var core_inst = MeshInstance3D.new()
	core_inst.mesh = core

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color.ORANGE
	mat.emission = Color.ORANGE
	core_inst.material_override = mat

	root.add_child(core_inst)

	# Ondas
	for i in range(3):
		var onda_mesh = SphereMesh.new()
		onda_mesh.radius = radio / 3.0 * (i + 1)
		var onda = MeshInstance3D.new()
		onda.mesh = onda_mesh

		var mat_onda = StandardMaterial3D.new()
		mat_onda.albedo_color = Color(1.0, 0.5, 0.0)
		mat_onda.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_onda.alpha_scissor = BaseMaterial3D.ALPHA_SCISSOR_DISCARD
		onda.material_override = mat_onda

		root.add_child(onda)

	return root
