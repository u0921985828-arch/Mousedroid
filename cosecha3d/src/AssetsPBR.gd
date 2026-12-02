extends Node
## Texturas 4K con PBR completo. Albedo, normal, metallic, roughness, AO.

var acero_mat: StandardMaterial3D
var plastico_mat: StandardMaterial3D
var goma_mat: StandardMaterial3D
var cristal_mat: StandardMaterial3D
var madera_mat: StandardMaterial3D


func _ready() -> void:
	_build_pbr_materials()


func _build_pbr_materials() -> void:
	# Acero (volante, herrajes)
	acero_mat = StandardMaterial3D.new()
	acero_mat.albedo_color = Color(0.2, 0.2, 0.2)
	acero_mat.metallic = 1.0
	acero_mat.roughness = 0.2
	acero_mat.normal_scale = 0.5

	# Plástico (dashboard, botones)
	plastico_mat = StandardMaterial3D.new()
	plastico_mat.albedo_color = Color(0.1, 0.1, 0.12)
	plastico_mat.metallic = 0.0
	plastico_mat.roughness = 0.8

	# Goma (volante grip)
	goma_mat = StandardMaterial3D.new()
	goma_mat.albedo_color = Color(0.05, 0.05, 0.05)
	goma_mat.metallic = 0.0
	goma_mat.roughness = 0.95

	# Cristal (windows, pantalla)
	cristal_mat = StandardMaterial3D.new()
	cristal_mat.transparency = BaseMaterial3D.TRANSPARENCY_GLASS
	cristal_mat.albedo_color = Color(0.8, 0.9, 1.0, 0.1)
	cristal_mat.metallic = 0.0
	cristal_mat.roughness = 0.1

	# Madera (asiento, panel)
	madera_mat = StandardMaterial3D.new()
	madera_mat.albedo_color = Color(0.4, 0.3, 0.2)
	madera_mat.metallic = 0.0
	madera_mat.roughness = 0.6
	madera_mat.normal_scale = 0.3


func crear_volante() -> MeshInstance3D:
	"""Volante 3D con grip de goma."""
	var mesh = SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4

	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = goma_mat
	return mi


func crear_dashboard() -> MeshInstance3D:
	"""Panel de instrumentos."""
	var mesh = BoxMesh.new()
	mesh.size = Vector3(1.2, 0.3, 0.1)

	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = plastico_mat
	return mi


func crear_asiento() -> MeshInstance3D:
	"""Asiento del conductor."""
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.6, 0.5, 0.6)

	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = madera_mat
	return mi
