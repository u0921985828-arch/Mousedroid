extends RefCounted
## Mallas de los cultivos que no son raiz: patata, tomate y pepino. Mismo
## contrato que la zanahoria de Assets: una malla en pie (la planta con lo que
## se ve de ella) y una suelta (lo cosechado, para pilas, palots y vuelos).
## Todo sale de los datos de Cfg.CULTIVOS; nada de aqui conoce un nombre.

const SEG := 8


static func construir(c: Dictionary, en_pie: bool) -> ArrayMesh:
	var fruto := SurfaceTool.new()
	fruto.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hojas := SurfaceTool.new()
	hojas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a: Color = c["color"]
	var b: Color = c["color_oscuro"]
	var h: Color = c["hoja"]
	match String(c["forma"]):
		"tuberculo":
			if en_pie:
				_elipsoide(fruto, Vector3(0, 0.040, 0), Vector3(0.080, 0.056, 0.066), a, b, 0.10, 3)
				_mata(hojas, h, 9, 0.19, 0.060, 0.20)
			else:
				_elipsoide(fruto, Vector3(0, 0.055, 0), Vector3(0.090, 0.060, 0.072), a, b, 0.10, 3)
				_elipsoide(fruto, Vector3(0.070, 0.040, 0.030), Vector3(0.050, 0.040, 0.046), a, b, 0.12, 5)
		"fruto":
			if en_pie:
				_mata(hojas, h, 8, 0.20, 0.052, 0.26)
				for k in 3:
					var ang := TAU * k / 3.0 + 0.5
					var p := Vector3(cos(ang) * 0.120, 0.060 + 0.030 * k, sin(ang) * 0.120)
					_elipsoide(fruto, p, Vector3(0.052, 0.047, 0.052), a, b, 0.02, k)
					_caliz(hojas, p + Vector3(0, 0.044, 0), h)
			else:
				_elipsoide(fruto, Vector3(0, 0.050, 0), Vector3(0.052, 0.046, 0.052), a, b, 0.02, 1)
				_caliz(hojas, Vector3(0, 0.092, 0), h)
		_:
			if en_pie:
				_mata(hojas, h, 6, 0.21, 0.090, 0.20)
				_elipsoide(fruto, Vector3(0.020, 0.032, 0.050), Vector3(0.130, 0.030, 0.030), a, b, 0.01, 2, 1.1)
			else:
				_elipsoide(fruto, Vector3(0, 0.032, 0), Vector3(0.140, 0.034, 0.034), a, b, 0.01, 2, 1.1)
	fruto.generate_normals()
	fruto.generate_tangents()
	var mesh := fruto.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.38 if String(c["forma"]) != "tuberculo" else 0.8
	mat.normal_enabled = true
	mat.normal_texture = Assets._normal_tex(0.35, 7, 1.8, 256)
	mat.normal_scale = 0.4
	Assets.acabado(mat)
	mesh.surface_set_material(0, mat)
	if en_pie or String(c["forma"]) == "fruto":
		hojas.generate_normals()
		hojas.commit(mesh)
		var lm := StandardMaterial3D.new()
		lm.vertex_color_use_as_albedo = true
		lm.roughness = 0.9
		lm.metallic_specular = 0.08
		lm.cull_mode = BaseMaterial3D.CULL_DISABLED
		Assets.acabado(lm)
		mesh.surface_set_material(mesh.get_surface_count() - 1, lm)
	return mesh


static func _tri(st: SurfaceTool, p: Vector3, q: Vector3, r: Vector3, col: Color) -> void:
	for v: Vector3 in [p, q, r]:
		st.set_color(col)
		st.set_uv(Vector2(0, 0))
		st.add_vertex(v)


## Elipsoide con color que va de `a` (arriba) a `b` (abajo), rugoso a voluntad
## y curvado a lo largo de X (los pepinos nunca son rectos).
static func _elipsoide(st: SurfaceTool, c: Vector3, r: Vector3, a: Color, b: Color, rug: float, semilla: int, curva := 0.0) -> void:
	var rings := 5
	var pts: Array = []
	for i in rings + 1:
		var phi := PI * float(i) / rings
		var fila: Array = []
		for s in SEG:
			var th := TAU * float(s) / SEG
			var k := 1.0 + rug * sin(th * 3.0 + phi * 5.0 + semilla * 1.7)
			var v := Vector3(cos(th) * sin(phi) * r.x * k, cos(phi) * r.y * k, sin(th) * sin(phi) * r.z * k)
			v.y += curva * v.x * v.x * 4.0
			fila.append(c + v)
		pts.append(fila)
	for i in rings:
		for s in SEG:
			var s2 := (s + 1) % SEG
			var p00: Vector3 = pts[i][s]
			var p01: Vector3 = pts[i][s2]
			var p10: Vector3 = pts[i + 1][s]
			var p11: Vector3 = pts[i + 1][s2]
			var t := float(i) / rings
			var col := a.lerp(b, t)
			_tri(st, p00, p10, p11, col)
			_tri(st, p00, p11, p01, col)


## Mata de hojas anchas que se abren en abanico y se arquean.
static func _mata(st: SurfaceTool, col: Color, n: int, largo: float, ancho: float, alzado: float) -> void:
	for i in n:
		var ang := TAU * i / n + 0.35
		var dir := Vector3(cos(ang), 0, sin(ang))
		var lado := Vector3(-dir.z, 0, dir.x)
		var cl := col.lerp(col.darkened(0.25), float(i % 3) / 2.0)
		var base := Vector3(0, 0.06, 0)
		var mid := base + dir * largo * 0.50 + Vector3(0, alzado, 0)
		var punta := base + dir * largo + Vector3(0, alzado * 0.55, 0)
		var ml := mid + lado * ancho
		var mr := mid - lado * ancho
		_tri(st, base, ml, mr, cl.darkened(0.15))
		_tri(st, ml, punta, mr, cl.lightened(0.08))


## Caliz del tomate: cuatro puntas verdes abiertas sobre el fruto.
static func _caliz(st: SurfaceTool, c: Vector3, col: Color) -> void:
	for k in 4:
		var ang := TAU * k / 4.0 + 0.4
		var d := Vector3(cos(ang), 0, sin(ang))
		var l := Vector3(-d.z, 0, d.x)
		_tri(st, c, c + d * 0.040 + l * 0.010 + Vector3(0, -0.010, 0), c + d * 0.040 - l * 0.010 + Vector3(0, -0.010, 0), col.darkened(0.1))
