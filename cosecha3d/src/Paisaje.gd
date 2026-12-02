extends Node3D
## Lo que hay mas alla de la linde de arboles: montanas al norte y al oeste,
## un valle abierto con rio y bancales al sur y al este, y los animales de
## pasto. Todo se genera una vez; nada se mueve salvo los animales.
##
## Convencion de angulos: x = R cos(a), z = R sin(a). Montanas de 135 a 315
## grados (suroeste, oeste, norte); valle de 315 a 135 (este y sur).

const Build := preload("res://src/Build.gd")
const PastoScript := preload("res://src/Pasto.gd")
const Terreno := preload("res://src/Terreno.gd")

const R_MONTE0 := 300.0
const R_MONTE1 := 470.0
const R_VALLE0 := 120.0

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var pasto: Array = []
## Lo que tarda cada pieza del fondo, en milisegundos. La sonda lo imprime: la
## fase «paisaje» era dos tercios del arranque y desde fuera no se veia cual.
var tiempos: Dictionary = {}
var _t := 0


func _ready() -> void:
	_rng.seed = 5150
	_noise.seed = 77
	_noise.frequency = 1.0
	_t = Time.get_ticks_usec()
	_build_suelo_lejano()
	_marca("suelo lejano")
	Terreno.construir(self)
	_marca("relieve y pinos")
	_build_montanas()
	_marca("montanas")
	_build_valle()
	_marca("bancales")
	_build_rio()
	_marca("rio")
	_build_colinas_valle()
	_marca("colinas")


## Cierra una pieza del fondo y la apunta en milisegundos.
func _marca(nombre: String) -> void:
	var t := Time.get_ticks_usec()
	tiempos[nombre] = (t - _t) / 1000.0
	_t = t


func _mat(rough := 1.0, sin_niebla := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Lo lejano lleva su propia bruma en el color: la niebla de la finca,
	# a 300 m, lo dejaba todo blanco y sin relieve.
	m.disable_fog = sin_niebla
	return m


func _ang(deg: float) -> float:
	return deg_to_rad(deg)


## Suelo verde enorme bajo todo, para que nunca se vea el vacio tras la pradera.
func _build_suelo_lejano() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var c := Color(0.27, 0.40, 0.19)
	var h := 900.0
	for v: Vector3 in [Vector3(-h, -0.25, -h), Vector3(h, -0.25, h), Vector3(h, -0.25, -h), Vector3(-h, -0.25, -h), Vector3(-h, -0.25, h), Vector3(h, -0.25, h)]:
		st.set_color(c)
		st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "SueloLejano"
	add_child(mi)


func _color_altura(h: float, t: float) -> Color:
	var bruma := Color(0.62, 0.74, 0.88)
	var c: Color
	if h > 104.0:
		c = Color(0.95, 0.96, 0.99)                           # nieve, solo en las cumbres
	elif h > 88.0:
		c = Color(0.95, 0.96, 0.99).lerp(Color(0.40, 0.42, 0.50), clampf((104.0 - h) / 16.0, 0.0, 1.0))
	elif h > 48.0:
		c = Color(0.40, 0.42, 0.50).lerp(Color(0.26, 0.38, 0.28), clampf((88.0 - h) / 40.0, 0.0, 1.0))
	else:
		c = Color(0.18, 0.34, 0.20).lerp(Color(0.26, 0.42, 0.26), t)
	return c.lerp(bruma, 0.30)


func _build_montanas() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var na := 150
	var nr := 9
	var a0 := _ang(135.0)
	var a1 := _ang(315.0)
	var grid: Array = []
	for i in na + 1:
		var u := float(i) / na
		var a := lerpf(a0, a1, u)
		# La cordillera se hunde en los dos extremos para fundirse con el valle.
		var borde := pow(sin(u * PI), 0.55)
		var cresta := 40.0 + 60.0 * (_noise.get_noise_2d(a * 4.0, 0.0) * 0.5 + 0.5) + 24.0 * _noise.get_noise_2d(a * 13.0, 7.0)
		var fila: Array = []
		for j in nr + 1:
			var v := float(j) / nr
			var r := lerpf(R_MONTE0, R_MONTE1, v)
			var perfil := pow(sin(clampf(v, 0.0, 1.0) * PI * 0.9 + 0.0), 1.1)
			var rug := 1.0 + 0.28 * _noise.get_noise_2d(a * 40.0, v * 9.0)
			var h := maxf(cresta * borde * perfil * rug, 0.0)
			fila.append(Vector3(cos(a) * r, h, sin(a) * r))
		grid.append(fila)
	for i in na:
		for j in nr:
			var p00: Vector3 = grid[i][j]
			var p10: Vector3 = grid[i + 1][j]
			var p01: Vector3 = grid[i][j + 1]
			var p11: Vector3 = grid[i + 1][j + 1]
			for tri: Array in [[p00, p01, p10], [p10, p01, p11]]:
				for p: Vector3 in tri:
					st.set_color(_color_altura(p.y, clampf(p.y / 40.0, 0.0, 1.0)))
					st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(1.0, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Montanas"
	add_child(mi)


## Pinos en las faldas de las montanas, un MultiMesh.
func _build_pinos() -> void:
	var cono := CylinderMesh.new()
	cono.top_radius = 0.0; cono.bottom_radius = 3.2; cono.height = 13.0; cono.radial_segments = 7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.32, 0.22)
	mat.roughness = 1.0
	mat.disable_fog = true
	cono.material = mat
	var n := 520
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cono
	mm.instance_count = n
	for i in n:
		var a := lerpf(_ang(140.0), _ang(310.0), _rng.randf())
		var r := R_MONTE0 - 8.0 + pow(_rng.randf(), 1.4) * 70.0
		var sc := _rng.randf_range(0.8, 1.9)
		var px := cos(a) * r
		var pz := sin(a) * r
		var p := Vector3(px, Terreno.altura(px, pz) + 6.0 * sc, pz)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc, sc)), p))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Pinos"
	add_child(mi)


## Bancales del valle: parches planos de cultivo en tonos verdes, dorados y
## tierra, a ambos lados del rio.
func _build_valle() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var tonos := [Color(0.55, 0.68, 0.24), Color(0.80, 0.70, 0.30), Color(0.42, 0.56, 0.22),
		Color(0.60, 0.44, 0.26), Color(0.30, 0.52, 0.28), Color(0.86, 0.78, 0.40)]
	for i in 190:
		var a := lerpf(_ang(-40.0), _ang(130.0), _rng.randf())
		var r := _rng.randf_range(R_VALLE0, 390.0)
		var c := Vector3(cos(a) * r, 0.0, sin(a) * r)
		# Fuera de donde pisan los animales y la parcela del vecino.
		if absf(c.x - (Cfg.FIELD_SIZE * 0.5 + 40.0)) < 24.0 and absf(c.z) < 34.0:
			continue
		if absf(c.x + (Cfg.FIELD_SIZE * 0.5 + 40.0)) < 24.0 and absf(c.z - 20.0) < 30.0:
			continue
		var w := _rng.randf_range(14.0, 46.0)
		var d := _rng.randf_range(14.0, 46.0)
		var yaw := _rng.randf_range(-0.4, 0.4)
		var col: Color = tonos[_rng.randi() % tonos.size()]
		var bx := Basis(Vector3.UP, yaw)
		var q := [Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(w, 0, d), Vector3(-w, 0, d)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_color(col)
			st.add_vertex(c + bx * (q[k] * 0.5) + Vector3(0, 0.03, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Bancales"
	add_child(mi)


## Rio: cinta azul que serpentea por el valle de sur a este.
func _build_rio() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var puntos: Array[Vector3] = []
	for i in 41:
		var u := float(i) / 40.0
		var a := lerpf(_ang(112.0), _ang(8.0), u)
		var r := 190.0 + u * 150.0 + sin(u * 11.0) * 22.0
		puntos.append(Vector3(cos(a) * r, 0.06, sin(a) * r))
	var azul := Color(0.20, 0.45, 0.62)
	for i in puntos.size() - 1:
		var p := puntos[i]
		var q := puntos[i + 1]
		var d := (q - p).normalized()
		var n := Vector3(-d.z, 0, d.x)
		var w0 := 4.0 + 3.0 * float(i) / puntos.size()
		var w1 := 4.0 + 3.0 * float(i + 1) / puntos.size()
		var a := p + n * w0
		var b := p - n * w0
		var c := q + n * w1
		var e := q - n * w1
		for v: Vector3 in [a, b, c, c, b, e]:
			st.set_color(azul)
			st.add_vertex(v)
	var m := _mat(0.12)
	m.metallic = 0.25
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Rio"
	add_child(mi)


## Colinas bajas y azuladas al fondo del valle: dan distancia sin cerrarlo.
func _build_colinas_valle() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var na := 90
	var nr := 4
	var a0 := _ang(-45.0)
	var a1 := _ang(135.0)
	var grid: Array = []
	for i in na + 1:
		var u := float(i) / na
		var a := lerpf(a0, a1, u)
		var borde := pow(sin(u * PI), 0.4)
		var cresta := 34.0 + 30.0 * (_noise.get_noise_2d(a * 6.0, 31.0) * 0.5 + 0.5)
		var fila: Array = []
		for j in nr + 1:
			var v := float(j) / nr
			var r := lerpf(400.0, 540.0, v)
			var h := cresta * borde * sin(v * PI)
			fila.append(Vector3(cos(a) * r, h, sin(a) * r))
		grid.append(fila)
	for i in na:
		for j in nr:
			var p00: Vector3 = grid[i][j]
			var p10: Vector3 = grid[i + 1][j]
			var p01: Vector3 = grid[i][j + 1]
			var p11: Vector3 = grid[i + 1][j + 1]
			for tri: Array in [[p00, p01, p10], [p10, p01, p11]]:
				for p: Vector3 in tri:
					st.set_color(Color(0.30, 0.46, 0.34).lerp(Color(0.50, 0.64, 0.72), clampf(p.y / 50.0, 0.0, 1.0)))
					st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(1.0, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "ColinasValle"
	add_child(mi)


## Animales de pasto: vacas al oeste, caballos al este y al norte-este,
## siempre fuera de la valla.
func poblar(jugador: Node3D, estorbos: Array = []) -> void:
	var half := Cfg.FIELD_SIZE * 0.5
	var manadas := [
		["vaca", Vector3(-(half + 34.0), 0.0, 24.0), 11.0, 4],
		["vaca", Vector3(-(half + 70.0), 0.0, -30.0), 11.0, 3],
		["caballo", Vector3(half + 38.0, 0.0, -28.0), 11.0, 3],
		["caballo", Vector3(half + 72.0, 0.0, 40.0), 10.0, 2],
	]
	var pelajes := {
		"vaca": [Color(0.96, 0.95, 0.92), Color(0.88, 0.86, 0.80), Color(0.72, 0.50, 0.32)],
		"caballo": [Color(0.46, 0.28, 0.16), Color(0.82, 0.74, 0.60), Color(0.14, 0.11, 0.10), Color(0.60, 0.40, 0.22)],
	}
	for g: Array in manadas:
		for i in int(g[3]):
			var a: Node3D = PastoScript.new()
			a.tipo = g[0]
			a.casa = g[1]
			a.radio = g[2]
			a.estorbos = estorbos
			var opts: Array = pelajes[g[0]]
			a.color = opts[(i + int(absf(g[1].z))) % opts.size()]
			add_child(a)
			pasto.append(a)
	_marca("animales de pasto")
