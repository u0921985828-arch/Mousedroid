extends Node
## Gestor de assets. Integra modelos y texturas de librerías libres.

var cache_dir: String = "user://assets"
var modelos_cache: Dictionary = {}


func _ready() -> void:
	if not DirAccess.dir_exists_absolute(cache_dir):
		DirAccess.make_dir_absolute(cache_dir)


func cargar_modelo_local(path: String) -> Node3D:
	"""Cargar modelo desde cache local."""
	if ResourceLoader.exists(path):
		var scene = load(path)
		if scene:
			return scene.instantiate()
	return null


func crear_tractor_basico() -> Node3D:
	"""Crear tractor procedural simple."""
	var root = Node3D.new()
	root.name = "Tractor"

	# Cabina (caja)
	var cabina_mesh = BoxMesh.new()
	cabina_mesh.size = Vector3(2, 2, 3)
	var cabina = MeshInstance3D.new()
	cabina.mesh = cabina_mesh
	cabina.position = Vector3(0, 1.5, 0)
	var mat_cabina = StandardMaterial3D.new()
	mat_cabina.albedo_color = Color.RED
	cabina.material_override = mat_cabina
	root.add_child(cabina)

	# Ruedas (cilindros)
	for i in range(4):
		var rueda = _crear_rueda()
		if i < 2:
			rueda.position = Vector3(-1.2, 0.8, -1.5 + i * 3)
		else:
			rueda.position = Vector3(1.2, 0.8, -1.5 + (i-2) * 3)
		root.add_child(rueda)

	# Chassis (plataforma)
	var chassis_mesh = BoxMesh.new()
	chassis_mesh.size = Vector3(2.5, 0.5, 3.5)
	var chassis = MeshInstance3D.new()
	chassis.mesh = chassis_mesh
	chassis.position = Vector3(0, 0.3, 0)
	var mat_chassis = StandardMaterial3D.new()
	mat_chassis.albedo_color = Color(0.1, 0.1, 0.1)
	chassis.material_override = mat_chassis
	root.add_child(chassis)

	return root


func _crear_rueda() -> MeshInstance3D:
	"""Crear rueda cilíndrica."""
	var mesh = CylinderMesh.new()
	mesh.radius = 0.8
	mesh.height = 0.4

	var rueda = MeshInstance3D.new()
	rueda.mesh = mesh
	rueda.rotation.z = PI / 2

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.05)
	rueda.material_override = mat

	return rueda


func crear_cultivo(tipo: String = "maiz") -> Node3D:
	"""Crear cultivo procedural."""
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.3, 0.8, 0.3)

	var cultivo = MeshInstance3D.new()
	cultivo.mesh = mesh

	var color = Color.GREEN
	if tipo == "trigo":
		color = Color(1.0, 0.8, 0.0)
	elif tipo == "zanahoria":
		color = Color(1.0, 0.5, 0.0)

	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	cultivo.material_override = mat

	return cultivo
