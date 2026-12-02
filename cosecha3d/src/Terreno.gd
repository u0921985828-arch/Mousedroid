extends RefCounted
## Relieve del terreno fuera de la finca: lomas que suben hacia el oeste y el
## norte y un cerro que se puede subir andando. Dentro de la valla y en el
## patio el suelo es llano (el campo, las maquinas y la sonda cuentan con ello).
## Una sola funcion, `altura(x, z)`, la usan la malla, el collider, los
## animales y los pinos: lo que se ve es lo que se pisa.

const CERRO := Vector2(-262.0, 62.0)     ## centro del cerro grande
const CERRO_ALTO := 52.0
const CERRO_SIGMA := 120.0
const ARRANQUE := 34.0                   ## el relieve empieza pasado el cinturon de matas
const RAMPA := 110.0

static var _ruido: FastNoiseLite
static var _fino: FastNoiseLite


static func _n() -> FastNoiseLite:
	if _ruido == null:
		_ruido = FastNoiseLite.new()
		_ruido.seed = 4242
		_ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_ruido.frequency = 0.00013       ## escala mundial: sin seams visibles
		_ruido.fractal_octaves = 3
	return _ruido


static func _f() -> FastNoiseLite:
	if _fino == null:
		_fino = FastNoiseLite.new()
		_fino.seed = 91
		_fino.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_fino.frequency = 0.00061        ## escala mundial: detalle sin seams
		_fino.fractal_octaves = 2
	return _fino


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
		h += w * rampa * lejos * (3.0 + 8.0 * pow(n, 1.4))
		# Detalle: lomitas y hondonadas pequenas, para que no sea una sabana lisa.
		h += w * smoothstep(0.0, 60.0, d) * lejos * 1.8 * _f().get_noise_2d(x, z)
	# El cerro: gaussiana ancha, pendientes de unos 33 grados como mucho.
	var dc := Vector2(x, z).distance_to(CERRO)
	var g := exp(-pow(dc / CERRO_SIGMA, 2.0))
	h += CERRO_ALTO * g * smoothstep(0.0, 140.0, d)
	return h


## Color por altura: pradera, ladera y roca en lo alto.
static func color(h: float, pendiente: float, dist := 0.0, px := 0.0, pz := 0.0) -> Color:
	var pasto := Color(0.30, 0.47, 0.22)
	var seco := Color(0.36, 0.52, 0.27)
	var roca := Color(0.47, 0.44, 0.40)
	var c := pasto.lerp(seco, clampf(h / 30.0, 0.0, 1.0))
	# Manchas de pasto mas vivo o mas seco, para que la ladera no sea de un color.
	var man := _f().get_noise_2d(px * 2.3 + 17.0, pz * 2.3 - 9.0)
	c = c.lerp(Color(0.24, 0.45, 0.20), clampf(man * 1.6, 0.0, 0.55))
	c = c.lerp(Color(0.52, 0.50, 0.28), clampf(-man * 1.4, 0.0, 0.45))
	c = c.lerp(roca, clampf((h - 36.0) / 22.0, 0.0, 1.0))
	c = c.lerp(roca, clampf((pendiente - 0.55) * 1.6, 0.0, 0.75))
	# Bruma horneada con la distancia: la niebla global lo dejaba todo gris.
	return c.lerp(Color(0.62, 0.74, 0.88), clampf((dist - 60.0) / 520.0, 0.0, 0.40))


## Malla y collider del relieve. Se salta lo que es llano: ahi ya hay suelo.
static func construir(padre: Node3D) -> void:
	const L := 420.0
	const PASO := 4.0
	var n := int(2.0 * L / PASO) + 1
	var alt := PackedFloat32Array()
	alt.resize(n * n)
	for j in n:
		for i in n:
			alt[j * n + i] = altura(-L + i * PASO, -L + j * PASO)
	# El color de cada nudo de la rejilla, una sola vez. Estaba dentro del
	# bucle de quads y por vertice, con cuatro llamadas a `altura` para la
	# pendiente: 417 600 muestras de ruido para 17 400 quads, y un nudo se
	# recalculaba hasta seis veces. Era el 70 % del arranque (863 ms de 1 227).
	# La pendiente sale de la propia rejilla por diferencias centradas: el
	# original muestreaba a 2 m y aqui el vano es el paso, 4 m, asi que queda
	# algo mas suave y el tono apenas se mueve.
	var colores := PackedColorArray()
	colores.resize(n * n)
	for j in n:
		for i in n:
			var im := maxi(i - 1, 0)
			var ip := mini(i + 1, n - 1)
			var jm := maxi(j - 1, 0)
			var jp := mini(j + 1, n - 1)
			var dx := absf(alt[j * n + ip] - alt[j * n + im]) / float((ip - im) * PASO)
			var dz := absf(alt[jp * n + i] - alt[jm * n + i]) / float((jp - jm) * PASO)
			var x := -L + i * PASO
			var z := -L + j * PASO
			colores[j * n + i] = color(alt[j * n + i], dx + dz, Vector2(x, z).length(), x, z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n - 1:
		for i in n - 1:
			var k00 := j * n + i
			var k10 := k00 + 1
			var k01 := k00 + n
			var k11 := k01 + 1
			var h00 := alt[k00]
			var h10 := alt[k10]
			var h01 := alt[k01]
			var h11 := alt[k11]
			if maxf(maxf(h00, h10), maxf(h01, h11)) < 0.03:
				continue
			var x0 := -L + i * PASO
			var z0 := -L + j * PASO
			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x0 + PASO, h10, z0)
			var p01 := Vector3(x0, h01, z0 + PASO)
			var p11 := Vector3(x0 + PASO, h11, z0 + PASO)
			for tri: Array in [[p00, k00], [p01, k01], [p10, k10], [p10, k10], [p01, k01], [p11, k11]]:
				st.set_color(colores[tri[1]])
				st.add_vertex(tri[0])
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

	_arboles(padre)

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


## Pino de dos pisos y tronco, una sola malla para el MultiMesh.
static func _pino() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var piezas := [
		[0.18, 0.22, 1.6, 0.8, Color(0.34, 0.24, 0.16)],      # tronco: r arriba, r abajo, alto, y
		[0.0, 1.35, 2.6, 2.4, Color(0.14, 0.34, 0.20)],
		[0.0, 1.05, 2.3, 3.8, Color(0.17, 0.39, 0.23)],
		[0.0, 0.72, 2.0, 5.0, Color(0.20, 0.43, 0.26)],
	]
	for q in piezas:
		var cil := CylinderMesh.new()
		cil.top_radius = q[0]
		cil.bottom_radius = q[1]
		cil.height = q[2]
		# Cinco caras y sin tapas. Son 1400 pinos de fondo a 147 triangulos
		# cada uno —205 800, el grupo mas gordo del cuadro, por delante del
		# campo entero— y a esa distancia ni la septima cara ni la tapa de
		# arriba, que ademas queda dentro del piso siguiente, se ven.
		cil.radial_segments = 5
		# rings = 0: un solo anillo de caras. Con 1 eran el doble de lados
		# partidos a media altura, que en un cono liso no se distinguen.
		cil.rings = 0
		cil.cap_top = false
		# La tapa de abajo solo en el piso mas bajo: en ladera se mira el pino
		# desde debajo y sin ella se le ve el hueco.
		cil.cap_bottom = q[3] < 2.5
		var arr := cil.get_mesh_arrays()
		var col: Color = q[4]
		var cols := PackedColorArray()
		cols.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		cols.fill(col)
		arr[Mesh.ARRAY_COLOR] = cols
		var tmp := ArrayMesh.new()
		tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		st.append_from(tmp, 0, Transform3D(Basis(), Vector3(0, q[3], 0)))
	return st.commit()


## Pinos y alguna mata de roca sueltos por las laderas: solo donde hay relieve,
## sin pisar el cinturon de la finca ni lo muy alto o muy empinado.
static func _arboles(padre: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 321
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _pino()
	var pos: Array = []
	var intentos := 0
	while pos.size() < 1400 and intentos < 40000:
		intentos += 1
		var x := rng.randf_range(-330.0, 330.0)
		var z := rng.randf_range(-330.0, 330.0)
		# Las tres cribas van de la mas barata a la mas cara, y cada una tira
		# la mitad de los candidatos. Estaban al contrario: primero la altura,
		# luego la pendiente (cuatro muestras de ruido mas) y al final el
		# bosquete, asi que los 40 000 intentos pagaban cinco octavas de ruido
		# cada uno. Era la fase mas larga del arranque, 708 ms de 1 066.
		if _dist_nucleo(x, z) < ARRANQUE + 6.0:
			continue
		# Agrupados en bosquetes: el ruido decide donde hay arboleda.
		if _f().get_noise_2d(x * 0.8 + 50.0, z * 0.8) < -0.05:
			continue
		var h := altura(x, z)
		if h < 3.0 or h > 44.0:
			continue
		var pend := absf(altura(x + 2.0, z) - altura(x - 2.0, z)) / 4.0 + absf(altura(x, z + 2.0) - altura(x, z - 2.0)) / 4.0
		if pend > 0.75:
			continue
		pos.append(Vector3(x, h, z))
	mm.instance_count = pos.size()
	for i in pos.size():
		var sc := rng.randf_range(0.8, 1.7)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.25), sc))
		mm.set_instance_transform(i, Transform3D(b, pos[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.name = "PinosRelieve"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)
