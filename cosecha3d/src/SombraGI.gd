extends Node3D
## Iluminación global y sombras dinámicas. Tiempo real con cascadas suaves.

const Sol := preload("res://src/Sol.gd")

var sun: DirectionalLight3D
var env: Environment
var probe_interior: LightmapProbe
var probe_exterior: LightmapProbe


func _ready() -> void:
	_setup_sun()
	_setup_gi()
	_setup_probes()


func _setup_sun() -> void:
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 100.0
	sun.directional_shadow_fade_start = 0.75
	sun.shadow_blur = 2.0
	sun.shadow_bias = 0.01
	sun.shadow_normal_bias = 1.0
	sun.energy_multiplier = 1.5
	add_child(sun)


func _setup_gi() -> void:
	env = Environment.new()
	env.ambient_light_source = Environment.AMBIENT_LIGHT_DISABLED
	env.ambient_light_energy = 0.3

	# SSGI: Screen-space global illumination
	env.ssgi_enabled = true
	env.ssgi_max_steps = 64
	env.ssgi_ray_count = 4

	# SDFGI: Signed distance field global illumination (tiempo real)
	env.sdfgi_enabled = true
	env.sdfgi_max_distance = 100.0
	env.sdfgi_cascade_count = 8
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true

	# Reflexiones
	env.reflection_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_reflection_source = Environment.AMBIENT_LIGHT_REFLECTION_SOURCE_DISABLED

	var world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _setup_probes() -> void:
	# Probe interior (cabina)
	probe_interior = LightmapProbe.new()
	probe_interior.position = Vector3(0, 1.5, 0)
	add_child(probe_interior)

	# Probe exterior (campo)
	probe_exterior = LightmapProbe.new()
	probe_exterior.position = Vector3(0, 10.0, 0)
	add_child(probe_exterior)


func actualizar_luz_hora(hora: float) -> void:
	"""Actualizar sol según hora del día."""
	if not sun:
		return

	var elevacion := Sol.elevacion(hora)
	var azimuth := Sol.azimuth(hora)

	sun.rotation.x = -deg_to_rad(elevacion)
	sun.rotation.y = deg_to_rad(azimuth)

	# Color dinámico
	var color := Sol.color(hora)
	var energia := Sol.energia(hora)

	sun.light_color = color
	sun.energy_multiplier = energia


func _process(dt: float) -> void:
	# Actualización en tiempo real de sombras
	sun.shadow_atlas_size = 16384
