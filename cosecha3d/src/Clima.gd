extends Node3D
## Clima del campo: lluvia, feria y plaga se ven y se oyen en el ambiente, no
## solo en el panel. Cada evento es un sistema de particulas que sigue al
## jugador mas un tinte suave de la luz. Sin class_name (ver Build.gd).

var _jugador: Node3D
var _sol: DirectionalLight3D
var _env: Environment
var _base_sol := 1.0
var _base_amb := 0.6
var _base_niebla := Color(0.74, 0.83, 0.90)
var _base_sol_col := Color.WHITE
var _evento := ""
var _k := 0.0                      ## 0 sin evento .. 1 evento a pleno
var _lluvia: GPUParticles3D
var _confeti: GPUParticles3D
var _moscas: GPUParticles3D


## La luz de cielo raso para esta hora, sobre la que el evento pinta lo suyo.
## El clima es el unico que escribe estas cuatro: con dos manos escribiendolas
## ganaba la ultima y la otra parpadeaba.
func fijar_base(energia: float, color: Color, ambiente: float, niebla: Color) -> void:
	_base_sol = energia
	_base_sol_col = color
	_base_amb = ambiente
	_base_niebla = niebla


func iniciar(jugador: Node3D, sol: DirectionalLight3D, entorno: Environment) -> void:
	_jugador = jugador
	_sol = sol
	_env = entorno
	# La base la refresca Sol en cada vuelta con fijar_base(): cachearla aqui
	# dejaba el clima escribiendo la luz de la hora de arranque encima del sol en
	# movimiento, que es borrarle el recorrido.
	fijar_base(sol.light_energy, sol.light_color,
		entorno.ambient_light_energy, entorno.fog_light_color)
	_lluvia = _crear_lluvia()
	_confeti = _crear_confeti()
	_moscas = _crear_moscas()
	for p in [_lluvia, _confeti, _moscas]:
		p.emitting = false
		add_child(p)


func poner(nombre: String) -> void:
	if nombre == _evento:
		return
	_evento = nombre
	_lluvia.emitting = nombre == "lluvia"
	_confeti.emitting = nombre == "feria"
	_moscas.emitting = nombre == "plaga"


func _crear_lluvia() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Lluvia"
	p.amount = 4200
	p.lifetime = 0.85
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(24, 0.5, 24)
	m.direction = Vector3(0.08, -1, 0.0)
	m.spread = 2.0
	m.initial_velocity_min = 24.0
	m.initial_velocity_max = 30.0
	m.gravity = Vector3(0, -Cfg.GRAVEDAD, 0)
	p.process_material = m
	var gota := BoxMesh.new()
	gota.size = Vector3(0.022, 0.75, 0.022)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.92, 1.0, 0.62)
	gota.material = mat
	p.draw_pass_1 = gota
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _crear_confeti() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Confeti"
	p.amount = 900
	p.lifetime = 5.5
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(22, 0.5, 22)
	m.direction = Vector3(0, -1, 0)
	m.spread = 25.0
	m.initial_velocity_min = 0.4
	m.initial_velocity_max = 1.4
	m.gravity = Vector3(0.4, -1.3, 0.2)       # el papel flota: rozamiento del aire
	m.angular_velocity_min = -240.0
	m.angular_velocity_max = 240.0
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.4
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.82, 0.2), Color(0.95, 0.3, 0.3), Color(0.3, 0.6, 1.0), Color(0.4, 0.85, 0.4), Color(1.0, 0.55, 0.15), Color(0.8, 0.45, 0.95)])
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_initial_ramp = gt
	p.process_material = m
	var papel := QuadMesh.new()
	papel.size = Vector2(0.20, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	papel.material = mat
	p.draw_pass_1 = papel
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _crear_moscas() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Moscas"
	p.amount = 420
	p.lifetime = 3.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 15, 60))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(16, 1.2, 16)
	m.direction = Vector3(0, 0, 0)
	m.spread = 180.0
	m.initial_velocity_min = 0.6
	m.initial_velocity_max = 2.2
	m.gravity = Vector3.ZERO
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 3.0
	m.turbulence_noise_scale = 3.5
	p.process_material = m
	var s := SphereMesh.new()
	s.radius = 0.034
	s.height = 0.068
	s.radial_segments = 6
	s.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.05)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.material = mat
	p.draw_pass_1 = s
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _process(dt: float) -> void:
	if _jugador == null:
		return
	# Los sistemas viven alrededor del jugador (a la altura del suelo, la lluvia
	# nace 16 m mas arriba).
	var base := _jugador.global_position
	_lluvia.global_position = base + Vector3(0, 16.0, 0)
	_confeti.global_position = base + Vector3(0, 9.0, 0)
	_moscas.global_position = base + Vector3(0, 1.4, 0)
	_k = move_toward(_k, 0.0 if _evento == "" else 1.0, dt * 0.9)
	var k := _k
	var sol_k := 1.0
	var amb_k := 1.0
	var niebla := _base_niebla
	var col := _base_sol_col
	match _evento:
		"lluvia":
			sol_k = 0.32; amb_k = 0.78
			niebla = Color(0.55, 0.60, 0.66)
			col = Color(0.78, 0.84, 0.95)
		"feria":
			sol_k = 1.08
			col = Color(1.0, 0.92, 0.78)
		"plaga":
			sol_k = 0.72; amb_k = 0.9
			niebla = Color(0.66, 0.68, 0.52)
			col = Color(0.92, 0.90, 0.72)
	_sol.light_energy = lerpf(_base_sol, _base_sol * sol_k, k)
	_sol.light_color = _base_sol_col.lerp(col, k)
	_env.ambient_light_energy = lerpf(_base_amb, _base_amb * amb_k, k)
	_env.fog_light_color = _base_niebla.lerp(niebla, k)
