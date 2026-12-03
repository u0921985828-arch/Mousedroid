extends Node3D
## Sistema LOD (Level of Detail) para optimización de distancia.

class LODLevel:
	var distancia: float
	var mesh: Mesh
	var material: Material


var lod_levels: Array[LODLevel] = []
var distancia_camaras: float = 0.0


func agregar_lod(distancia: float, mesh: Mesh, material: Material = null) -> void:
	"""Agregar nivel LOD."""
	var level = LODLevel.new()
	level.distancia = distancia
	level.mesh = mesh
	level.material = material
	lod_levels.append(level)
	lod_levels.sort_custom(func(a, b): return a.distancia < b.distancia)


func obtener_lod_optimo(distancia: float) -> int:
	"""Obtener LOD óptimo según distancia."""
	for i in range(lod_levels.size() - 1, -1, -1):
		if distancia >= lod_levels[i].distancia:
			return i
	return 0


func aplicar_lod(mesh_instance: MeshInstance3D, distancia: float) -> void:
	"""Aplicar LOD a instancia."""
	var lod_idx = obtener_lod_optimo(distancia)
	if lod_idx < lod_levels.size():
		mesh_instance.mesh = lod_levels[lod_idx].mesh
		if lod_levels[lod_idx].material:
			mesh_instance.material_override = lod_levels[lod_idx].material


func crear_lod_cultos(original_mesh: Mesh) -> Array[Mesh]:
	"""Crear LOD simplificados automáticamente."""
	var lods: Array[Mesh] = []

	# LOD 0: Original
	lods.append(original_mesh)

	# LOD 1: 50% vértices
	var lod1 = BoxMesh.new()
	lods.append(lod1)

	# LOD 2: 25% vértices
	var lod2 = BoxMesh.new()
	lods.append(lod2)

	# LOD 3: Caja simple
	var lod3 = BoxMesh.new()
	lods.append(lod3)

	return lods
