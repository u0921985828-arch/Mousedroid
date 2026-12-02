extends RefCounted
## Relieve del terreno fuera de la finca: lomas que suben hacia el oeste y el
## norte y un cerro que se puede subir andando. Dentro de la valla y en el
## patio el suelo es llano (el campo, las maquinas y la sonda cuentan con ello).
## Una sola funcion, `altura(x, z)`, la usan la malla, el collider, los
## animales y los pinos: lo que se ve es lo que se pisa.

const CERRO := Vector2(-250.0, 62.0)     ## centro del cerro grande
const CERRO_ALTO := 60.0
const CERRO_SIGMA := 100.0
const ARRANQUE := 34.0                   ## el relieve empieza pasado el cinturon de matas
const RAMPA := 110.0

static var _ruido: FastNoiseLite


static func _n() -> FastNoiseLite:
	if _ruido == null:
		_ruido = FastNoiseLite.new()
		_ruido.seed = 4242
		_ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_ruido.frequency = 0.0034
		_ruido.fractal_octaves = 3
	return _ruido


## Distancia al nucleo llano: la finca con su valla y el patio al sur.
static func _dist_nucleo(x: float, z: float) -> float:
	var half := Cfg.FIELD_SIZE * 0.5 + 6.0
	var x0 := -half
	var x1 := half
	var z0 := Cfg.YARD_Z1 - 8.0
	var z1 := half
	var dx := maxf(maxf(x0 - x, x - x1), 0.0)
	var dz := maxf(maxf(z0 - z, z - z1), 0.0)
	return Vector2(dx, dz).length()


## Peso por direccion: el oeste y el norte suben; el este y el sur (donde
## corre el rio) se quedan llanos. Angulos como en Paisaje.
static func _peso_dir(x: float, z: float) -> float:
	var a := rad_to_deg(atan2(z, x))
	if a < 0.0:
		a += 360.0
	return smoothstep(110.0, 150.0, a) * (1.0 - smoothstep(300.0, 335.0, a))


static func altura(x: float, z: float) -> float:
	var d := _dist_nucleo(x, z)
	var h := 0.0
	var w := _peso_dir(x, z)
	if d > ARRANQUE and w > 0.0:
		var rampa := smoothstep(ARRANQUE, ARRANQUE + RAMPA, d)
		var lejos := 1.0 - smoothstep(240.0, 320.0, Vector2(x, z).length())
		var n := _n().get_noise_2d(x, z) * 0.5 + 0.5
		h += w * rampa * lejos * (3.0 + 10.0 * pow(n, 1.4))
	# El cerro: gaussiana ancha, pendientes de unos 33 grados como mucho.
	var dc := Vector2(x, z).distance_to(CERRO)
	var g := exp(-pow(dc / CERRO_SIGMA, 2.0))
	h += CERRO_ALTO * g * smoothstep(0.0, 110.0, d)
	return h


## Color por altura: pradera, ladera y roca en lo alto.
static func color(h: float, pendiente: float, dist := 0.0) -> Color:
	var pasto := Color(0.30, 0.47, 0.22)
	var seco := Color(0.36, 0.52, 0.27)
	var roca := Color(0.47, 0.44, 0.40)
	var c := pasto.lerp(seco, clampf(h / 30.0, 0.0, 1.0))
	c = c.lerp(roca, clampf((h - 36.0) / 22.0, 0.0, 1.0))
	c = c.lerp(roca, clampf((pendiente - 0.55) * 1.6, 0.0, 0.75))
	# Bruma horneada con la distancia: la niebla global lo dejaba todo gris.
	return c.lerp(Color(0.62, 0.74, 0.88), clampf((dist - 60.0) / 520.0, 0.0, 0.40))


## Malla y collider del relieve. Se salta lo que es llano: ahi ya hay suelo.
static func construir(padre: Node3D) -> void:
	const L := 420.0
	const PASO := 6.0
	var n := int(2.0 * L / PASO) + 1
	var alt := PackedFloat32Array()
	alt.resize(n * n)
	for j in n:
		for i in n:
			alt[j * n + i] = altura(-L + i * PASO, -L + j * PASO)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n - 1:
		for i in n - 1:
			var h00 := alt[j * n + i]
			var h10 := alt[j * n + i + 1]
			var h01 := alt[(j + 1) * n + i]
			var h11 := alt[(j + 1) * n + i + 1]
			if maxf(maxf(h00, h10), maxf(h01, h11)) < 0.03:
				continue
			var x0 := -L + i * PASO
			var z0 := -L + j * PASO
			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x0 + PASO, h10, z0)
			var p01 := Vector3(x0, h01, z0 + PASO)
			var p11 := Vector3(x0 + PASO, h11, z0 + PASO)
			for tri: Array in [[p00, p01, p10], [p10, p01, p11]]:
				for p: Vector3 in tri:
					var pend := absf(altura(p.x + 2.0, p.z) - altura(p.x - 2.0, p.z)) / 4.0 + absf(altura(p.x, p.z + 2.0) - altura(p.x, p.z - 2.0)) / 4.0
					st.set_color(color(p.y, pend, Vector2(p.x, p.z).length()))
					st.add_vertex(p)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.name = "Relieve"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)

	var forma := HeightMapShape3D.new()
	forma.map_width = n
	forma.map_depth = n
	forma.map_data = alt
	var col := CollisionShape3D.new()
	col.shape = forma
	col.scale = Vector3(PASO, 1.0, PASO)
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "RelieveColision"
	cuerpo.add_child(col)
	padre.add_child(cuerpo)
