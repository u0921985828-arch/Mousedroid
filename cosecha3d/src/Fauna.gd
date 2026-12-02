extends Node3D
class_name Fauna
## Vida del campo, todo procedural: pajaros que dan vueltas alto, insectos sobre
## el cultivo, polen que flota y hojas que caen. La cantidad la marca el
## escalon de calidad al arrancar; no se rehace al cambiarlo.

const RADIO_CIELO := 0.0
var _birds: Array = []
var _t := 0.0


func _ready() -> void:
	var k: float = [0.35, 0.55, 0.75, 1.0, 1.0][Quality.tier]
	_build_birds(maxi(2, roundi(7.0 * k)))
	_build_swarm(k)
	_build_pollen(k)
	_build_leaves(k)


# ---------------------------------------------------------------- pajaros ---

func _build_birds(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4217
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.14, 0.13, 0.12)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wing_r := _wing_mesh(1.0, mat)
	var wing_l := _wing_mesh(-1.0, mat)
	for i in n:
		var b := Node3D.new()
		add_child(b)
		var wr := MeshInstance3D.new()
		wr.mesh = wing_r
		var wl := MeshInstance3D.new()
		wl.mesh = wing_l
		var pr := Node3D.new(); pr.add_child(wr); b.add_child(pr)
		var pl := Node3D.new(); pl.add_child(wl); b.add_child(pl)
		_birds.append({
			"node": b, "pr": pr, "pl": pl,
			"ang": rng.randf_range(0.0, TAU),
			"rad": rng.randf_range(34.0, 70.0),
			"h": rng.randf_range(16.0, 28.0),
			"speed": rng.randf_range(0.045, 0.095) * (1.0 if i % 2 == 0 else -1.0),
			"phase": rng.randf_range(0.0, TAU),
			"flap": rng.randf_range(0.0, TAU),
		})


## Ala plana con forma de triangulo, pivote en el cuerpo. `s` la espeja.
func _wing_mesh(s: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	st.add_vertex(Vector3(0.0, 0.0, 0.0))
	st.add_vertex(Vector3(0.46 * s, 0.0, -0.10))
	st.add_vertex(Vector3(0.30 * s, 0.0, 0.07))
	return st.commit()


func _process(dt: float) -> void:
	_t += dt
	for b in _birds:
		b["ang"] += b["speed"] * dt
		var a: float = b["ang"]
		var pos := Vector3(cos(a) * b["rad"], b["h"] + sin(_t * 0.6 + b["phase"]) * 0.9, sin(a) * b["rad"])
		var dir := Vector3(-sin(a) * signf(b["speed"]), 0.0, cos(a) * signf(b["speed"]))
		(b["node"] as Node3D).transform = Transform3D(Basis.looking_at(dir, Vector3.UP), pos)
		# Aleteo: amplitud fija, un poco mas rapido al subir, como un pajaro real.
		b["flap"] += dt * 6.5
		var th := sin(b["flap"]) * 0.55 + 0.10
		(b["pr"] as Node3D).rotation.z = th
		(b["pl"] as Node3D).rotation.z = -th


# --------------------------------------------------------------- insectos ---

## Enjambre bajo sobre el cultivo: muy poco visible de lejos, da vida al suelo.
func _build_swarm(k: float) -> void:
	var bug_mat := StandardMaterial3D.new()
	bug_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bug_mat.albedo_color = Color(0.10, 0.09, 0.07)
	var bq := SphereMesh.new()
	bq.radius = 0.02; bq.height = 0.04; bq.radial_segments = 6; bq.rings = 3
	bq.material = bug_mat
	var p := CPUParticles3D.new()
	p.name = "EnjambreCampo"
	p.mesh = bq
	p.amount = roundi(90.0 * k)
	p.lifetime = 4.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(58, 0.7, 58)
	p.position = Vector3(0, 0.8, 0)
	p.direction = Vector3(1, 0.15, 0)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.damping_min = 1.0
	p.damping_max = 2.0
	add_child(p)


# ------------------------------------------------------------------ polen ---

func _build_pollen(k: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.9, 0.55, 0.55)
	m.albedo_texture = Assets.mota_tex()   # redondo, no cuadrado
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.6
	m.distance_fade_max_distance = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	q.material = m
	var p := CPUParticles3D.new()
	p.name = "Polen"
	p.mesh = q
	p.amount = roundi(140.0 * k)
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(60, 3.0, 60)
	p.position = Vector3(0, 2.5, 0)
	p.direction = Vector3(1, 0.1, 0.3)
	p.spread = 40.0
	p.gravity = Vector3(0.02, 0.01, 0.0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	add_child(p)


# ------------------------------------------------------------------ hojas ---

func _build_leaves(k: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.56, 0.72, 0.30)
	# Pegada a la camara, una hoja tapaba media pantalla: se disuelve antes.
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 0.8
	m.distance_fade_max_distance = 1.8
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.09)
	q.material = m
	var p := CPUParticles3D.new()
	p.name = "Hojas"
	p.mesh = q
	p.amount = roundi(18.0 * k)
	p.lifetime = 11.0
	p.preprocess = 11.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(50, 0.5, 50)
	p.position = Vector3(0, 10.0, 0)
	p.direction = Vector3(0, -1, 0)
	p.spread = 25.0
	p.gravity = Vector3(0.0, -0.35, 0.0)
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.3
	p.angular_velocity_min = 90.0
	p.angular_velocity_max = 240.0
	p.damping_min = 0.6
	p.damping_max = 1.2
	add_child(p)
