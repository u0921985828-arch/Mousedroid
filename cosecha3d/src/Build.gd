extends RefCounted
## Sin class_name a proposito: sin pasar por el editor Godot no registra clases
## nuevas y el resto no compila. Quien lo use: const Build := preload(...).
## Vocabulario constructivo de la finca: las piezas con las que se levantan el
## granero, las maquinas de recoleccion y los edificios de procesado.
##
## Por que un archivo aparte: una caja con un prisma encima parece una maqueta.
## Lo que hace que una nave se lea como construida es que se le vean las piezas
## de las que esta hecha -- tablas con su junta, chapa con su onda, cerchas de
## celosia, canalones, tornilleria. Aqui estan esas piezas, hechas una vez y
## compartidas, para que todo lo que se levante en el campo pertenezca al mismo
## sitio en vez de ser cada edificio un invento.
##
## Todas las mallas nacen centradas en el origen y con color por vertice (la
## variacion de tono de tabla a tabla), asi que el material de fuera tiene que
## llevar vertex_color_use_as_albedo. Las que se repiten se cachean.

static var _cache := {}


# ---------------------------------------------------------------- fusion ---

## Funde en una malla por material todo lo estatico que cuelga de `raiz`.
##
## Levantar un edificio pieza a pieza es lo que lo hace creible, pero cada
## pieza suelta es un dibujado: el granero salian 180, cada maquina 100. Aqui
## se recorren los MeshInstance3D de debajo, se agrupan por material y se
## vuelcan ya transformados en una sola superficie por grupo. Lo que se mueve
## (ruedas, puertas, tambores) se pasa en `fuera` y se queda como estaba.
## Caja solida e invisible: lo que el jugador no puede atravesar. Cuelga de
## `padre`, asi que se mueve con el (puertas) y se fusiona sin tocar.
static func solido(padre: Node3D, tam: Vector3, centro: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	cs.shape = bs
	cs.position = centro
	sb.add_child(cs)
	padre.add_child(sb)
	return sb


static func fusionar(raiz: Node3D, fuera: Array = []) -> void:
	var grupos := {}          # material -> [trozos de vertices, normales, colores]
	var quitar: Array[Node] = []
	_recoger(raiz, Transform3D.IDENTITY, fuera, grupos, quitar)
	for n in quitar:
		n.get_parent().remove_child(n)
		n.queue_free()
	for mat: Material in grupos:
		var g: Array = grupos[mat]
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		for k in (g[0] as Array).size():
			verts.append_array(g[0][k])
			norms.append_array(g[1][k])
			cols.append_array(g[2][k])
		if verts.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR] = cols
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = mat
		mi.name = "Fundido"
		raiz.add_child(mi)


static func _recoger(n: Node, xf: Transform3D, fuera: Array, grupos: Dictionary, quitar: Array[Node]) -> void:
	for c in n.get_children():
		if fuera.has(c) or not (c is Node3D):
			continue
		var t := xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and c.get_child_count() == 0:
			var mi := c as MeshInstance3D
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.mesh.surface_get_material(0)
			if mat == null:
				continue
			if not grupos.has(mat):
				grupos[mat] = [[], [], []]
			_volcar(mi.mesh, t, grupos[mat])
			quitar.append(c)
		elif c.get_class() == "Node3D":
			# Pivotes vacios (tejados girados, carteles): se aplanan con su giro.
			_recoger(c, t, fuera, grupos, quitar)


static func _volcar(mesh: Mesh, t: Transform3D, g: Array) -> void:
	var nb := t.basis.inverse().transposed()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var cc: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var cuenta := idx.size() if not idx.is_empty() else v.size()
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		verts.resize(cuenta)
		norms.resize(cuenta)
		cols.resize(cuenta)
		for k in cuenta:
			var i := idx[k] if not idx.is_empty() else k
			verts[k] = t * v[i]
			norms[k] = (nb * nn[i]).normalized() if i < nn.size() else Vector3.UP
			cols[k] = cc[i] if i < cc.size() else Color.WHITE
		(g[0] as Array).append(verts)
		(g[1] as Array).append(norms)
		(g[2] as Array).append(cols)


# --------------------------------------------------------------- utilidades ---

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(v)


static func _caja(st: SurfaceTool, centro: Vector3, tam: Vector3, col: Color, sombra := 0.10) -> void:
	var h := tam * 0.5
	var p := []
	for i in 8:
		p.append(centro + Vector3(
			h.x if (i & 1) else -h.x,
			h.y if (i & 2) else -h.y,
			h.z if (i & 4) else -h.z))
	# Techo mas claro y bajos mas oscuros: la pieza tiene volumen aunque la luz
	# la coja de canto.
	var arriba := col.lightened(sombra * 0.5)
	var abajo := col.darkened(sombra)
	var lado := col.darkened(sombra * 0.45)
	_quad(st, p[2], p[3], p[7], p[6], arriba)
	_quad(st, p[0], p[4], p[5], p[1], abajo)
	_quad(st, p[4], p[6], p[7], p[5], lado)
	_quad(st, p[1], p[3], p[2], p[0], lado)
	_quad(st, p[5], p[7], p[3], p[1], lado.darkened(0.04))
	_quad(st, p[0], p[2], p[6], p[4], lado.darkened(0.04))


## Malla de una sola caja, para herrajes sueltos.
static func caja(tam: Vector3, col := Color.WHITE) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_caja(st, Vector3.ZERO, tam, col)
	st.generate_normals()
	return st.commit()


## Caja con los cantos achaflanados: las carrocerias dejan de ser ladrillos y
## el chaflan atrapa un filo de luz que dibuja el volumen.
static func caja_bisel(tam: Vector3, b := 0.08, col := Color.WHITE) -> ArrayMesh:
	var clave := "bisel%s%s" % [tam, b]
	if _cache.has(clave):
		return _cache[clave]
	var h := tam * 0.5
	b = minf(b, minf(h.x, minf(h.y, h.z)) * 0.9)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Por esquina, el punto que cae en la cara X, en la Y y en la Z.
	var px := func(sx: float, sy: float, sz: float) -> Vector3: return Vector3(sx * h.x, sy * (h.y - b), sz * (h.z - b))
	var py := func(sx: float, sy: float, sz: float) -> Vector3: return Vector3(sx * (h.x - b), sy * h.y, sz * (h.z - b))
	var pz := func(sx: float, sy: float, sz: float) -> Vector3: return Vector3(sx * (h.x - b), sy * (h.y - b), sz * h.z)
	var S := [-1.0, 1.0]
	for s in S:
		_cara(st, [px.call(s, -1, -1), px.call(s, 1, -1), px.call(s, 1, 1), px.call(s, -1, 1)], col)
		_cara(st, [py.call(-1, s, -1), py.call(1, s, -1), py.call(1, s, 1), py.call(-1, s, 1)], col)
		_cara(st, [pz.call(-1, -1, s), pz.call(1, -1, s), pz.call(1, 1, s), pz.call(-1, 1, s)], col)
	for a in S:
		for c in S:
			_cara(st, [px.call(a, c, -1), px.call(a, c, 1), py.call(a, c, 1), py.call(a, c, -1)], col)
			_cara(st, [px.call(a, -1, c), px.call(a, 1, c), pz.call(a, 1, c), pz.call(a, -1, c)], col)
			_cara(st, [py.call(-1, a, c), py.call(1, a, c), pz.call(1, a, c), pz.call(-1, a, c)], col)
			for e in S:
				_cara(st, [px.call(a, c, e), py.call(a, c, e), pz.call(a, c, e)], col)
	st.generate_normals()
	var m := st.commit()
	_cache[clave] = m
	return m


## Cara convexa de 3 o 4 vertices, orientada hacia fuera del origen, con el
## mismo sombreado de vertice que _caja (techo claro, bajos oscuros).
static func _cara(st: SurfaceTool, v: Array, col: Color) -> void:
	var cen := Vector3.ZERO
	for p: Vector3 in v:
		cen += p
	cen /= v.size()
	var n: Vector3 = (v[1] - v[0]).cross(v[2] - v[0])
	if n.dot(cen) > 0.0:
		v.reverse()
	var out := cen.normalized()
	var c := col.lightened(0.05) if out.y > 0.5 else (col.darkened(0.10) if out.y < -0.5 else col.darkened(0.045))
	var tris := [[0, 1, 2]] if v.size() == 3 else [[0, 1, 2], [0, 2, 3]]
	for t: Array in tris:
		for i: int in t:
			st.set_color(c)
			st.add_vertex(v[i])


## Nodo listo con malla, material y sitio. Ahorra seis lineas por pieza.
static func mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	if mat != null:
		n.material_override = mat
	n.position = pos
	n.rotation = rot
	n.scale = scl
	return n


# ------------------------------------------------------------------ tablas ---

## Panel de tablas verticales con junta real entre ellas. `n` tablas a lo ancho;
## cada una se mete un poco hacia dentro y cambia de tono, que es lo que hace
## que a tres metros se lea como madera montada y no como una caja pintada.
## Eje: ancho en X, alto en Y, grueso en Z.
static func panel_tablas(ancho: float, alto: float, grueso: float, n: int, semilla := 1) -> ArrayMesh:
	var key := "tablas:%.3f:%.3f:%.3f:%d:%d" % [ancho, alto, grueso, n, semilla]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paso := ancho / n
	var junta := minf(paso * 0.10, 0.022)
	for i in n:
		var x := -ancho * 0.5 + paso * (i + 0.5)
		# Una de cada tres sobresale: la junta deja sombra de verdad al sol.
		var fuera := grueso * (1.0 if i % 3 == 1 else 0.78)
		var tono := Color.WHITE.darkened(rng.randf_range(0.0, 0.075))
		_caja(st, Vector3(x, 0, 0), Vector3(paso - junta, alto, fuera), tono, 0.14)
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m


## Tablas horizontales: el mismo panel girado, para faldones y cerramientos
## bajos. Alto en Y repartido en `n` tablas.
static func panel_tablas_h(ancho: float, alto: float, grueso: float, n: int, semilla := 2) -> ArrayMesh:
	var key := "tablash:%.3f:%.3f:%.3f:%d:%d" % [ancho, alto, grueso, n, semilla]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paso := alto / n
	var junta := minf(paso * 0.10, 0.02)
	for i in n:
		var y := -alto * 0.5 + paso * (i + 0.5)
		# Solapadas como un tejadillo: cada tabla monta sobre la de abajo.
		var fuera := grueso * (1.0 - 0.18 * (i % 2))
		var tono := Color.WHITE.darkened(rng.randf_range(0.0, 0.07))
		_caja(st, Vector3(0, y, 0), Vector3(ancho, paso - junta, fuera), tono, 0.14)
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m


# ------------------------------------------------------------------- chapa ---

## Chapa ondulada. Larga en X, ancha en Z, la onda corre a lo largo de X con
## paso `paso` y altura `amp`. Es la pieza que mas dice "nave agricola": el sol
## bajo dibuja una raya de luz por cada onda.
static func chapa(largo: float, ancho: float, paso := 0.26, amp := 0.035) -> ArrayMesh:
	var key := "chapa:%.3f:%.3f:%.3f:%.3f" % [largo, ancho, paso, amp]
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(6, int(largo / paso) * 2)
	var grueso := 0.025
	for i in n:
		var x0 := -largo * 0.5 + largo * i / n
		var x1 := -largo * 0.5 + largo * (i + 1) / n
		var y0 := sin(x0 / paso * TAU) * amp
		var y1 := sin(x1 / paso * TAU) * amp
		# La cara de arriba se aclara donde la onda sube: con una sola normal
		# por cuadro la chapa quedaba lisa.
		var c0 := Color.WHITE.lightened(clampf(y0 / amp, -1.0, 1.0) * 0.10)
		var c1 := Color.WHITE.lightened(clampf(y1 / amp, -1.0, 1.0) * 0.10)
		var a := Vector3(x0, y0, -ancho * 0.5)
		var b := Vector3(x1, y1, -ancho * 0.5)
		var c := Vector3(x1, y1, ancho * 0.5)
		var d := Vector3(x0, y0, ancho * 0.5)
		st.set_color(c0); st.add_vertex(a)
		st.set_color(c1); st.add_vertex(b)
		st.set_color(c1); st.add_vertex(c)
		st.set_color(c0); st.add_vertex(a)
		st.set_color(c1); st.add_vertex(c)
		st.set_color(c0); st.add_vertex(d)
		var e := Vector3(0, -grueso, 0)
		var cb := Color.WHITE.darkened(0.30)
		st.set_color(cb); st.add_vertex(d + e)
		st.set_color(cb); st.add_vertex(c + e)
		st.set_color(cb); st.add_vertex(b + e)
		st.set_color(cb); st.add_vertex(d + e)
		st.set_color(cb); st.add_vertex(b + e)
		st.set_color(cb); st.add_vertex(a + e)
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m


# ------------------------------------------------------------------ cercha ---

## Cercha de celosia: par inferior recto, dos pares inclinados y montantes en
## zigzag. Vista desde dentro del granero es lo que convierte un techo en una
## estructura. Luz en X, altura en Y, canto en Z.
static func cercha(luz: float, alto: float, n := 6, canto := 0.10) -> ArrayMesh:
	var key := "cercha:%.3f:%.3f:%d:%.3f" % [luz, alto, n, canto]
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color.WHITE
	_caja(st, Vector3.ZERO, Vector3(luz, canto, canto), col, 0.12)
	# Los dos pares del tejado, cada uno una caja girada sobre su centro.
	var largo := sqrt(pow(luz * 0.5, 2.0) + alto * alto)
	var ang := atan2(alto, luz * 0.5)
	for s in [-1.0, 1.0]:
		var cen := Vector3(s * luz * 0.25, alto * 0.5, 0.0)
		var ejes := Basis(Vector3(0, 0, 1), -s * ang)
		var h := Vector3(largo * 0.5, canto * 0.5, canto * 0.5)
		var p := []
		for i in 8:
			p.append(cen + ejes * Vector3(
				h.x if (i & 1) else -h.x,
				h.y if (i & 2) else -h.y,
				h.z if (i & 4) else -h.z))
		_quad(st, p[2], p[3], p[7], p[6], col.lightened(0.05))
		_quad(st, p[0], p[4], p[5], p[1], col.darkened(0.14))
		_quad(st, p[4], p[6], p[7], p[5], col.darkened(0.06))
		_quad(st, p[1], p[3], p[2], p[0], col.darkened(0.06))
		_quad(st, p[5], p[7], p[3], p[1], col.darkened(0.10))
		_quad(st, p[0], p[2], p[6], p[4], col.darkened(0.10))
	# Montantes verticales bajo cada nudo del par.
	for i in range(1, n):
		var t := float(i) / n
		var x := -luz * 0.5 + luz * t
		var y := alto * (1.0 - absf(t * 2.0 - 1.0))
		if y <= canto:
			continue
		_caja(st, Vector3(x, y * 0.5, 0), Vector3(canto * 0.72, y, canto * 0.72), col, 0.12)
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m


# ------------------------------------------------------------------- tubos ---

## Cilindro a lo largo de Y. Sirve de poste, bajante, rodillo y eje.
static func tubo(radio: float, alto: float, lados := 10, tapas := true) -> ArrayMesh:
	var key := "tubo:%.4f:%.4f:%d:%s" % [radio, alto, lados, tapas]
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := alto * 0.5
	for i in lados:
		var a0 := TAU * i / lados
		var a1 := TAU * (i + 1) / lados
		var d0 := Vector3(cos(a0), 0, sin(a0)) * radio
		var d1 := Vector3(cos(a1), 0, sin(a1)) * radio
		# Tono por angulo: el cilindro se lee redondo aunque tenga diez caras.
		var c := Color.WHITE.darkened(0.14 * (1.0 - cos(a0 + 0.6)) * 0.5)
		_quad(st, d0 + Vector3(0, -h, 0), d1 + Vector3(0, -h, 0), d1 + Vector3(0, h, 0), d0 + Vector3(0, h, 0), c)
		if tapas:
			st.set_color(Color.WHITE.lightened(0.06)); st.add_vertex(Vector3(0, h, 0))
			st.set_color(Color.WHITE.lightened(0.06)); st.add_vertex(d0 + Vector3(0, h, 0))
			st.set_color(Color.WHITE.lightened(0.06)); st.add_vertex(d1 + Vector3(0, h, 0))
			st.set_color(Color.WHITE.darkened(0.22)); st.add_vertex(Vector3(0, -h, 0))
			st.set_color(Color.WHITE.darkened(0.22)); st.add_vertex(d1 + Vector3(0, -h, 0))
			st.set_color(Color.WHITE.darkened(0.22)); st.add_vertex(d0 + Vector3(0, -h, 0))
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m


## Canalon: medio tubo abierto arriba, a lo largo de X. Con el alero volado es
## lo que da al tejado un borde de verdad en vez de un corte de cuchillo.
static func canalon(largo: float, radio := 0.075, lados := 7) -> ArrayMesh:
	var key := "canalon:%.3f:%.3f:%d" % [largo, radio, lados]
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := largo * 0.5
	for i in lados:
		var a0 := PI + PI * i / lados
		var a1 := PI + PI * (i + 1) / lados
		var p0 := Vector3(0, sin(a0) * radio, cos(a0) * radio)
		var p1 := Vector3(0, sin(a1) * radio, cos(a1) * radio)
		var c := Color.WHITE.darkened(0.08 + 0.16 * float(i) / lados)
		# Cara interior (la que se ve desde arriba) y exterior.
		_quad(st, p0 + Vector3(-h, 0, 0), p1 + Vector3(-h, 0, 0), p1 + Vector3(h, 0, 0), p0 + Vector3(h, 0, 0), c)
		var q0 := p0 * 1.14
		var q1 := p1 * 1.14
		_quad(st, q0 + Vector3(h, 0, 0), q1 + Vector3(h, 0, 0), q1 + Vector3(-h, 0, 0), q0 + Vector3(-h, 0, 0), c.darkened(0.12))
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m


# ------------------------------------------------------------------- cajas ---

## Cajon de fruta: marco de listones con huecos entre ellos. Es la unidad de
## medida de la finca -- apilados dicen cuanto se ha cosechado sin un numero.
static func cajon(ancho := 0.62, alto := 0.34, fondo := 0.44) -> ArrayMesh:
	var key := "cajon:%.3f:%.3f:%.3f" % [ancho, alto, fondo]
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := 0.028
	var col := Color.WHITE
	# Cuatro montantes en las esquinas.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_caja(st, Vector3(sx * (ancho * 0.5 - g), 0, sz * (fondo * 0.5 - g)),
				Vector3(g * 2.2, alto, g * 2.2), col.darkened(0.06), 0.16)
	# Listones horizontales, dos por cara, con hueco en medio.
	for k in 2:
		var y := -alto * 0.5 + alto * (0.22 + 0.56 * k)
		for sz in [-1.0, 1.0]:
			_caja(st, Vector3(0, y, sz * fondo * 0.5), Vector3(ancho, alto * 0.26, g), col, 0.16)
		for sx in [-1.0, 1.0]:
			_caja(st, Vector3(sx * ancho * 0.5, y, 0), Vector3(g, alto * 0.26, fondo), col.darkened(0.04), 0.16)
	# Fondo.
	_caja(st, Vector3(0, -alto * 0.5 + g, 0), Vector3(ancho - g, g * 1.6, fondo - g), col.darkened(0.12), 0.16)
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m


# ------------------------------------------------------------------ tierra ---

## Cuanto levanta el lomo, en alturas normalizadas (0..1), en el punto
## (`u` a lo largo, 0..1; `v` a lo ancho, -0.5..0.5). Field planta justo sobre
## esta curva, asi que la formula vive aqui y no en dos sitios: si el lomo
## cambia de perfil, las zanahorias se suben con el.
static func lomo_alto(u: float, v: float) -> float:
	# A lo ancho, media elipse. A lo largo, se adelgaza hacia las puntas sin
	# llegar a morir: una fila arada baja al final, no acaba en pared.
	var ancho := 1.0 - clampf(absf(v) * 2.0, 0.0, 1.0) * clampf(absf(v) * 2.0, 0.0, 1.0)
	var largo := 0.58 + 0.42 * sin(PI * (clampf(u, 0.0, 1.0) * 0.86 + 0.07))
	return sqrt(maxf(ancho, 0.0)) * largo


## Lomo de surco: la tierra levantada sobre la que va plantada una fila. De
## tamano unitario (1 x 1 x 1) para escalarlo por instancia en un MultiMesh.
## Largo en X, ancho en Z, alto en Y, apoyado en y = 0.
static func lomo(segs := 10, lados := 8) -> ArrayMesh:
	var key := "lomo:%d:%d" % [segs, lados]
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Normal analitica, no `generate_normals`. Cada cuadro trae sus vertices
	# propios, asi que ahi la normal sale plana por cara: con el sol rasante el
	# filo del caballon se veia dentado, en facetas. Derivando la superficie la
	# luz recorre el lomo seguida, y con la misma cuenta de triangulos.
	for i in segs:
		var u0 := float(i) / segs
		var u1 := float(i + 1) / segs
		for j in lados:
			var v0 := -0.5 + float(j) / lados
			var v1 := -0.5 + float(j + 1) / lados
			var p0 := Vector3(u0 - 0.5, lomo_alto(u0, v0), v0)
			var p1 := Vector3(u0 - 0.5, lomo_alto(u0, v1), v1)
			var q0 := Vector3(u1 - 0.5, lomo_alto(u1, v0), v0)
			var q1 := Vector3(u1 - 0.5, lomo_alto(u1, v1), v1)
			# El falso de la cresta se aclara: el sol bajo la pinta asi.
			var c := Color.WHITE.darkened(0.14 * (1.0 - lomo_alto(u0, v0)))
			_quad_n(st, p0, q0, q1, p1, c)
	var m := st.commit()
	_cache[key] = m
	return m


## Normal de la superficie del lomo en (u, v), por diferencias centradas.
static func lomo_normal(u: float, v: float) -> Vector3:
	const H := 0.004
	var du := (lomo_alto(u + H, v) - lomo_alto(u - H, v)) / (2.0 * H)
	var dv := (lomo_alto(u, v + H) - lomo_alto(u, v - H)) / (2.0 * H)
	return Vector3(-du, 1.0, -dv).normalized()


## Cuadro del lomo con la normal de la superficie en cada vertice.
static func _quad_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_normal(lomo_normal(v.x + 0.5, v.z))
		st.add_vertex(v)


## Encaja un rotulo en su placa: baja pixel_size hasta que el texto (con su
## contorno) cabe con margen. Con tamaño fijo, los nombres largos se salian
## por los lados de la placa.
static func encajar(l: Label3D, ancho: float, alto: float, margen := 0.86) -> void:
	var f: Font = l.font
	if f == null:
		return
	var sz := f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size)
	sz += Vector2(l.outline_size, l.outline_size) * 2.0
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	l.pixel_size = minf(l.pixel_size, minf(ancho * margen / sz.x, alto * margen / sz.y))


## Huella en planta de todo lo macizo que hay bajo `raiz`: para cada caja de
## colision se devuelve `[Rect2 en XZ, altura de la cima]`. Los animales no
## tienen navegacion y se movian por `global_position +=`, asi que atravesaban
## las paredes del granero; con esto las rodean usando los MISMOS colisionadores
## que paran al jugador, sin duplicar medidas de ningun edificio.
static func estorbos(raiz: Node) -> Array:
	var fuera: Array = []
	_estorbo_rec(raiz, fuera)
	return fuera


static func _estorbo_rec(n: Node, fuera: Array) -> void:
	if n is CollisionShape3D:
		var cs := n as CollisionShape3D
		var bs := cs.shape as BoxShape3D
		if bs != null:
			var c := cs.global_position
			# Solo lo que de verdad estorba. El filtro de la cima deja fuera la
			# losa del suelo, que es una caja de 2 m de canto enterrada hasta y=0:
			# sin el, el mundo entero era un estorbo y nadie podia moverse.
			if bs.size.y >= 0.6 and c.y + bs.size.y * 0.5 > 0.5:
				fuera.append([Rect2(c.x - bs.size.x * 0.5, c.z - bs.size.z * 0.5,
					bs.size.x, bs.size.z), c.y + bs.size.y * 0.5])
	for h in n.get_children():
		_estorbo_rec(h, fuera)


## Empuja un paso de `desde` a `hacia` sin meterse en un estorbo: si el paso
## entero no cabe, prueba solo en X y solo en Z (deslizar por la pared) y si
## tampoco, se queda donde estaba. `alto` descarta lo que ya se vuela por encima.
static func paso_libre(desde: Vector3, hacia: Vector3, estorbos: Array, margen := 0.18,
		alto := 0.0) -> Vector3:
	if estorbos.is_empty():
		return hacia
	if not _dentro(hacia, estorbos, margen, alto):
		return hacia
	var sx := Vector3(hacia.x, hacia.y, desde.z)
	if not _dentro(sx, estorbos, margen, alto):
		return sx
	var sz := Vector3(desde.x, hacia.y, hacia.z)
	if not _dentro(sz, estorbos, margen, alto):
		return sz
	return desde


static func _dentro(p: Vector3, estorbos: Array, margen: float, alto: float) -> bool:
	for e: Array in estorbos:
		if alto > 0.0 and alto > float(e[1]):
			continue
		if (e[0] as Rect2).grow(margen).has_point(Vector2(p.x, p.z)):
			return true
	return false
