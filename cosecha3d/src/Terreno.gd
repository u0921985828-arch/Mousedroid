extends Node3D
## Terreno procedural sin seams. Ruido Perlin mundo-escala.

var mesh_instance: MeshInstance3D
var noise: FastNoiseLite


func _ready() -> void:
	# Crear ruido
	noise = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.0001
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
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
	var base_mesh = mesh_instance.mesh as PlaneMesh
	var surface_tool = SurfaceTool.new()
	surface_tool.create_from(base_mesh, 0)

	var verts = surface_tool.get_vertex_count()
	for i in range(verts):
		var v = surface_tool.get_vertex(i)
		var altura = noise.get_noise_3d(v.x, 0, v.z) * 50.0
		surface_tool.set_vertex(i, Vector3(v.x, altura, v.z))

	var new_mesh = surface_tool.commit()
	mesh_instance.mesh = new_mesh

	# Crear colisionador simple
	var collider = StaticBody3D.new()
	var shape = CollisionShape3D.new()
	shape.shape = mesh_instance.mesh.create_trimesh_shape()
	collider.add_child(shape)
	add_child(collider)
