extends Node3D
## Terreno procedural sin seams. Ruido Perlin mundo-escala.

var mesh_instance: MeshInstance3D
var noise: FastNoiseLite


func _ready() -> void:
	# Crear ruido
	noise = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.0001
	noise.fractal_type = FastNoiseLite.FRACTAL_BROWNIAN
	noise.fractal_octaves = 6

	# Crear malla
	var mesh = PlaneMesh.new()
	mesh.size = Vector2(1000, 1000)
	mesh.subdivide_width = 128
	mesh.subdivide_depth = 128

	mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = mesh

	# Material
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.5, 0.2)
	material.roughness = 0.8
	mesh_instance.material_override = material

	add_child(mesh_instance)

	# Deformar vértices
	_deformar_terreno()


func _deformar_terreno() -> void:
	"""Deformar malla con ruido."""
	var mesh = mesh_instance.mesh
	var verts = mesh.get_faces()

	for i in range(0, verts.size(), 3):
		var v = verts[i]
		var altura = noise.get_noise_3d(v.x, 0, v.z) * 50.0
		verts[i] = Vector3(v.x, altura, v.z)

		if i + 1 < verts.size():
			v = verts[i + 1]
			altura = noise.get_noise_3d(v.x, 0, v.z) * 50.0
			verts[i + 1] = Vector3(v.x, altura, v.z)

		if i + 2 < verts.size():
			v = verts[i + 2]
			altura = noise.get_noise_3d(v.x, 0, v.z) * 50.0
			verts[i + 2] = Vector3(v.x, altura, v.z)
