extends Node3D
## Optimización de rendering: culling, batching, LOD automático.

var camera: Camera3D
var distancia_culling: float = 100.0
var fps_target: int = 60


func _ready() -> void:
	camera = get_viewport().get_camera_3d()
	_aplicar_configuracion_optima()


func _aplicar_configuracion_optima() -> void:
	"""Aplicar configuración óptima según dispositivo."""
	var vp = get_viewport()

	# MSAA según calidad
	vp.msaa_3d = Viewport.MSAA_2X

	# Texturas
	get_tree().root.get_viewport().textures_per_second = 60

	# Sombras
	var env = get_world_3d().environment
	if env:
		env.ssgi_max_steps = 32
		env.sdfgi_cascade_count = 4


func cullar_objetos() -> void:
	"""Cullar objetos fuera de vista."""
	if not camera:
		return

	var cam_pos = camera.global_position
	var objetos = get_tree().get_nodes_in_group("culable")

	for obj in objetos:
		var distancia = cam_pos.distance_to(obj.global_position)
		obj.visible = distancia <= distancia_culling


func aplicar_lod_dinamico() -> void:
	"""Aplicar LOD dinámico según distancia."""
	if not camera:
		return

	var cam_pos = camera.global_position
	var objetos_lod = get_tree().get_nodes_in_group("lod")

	for obj in objetos_lod:
		if obj.has_method("aplicar_lod"):
			var distancia = cam_pos.distance_to(obj.global_position)
			obj.aplicar_lod(distancia)


func optimizar_batching() -> void:
	"""Optimizar batching de objetos."""
	var mesh_instances = get_tree().get_nodes_in_group("batched")

	# Agrupar por material
	var materiales: Dictionary = {}

	for mi in mesh_instances:
		if mi is MeshInstance3D:
			var mat_key = mi.material_override.resource_path if mi.material_override else "default"

			if not materiales.has(mat_key):
				materiales[mat_key] = []

			materiales[mat_key].append(mi)


func establecer_fps_max(fps: int) -> void:
	"""Limitar FPS para ahorrar batería."""
	fps_target = fps
	Engine.max_fps = fps


func get_rendimiento() -> Dictionary:
	"""Obtener métricas de rendimiento."""
	return {
		"fps": Engine.get_frames_per_second(),
		"objetos_visibles": get_tree().get_node_count(),
		"texturas_cargadas": 0,  # Aproximado
		"memoria_mb": OS.get_static_memory_usage() / (1024.0 * 1024.0)
	}


func _process(_dt: float) -> void:
	cullar_objetos()
	aplicar_lod_dinamico()
