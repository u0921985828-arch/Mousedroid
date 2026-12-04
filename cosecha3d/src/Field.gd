extends Node3D
class_name Field
## El campo: 36 sectores, 3600 cultivos, una malla instanciada por sector y una
## rejilla espacial uniforme encima.
##
## Esto es lo que arregla los puntos 2 y 3 de la auditoria de la version HTML:
##
##  * No hay recorridos de 3600 cultivos. La recoleccion consulta solo las
##    celdas que el cono toca -> coste constante respecto al tamano del campo.
##  * No se guardan posiciones ni rotaciones: son deterministas por semilla.
##    El guardado es la semilla mas un bit por cultivo (450 bytes).
##
## El borrado es O(1): el cultivo muerto se cambia por el ultimo visible del
## MultiMesh y baja visible_instance_count. Nunca se reconstruye el array.

signal sector_progress(sector: int, harvested: int)
signal sector_completed(sector: int)
signal dorada_cogida(pos: Vector3)   ## una zanahoria dorada ha salido de la tierra

const Build := preload("res://src/Build.gd")
const BAR_W := 0.12
const BAR_H := 0.03

## --- surcos -----------------------------------------------------------------
## El campo no es un sembrado al azar: esta plantado en filas, como una huerta.
## Diez surcos por sector a lo largo de X, diez plantas en cada uno. Lo que
## antes era una rejilla 10x10 con sacudida en los dos ejes ahora tiene la
## sacudida casi toda en el eje del surco: la fila se lee recta de lejos y
## desordenada de cerca, que es como se ve un cultivo de verdad. Entre surco y
## surco queda pasillo para andar, y bajo cada fila corre un caballon de tierra.
const FILAS := 10                  ## surcos por sector
const POR_FILA := 14               ## plantas por surco (eran 10: el surco se veia ralo)
const MARGEN := 1.9                ## del borde del sector al primer surco
const CABALLON_ANCHO := 0.95
const CABALLON_ALTO := 0.115
const JITTER_LARGO := 0.34         ## sacudida a lo largo del surco
const JITTER_ANCHO := 0.17         ## sacudida a lo ancho: cabe en la cresta

var world_seed: int = 20261201

# --- datos por cultivo (indexados por id global 0..3599) ---------------------
var crop_pos := PackedVector3Array()
var crop_yaw := PackedFloat32Array()
var crop_scl := PackedFloat32Array()
var crop_sink := PackedFloat32Array()    ## cuanto se entierra: unas asoman mas
var crop_tilt := PackedFloat32Array()    ## inclinacion respecto a la vertical
## Doradas: unas pocas, siempre las mismas para una misma semilla, con su propio
## MultiMesh brillante. Solo se dibujan las que siguen en pie.
const PROB_DORADA := 1.0 / 260.0
var dorada_ids := PackedInt32Array()
var _dor_slot := {}
var dor_mm: MultiMesh
var crop_alive := PackedByteArray()      ## 1 en pie, 0 recogido -> esto se guarda
var crop_slot := PackedInt32Array()      ## ranura en el MultiMesh, -1 si recogido
var crop_cell := PackedInt32Array()      ## celda local (0..63) dentro del sector
var crop_at := PackedInt32Array()        ## posicion dentro del cubo de su celda

# --- datos por sector -------------------------------------------------------
var mm: Array[MultiMesh] = []
var mmi: Array[MultiMeshInstance3D] = []
## Lo mismo pero con la malla barata, para los sectores de lejos. Los dos
## MultiMesh llevan SIEMPRE las mismas transformaciones y el mismo
## visible_instance_count: el descarte solo decide cual de los dos se ve, asi
## que no hay un dibujado mas, solo triangulos menos.
var mm_far: Array[MultiMesh] = []
var mmi_far: Array[MultiMeshInstance3D] = []
## Si el sector proyecta sombra ahora mismo. Se guarda para no reescribir
## `cast_shadow` en los 81 sectores cada cuadro: asignarlo marca el MultiMesh
## como sucio y el servidor lo vuelve a subir, que es justo lo que se venia a
## ahorrar.
var _echa_sombra := PackedByteArray()
## Piezas de otros nodos que se apagan con el mismo descarte, una por sector.
## Las matas del fondo de los surcos entran aqui: eran un solo MultiMesh de
## 17 496 piezas que se dibujaba entero mirase uno a donde mirase.
var extra: Array[Node3D] = []
var slot_crop: Array[PackedInt32Array] = []
var alive_count := PackedInt32Array()
var cells: Array = []                    ## [sector][celda] -> PackedInt32Array
var holes_mm: Array[MultiMesh] = []
var holes_mmi: Array[MultiMeshInstance3D] = []
var sector_state := PackedByteArray()    ## 0 cerrado, 1 asignado, 2 completado

# --- marcos: un solo MultiMesh para los 36 sectores (144 barras, 1 dibujado) -
var frames_mm: MultiMesh
# --- caballones: los 360 surcos del campo en un MultiMesh, un dibujado -------
var ridges_mm: MultiMesh              ## el del sector 0; el resto en ridges_all
var ridges_mm_all: Array[MultiMesh] = []
var ridges_mmi: Array[MultiMeshInstance3D] = []


func build() -> void:
	_alloc()
	_generate()
	_build_nodes()
	_build_ridges()
	_build_frames()
	_build_doradas()


func _alloc() -> void:
	var n := Cfg.CROPS_TOTAL
	crop_pos.resize(n)
	crop_yaw.resize(n)
	crop_scl.resize(n)
	crop_sink.resize(n)
	crop_tilt.resize(n)
	crop_alive.resize(n)
	crop_slot.resize(n)
	crop_cell.resize(n)
	crop_at.resize(n)
	alive_count.resize(Cfg.SECTORS)
	sector_state.resize(Cfg.SECTORS)
	cells.resize(Cfg.SECTORS)
	for s in Cfg.SECTORS:
		var bucket: Array[PackedInt32Array] = []
		bucket.resize(Cfg.CELLS_PER_SECTOR)
		for c in Cfg.CELLS_PER_SECTOR:
			bucket[c] = PackedInt32Array()
		cells[s] = bucket


## Sitio del surco `fila` dentro de un sector: su eje en Z, medido desde el
## borde. Los surcos van parejos de borde a borde con el mismo pasillo entre
## ellos; el reparto tiene que seguir siendo parejo porque el sector hay que
## poder limpiarlo entero.
static func fila_z(fila: int) -> float:
	var paso := (Cfg.SECTOR_SIZE - MARGEN * 2.0) / float(FILAS - 1)
	return MARGEN + fila * paso


## Coloca los 3600 cultivos: diez surcos de diez por sector, cada planta sobre
## la cresta de su caballon. Deterministico -- la misma semilla da el mismo
## campo, y por eso el guardado no necesita las posiciones.
func _generate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var paso_x := (Cfg.SECTOR_SIZE - MARGEN * 2.0) / float(POR_FILA - 1)
	for s in Cfg.SECTORS:
		var centre := Cfg.sector_center(s)
		var origin := centre - Vector3(Cfg.SECTOR_SIZE, 0, Cfg.SECTOR_SIZE) * 0.5
		for i in Cfg.CROPS_PER_SECTOR:
			var fila := i / POR_FILA
			var k := i % POR_FILA
			var dz := rng.randf_range(-JITTER_ANCHO, JITTER_ANCHO)
			var lx := MARGEN + k * paso_x + rng.randf_range(-JITTER_LARGO, JITTER_LARGO)
			var lz := fila_z(fila) + dz
			# Encima del caballon, no flotando ni enterrada en el: la altura
			# sale de la misma curva con la que se dibuja el lomo.
			var alto := CABALLON_ALTO * Build.lomo_alto(lx / Cfg.SECTOR_SIZE, dz / CABALLON_ANCHO)
			var p := origin + Vector3(lx, alto, lz)
			var id := s * Cfg.CROPS_PER_SECTOR + i
			crop_pos[id] = p
			crop_yaw[id] = rng.randf() * TAU
			crop_scl[id] = rng.randf_range(0.80, 1.26)
			# Ni todas igual de hundidas ni todas rectas: el hombro asoma mas
			# en unas que en otras y ninguna sale perfectamente a plomo.
			crop_sink[id] = rng.randf_range(0.148, 0.208)
			crop_tilt[id] = rng.randf_range(-0.17, 0.17)
			crop_alive[id] = 1
			# Celda local en la rejilla espacial del sector.
			var cx := clampi(int(lx / Cfg.CELL), 0, Cfg.CELLS_PER_SIDE - 1)
			var cz := clampi(int(lz / Cfg.CELL), 0, Cfg.CELLS_PER_SIDE - 1)
			crop_cell[id] = cz * Cfg.CELLS_PER_SIDE + cx
		alive_count[s] = Cfg.CROPS_PER_SECTOR
	_rebuild_cells()


## Rellena los cubos de la rejilla con los cultivos que siguen en pie.
func _rebuild_cells() -> void:
	for s in Cfg.SECTORS:
		var bucket: Array[PackedInt32Array] = cells[s]
		for c in Cfg.CELLS_PER_SECTOR:
			bucket[c] = PackedInt32Array()
		for i in Cfg.CROPS_PER_SECTOR:
			var id := s * Cfg.CROPS_PER_SECTOR + i
			if crop_alive[id] == 0:
				continue
			var cell: int = crop_cell[id]
			crop_at[id] = bucket[cell].size()
			bucket[cell].append(id)


func _xform(id: int) -> Transform3D:
	var sc: float = crop_scl[id]
	# Girada, inclinada y enterrada hasta el cuello: la raiz asoma, que es lo
	# que hay que ver. La inclinacion va sobre el eje local, asi que el yaw
	# tambien decide hacia donde se tuerce cada una.
	var b := Basis(Vector3.UP, crop_yaw[id]) * Basis(Vector3.RIGHT, crop_tilt[id])
	b = b.scaled(Vector3(sc, sc, sc))
	return Transform3D(b, crop_pos[id] - Vector3(0, crop_sink[id] * sc, 0))


## Los caballones del campo, una tanda de FILAS por sector. Estuvieron en un
## solo MultiMesh de 810 lomos, que era un dibujado unico pero 129 600
## triangulos siempre puestos, mirase uno a donde mirase; partidos por sector
## entran en el mismo descarte que los cultivos y solo salen los de cerca.
func _build_ridges() -> void:
	ridges_mm_all.clear(); ridges_mmi.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed ^ 0x5CA1AB1E
	for s in Cfg.SECTORS:
		var origin := Cfg.sector_center(s) - Vector3(Cfg.SECTOR_SIZE, 0, Cfg.SECTOR_SIZE) * 0.5
		var rm := MultiMesh.new()
		rm.transform_format = MultiMesh.TRANSFORM_3D
		rm.use_colors = true
		rm.mesh = Assets.ridge_mesh
		rm.instance_count = FILAS
		for fila in FILAS:
			var p := origin + Vector3(Cfg.SECTOR_SIZE * 0.5, 0.0, fila_z(fila))
			var b := Basis().scaled(Vector3(Cfg.SECTOR_SIZE, CABALLON_ALTO, CABALLON_ANCHO))
			rm.set_instance_transform(fila, Transform3D(b, p))
			# Cada surco con su tono: dos filas contiguas no se ven clonadas.
			var t := rng.randf_range(0.88, 1.08)
			rm.set_instance_color(fila, Color(t, t, t))
		var rmi := MultiMeshInstance3D.new()
		rmi.multimesh = rm
		rmi.name = "Caballones%02d" % s
		rmi.material_override = Assets.soil_ridge_mat
		rmi.custom_aabb = AABB(
			Cfg.sector_center(s) - Vector3(Cfg.SECTOR_SIZE * 0.5, 0.1, Cfg.SECTOR_SIZE * 0.5),
			Vector3(Cfg.SECTOR_SIZE, 1.0, Cfg.SECTOR_SIZE))
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rmi)
		ridges_mm_all.append(rm)
		ridges_mmi.append(rmi)
	# Sin sombra propia (arriba, por sector): 810 lomos tumbados cosian el suelo
	# de rayas al sol bajo y no aportaban nada que el relieve no diga ya.
	ridges_mm = ridges_mm_all[0]


func _build_nodes() -> void:
	mm.clear(); mmi.clear(); slot_crop.clear(); holes_mm.clear(); holes_mmi.clear()
	mm_far.clear(); mmi_far.clear()
	# Nacen con sombra: es el estado con el que se crea el MultiMeshInstance3D.
	_echa_sombra.resize(Cfg.SECTORS)
	_echa_sombra.fill(1)
	for s in Cfg.SECTORS:
		# --- cultivos del sector
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = Assets.carrot_mesh
		m.instance_count = Cfg.CROPS_PER_SECTOR
		var sc := PackedInt32Array()
		sc.resize(Cfg.CROPS_PER_SECTOR)
		for i in Cfg.CROPS_PER_SECTOR:
			var id := s * Cfg.CROPS_PER_SECTOR + i
			m.set_instance_transform(i, _xform(id))
			crop_slot[id] = i
			sc[i] = id
		m.visible_instance_count = Cfg.CROPS_PER_SECTOR
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = m
		inst.name = "Sector%02d" % s
		# El AABB a mano: sin esto Godot no sabe donde esta el MultiMesh y lo
		# dibuja siempre. Con el, el descarte por sector es gratis.
		inst.custom_aabb = AABB(
			Cfg.sector_center(s) - Vector3(Cfg.SECTOR_SIZE * 0.5, 0.1, Cfg.SECTOR_SIZE * 0.5),
			Vector3(Cfg.SECTOR_SIZE, 1.0, Cfg.SECTOR_SIZE))
		add_child(inst)
		mm.append(m)
		mmi.append(inst)
		slot_crop.append(sc)

		# --- el mismo sector con la malla de lejos
		var f := MultiMesh.new()
		f.transform_format = MultiMesh.TRANSFORM_3D
		f.mesh = Assets.carrot_far_mesh
		f.instance_count = Cfg.CROPS_PER_SECTOR
		for i in Cfg.CROPS_PER_SECTOR:
			f.set_instance_transform(i, m.get_instance_transform(i))
		f.visible_instance_count = Cfg.CROPS_PER_SECTOR
		var finst := MultiMeshInstance3D.new()
		finst.multimesh = f
		finst.name = "Lejos%02d" % s
		finst.custom_aabb = inst.custom_aabb
		finst.visible = false
		# Sin sombra: a 26 m la sombra de una zanahoria no se distingue y era
		# duplicar el coste justo de lo que se venia a abaratar.
		finst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(finst)
		mm_far.append(f)
		mmi_far.append(finst)

		# --- huecos que deja la recoleccion
		var hm := MultiMesh.new()
		hm.transform_format = MultiMesh.TRANSFORM_3D
		hm.mesh = Assets.hole_mesh
		hm.instance_count = Cfg.CROPS_PER_SECTOR
		hm.visible_instance_count = 0
		var hi := MultiMeshInstance3D.new()
		hi.multimesh = hm
		hi.name = "Huecos%02d" % s
		hi.custom_aabb = inst.custom_aabb
		add_child(hi)
		holes_mm.append(hm)
		holes_mmi.append(hi)


## Apaga las piezas de los sectores lejanos. El descarte por frustum de Godot
## solo quita lo que queda detras; mirando al campo entero seguian entrando los
## 81 sectores. Se mide del borde del sector, no del centro, para que no
## desaparezca un sector que se tiene al lado. Devuelve cuantos quedan.
func cull(desde: Vector3, lejos := Cfg.CULL_DIST, fino := Cfg.LOD_DIST,
		sombra := Cfg.SOMBRA_DIST) -> int:
	var n := 0
	var l2 := lejos * lejos
	var g2 := fino * fino
	var s2 := sombra * sombra
	for s in mmi.size():
		var c := Cfg.sector_center(s)
		# Distancia al rectangulo del sector (0 si se esta dentro).
		var dx := maxf(absf(desde.x - c.x) - Cfg.SECTOR_SIZE * 0.5, 0.0)
		var dz := maxf(absf(desde.z - c.z) - Cfg.SECTOR_SIZE * 0.5, 0.0)
		var d2 := dx * dx + dz * dz
		var cerca := d2 <= l2
		# Tres bandas: de cerca la malla buena, de lejos la barata, y mas alla
		# nada. Los huecos siguen a la buena: son del tamano de una moneda y de
		# lejos no se ven, asi que no hay version barata de ellos.
		var fina := d2 <= g2
		mmi[s].visible = fina
		holes_mmi[s].visible = fina
		# La sombra se apaga antes que la malla buena: un sector se sigue viendo
		# con todo detalle a 26 m pero ya no entra en el mapa de sombras.
		var ech: int = 1 if fina and d2 <= s2 else 0
		if _echa_sombra[s] != ech:
			_echa_sombra[s] = ech
			mmi[s].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ech == 1 \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi_far[s].visible = cerca and not fina
		ridges_mmi[s].visible = cerca
		if s < extra.size():
			extra[s].visible = cerca
		if cerca:
			n += 1
	return n


## Elige las doradas con su propio generador (no toca el reparto del campo) y
## las dibuja con un material de oro con brillo propio, un poco mas grandes.
func _build_doradas() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed ^ 0x0D0DA
	dorada_ids = PackedInt32Array()
	for id in Cfg.CROPS_TOTAL:
		if rng.randf() < PROB_DORADA:
			dorada_ids.append(id)
	dor_mm = MultiMesh.new()
	dor_mm.transform_format = MultiMesh.TRANSFORM_3D
	dor_mm.mesh = Assets.carrot_mesh
	dor_mm.instance_count = maxi(dorada_ids.size(), 1)
	_dor_slot.clear()
	for i in dorada_ids.size():
		_dor_slot[dorada_ids[i]] = i
	var oro := StandardMaterial3D.new()
	oro.albedo_color = Color(1.0, 0.80, 0.22)
	oro.metallic = 0.9
	oro.roughness = 0.28
	oro.emission_enabled = true
	oro.emission = Color(1.0, 0.72, 0.12)
	oro.emission_energy_multiplier = 0.9
	var mi := MultiMeshInstance3D.new()
	mi.name = "Doradas"
	mi.multimesh = dor_mm
	mi.material_override = oro
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_refrescar_doradas()


## Pone en pie las doradas vivas y esconde (escala 0) las recogidas.
func _refrescar_doradas() -> void:
	if dor_mm == null:
		return
	for i in dorada_ids.size():
		_pon_dorada(dorada_ids[i])


func _pon_dorada(id: int) -> void:
	var i: int = _dor_slot[id]
	if crop_alive[id] == 1:
		var t := _xform(id)
		t.basis = t.basis.scaled(Vector3.ONE * 1.35)
		dor_mm.set_instance_transform(i, t)
	else:
		dor_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -50, 0)))


func es_dorada(id: int) -> bool:
	return _dor_slot.has(id)


## Los 36 marcos en un unico MultiMesh con color por instancia: un dibujado
## para todo el tablero en vez de 36.
func _build_frames() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Mezcla normal, no aditiva: el bloom convertia la franja en un tubo de luz.
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	box.material = mat

	frames_mm = MultiMesh.new()
	frames_mm.transform_format = MultiMesh.TRANSFORM_3D
	frames_mm.use_colors = true
	frames_mm.mesh = box
	frames_mm.instance_count = Cfg.SECTORS * 4
	var half := Cfg.SECTOR_SIZE * 0.5 - BAR_W
	for s in Cfg.SECTORS:
		var c := Cfg.sector_center(s)
		var dims := [
			[Vector3(c.x, BAR_H * 0.5, c.z - half), Vector3(Cfg.SECTOR_SIZE - BAR_W * 2, BAR_H, BAR_W)],
			[Vector3(c.x, BAR_H * 0.5, c.z + half), Vector3(Cfg.SECTOR_SIZE - BAR_W * 2, BAR_H, BAR_W)],
			[Vector3(c.x - half, BAR_H * 0.5, c.z), Vector3(BAR_W, BAR_H, Cfg.SECTOR_SIZE - BAR_W * 2)],
			[Vector3(c.x + half, BAR_H * 0.5, c.z), Vector3(BAR_W, BAR_H, Cfg.SECTOR_SIZE - BAR_W * 2)],
		]
		for k in 4:
			var t := Transform3D(Basis().scaled(dims[k][1]), dims[k][0])
			frames_mm.set_instance_transform(s * 4 + k, t)
	var fi := MultiMeshInstance3D.new()
	fi.multimesh = frames_mm
	fi.name = "Marcos"
	add_child(fi)
	for s in Cfg.SECTORS:
		_paint_frame(s)


func _paint_frame(s: int) -> void:
	var col: Color
	match sector_state[s]:
		1: col = Color(1.0, 0.70, 0.18, 0.55)
		2: col = Color(0.36, 0.90, 0.42, 0.50)
		_: col = Color(0.70, 0.26, 0.22, 0.14)
	for k in 4:
		frames_mm.set_instance_color(s * 4 + k, col)


func set_state(s: int, st: int) -> void:
	if sector_state[s] == st:
		return
	sector_state[s] = st
	_paint_frame(s)


# -------------------------------------------------------------- recoleccion ---

## Celdas que el circulo (centro, radio) toca dentro de un sector. Devuelve
## indices locales de celda. Esto es lo que mantiene el coste constante.
func _cells_near(s: int, centre: Vector3, radius: float) -> PackedInt32Array:
	var origin := Cfg.sector_center(s) - Vector3(Cfg.SECTOR_SIZE, 0, Cfg.SECTOR_SIZE) * 0.5
	var lo := centre - origin - Vector3(radius, 0, radius)
	var hi := centre - origin + Vector3(radius, 0, radius)
	var x0 := clampi(int(floor(lo.x / Cfg.CELL)), 0, Cfg.CELLS_PER_SIDE - 1)
	var x1 := clampi(int(floor(hi.x / Cfg.CELL)), 0, Cfg.CELLS_PER_SIDE - 1)
	var z0 := clampi(int(floor(lo.z / Cfg.CELL)), 0, Cfg.CELLS_PER_SIDE - 1)
	var z1 := clampi(int(floor(hi.z / Cfg.CELL)), 0, Cfg.CELLS_PER_SIDE - 1)
	var out := PackedInt32Array()
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			out.append(cz * Cfg.CELLS_PER_SIDE + cx)
	return out


## Sectores que el circulo puede tocar: como mucho cuatro.
func _sectors_near(centre: Vector3, radius: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for dz in [-radius, radius]:
		for dx in [-radius, radius]:
			var s := Cfg.sector_at(centre + Vector3(dx, 0, dz))
			if s >= 0 and not out.has(s):
				out.append(s)
	var c := Cfg.sector_at(centre)
	if c >= 0 and not out.has(c):
		out.append(c)
	return out


## Busca cultivos dentro del cono. Devuelve ids ordenados de cerca a lejos y
## como maximo `limit`. Cualquier sector con cultivo en pie: se recoge por
## donde se pise, no por orden de sectores.
func query_cone(origin: Vector3, forward: Vector3, reach: float, cone_deg: float, limit: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	var dists := PackedFloat32Array()
	var cos_lim := cos(deg_to_rad(cone_deg))
	var close := reach * Cfg.CLOSE_CLEAN
	var fwd := Vector3(forward.x, 0, forward.z)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var reach2 := reach * reach

	for s in _sectors_near(origin, reach):
		if alive_count[s] == 0:
			continue
		var bucket: Array[PackedInt32Array] = cells[s]
		for cell in _cells_near(s, origin, reach):
			for id in bucket[cell]:
				var d := crop_pos[id] - origin
				d.y = 0.0
				var l2 := d.length_squared()
				if l2 > reach2:
					continue
				var l := sqrt(l2)
				if l > close:
					if l < 0.0001 or fwd.dot(d / l) < cos_lim:
						continue
				found.append(id)
				dists.append(l)

	if found.size() <= limit:
		_sort_by(found, dists)
		return found
	# Ordena y recorta: lo mas cercano primero, que es lo que el jugador espera.
	_sort_by(found, dists)
	return found.slice(0, limit)


## Cultivos en pie de un sector asignado dentro de un rectangulo (coordenadas
## de mundo). Es la consulta de las maquinas: su cabezal es una franja, no un
## cono. Misma rejilla, mismo coste acotado.
func query_rect(s: int, x0: float, x1: float, z0: float, z1: float, limit := 9999) -> PackedInt32Array:
	var out := PackedInt32Array()
	if s < 0 or sector_state[s] != 1:
		return out
	var centre := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	var radius := maxf(x1 - x0, z1 - z0) * 0.75
	var bucket: Array[PackedInt32Array] = cells[s]
	for cell in _cells_near(s, centre, radius):
		for id in bucket[cell]:
			var p := crop_pos[id]
			if p.x >= x0 and p.x <= x1 and p.z >= z0 and p.z <= z1:
				out.append(id)
				if out.size() >= limit:
					return out
	return out


## Insercion por distancia. Las listas son de unas pocas decenas como mucho,
## asi que una insercion simple gana a construir objetos para ordenar.
func _sort_by(ids: PackedInt32Array, ds: PackedFloat32Array) -> void:
	for i in range(1, ids.size()):
		var id := ids[i]
		var d := ds[i]
		var j := i - 1
		while j >= 0 and ds[j] > d:
			ids[j + 1] = ids[j]
			ds[j + 1] = ds[j]
			j -= 1
		ids[j + 1] = id
		ds[j + 1] = d


## Arranca un cultivo. O(1): intercambio con la ultima ranura visible del
## MultiMesh del sector y con el ultimo del cubo de su celda.
## Es la unica puerta por la que desaparece un cultivo, igual que startRegrow
## en la version HTML, asi que el contador cuadra siempre.
func reap(id: int) -> bool:
	if crop_alive[id] == 0:
		return false
	var s := id / Cfg.CROPS_PER_SECTOR
	crop_alive[id] = 0

	# --- MultiMesh
	var slot: int = crop_slot[id]
	var last := alive_count[s] - 1
	var sc: PackedInt32Array = slot_crop[s]
	var moved := sc[last]
	if moved != id:
		var xf := _xform(moved)
		mm[s].set_instance_transform(slot, xf)
		mm_far[s].set_instance_transform(slot, xf)
		sc[slot] = moved
		crop_slot[moved] = slot
	sc[last] = id
	slot_crop[s] = sc
	crop_slot[id] = -1
	var era_dorada := _dor_slot.has(id)
	if era_dorada:
		_pon_dorada(id)
	alive_count[s] = last
	mm[s].visible_instance_count = last
	mm_far[s].visible_instance_count = last

	# --- cubo de la celda
	var bucket: Array[PackedInt32Array] = cells[s]
	var cell: int = crop_cell[id]
	var arr := bucket[cell]
	var at: int = crop_at[id]
	var tail := arr.size() - 1
	if at != tail:
		var tail_id := arr[tail]
		arr[at] = tail_id
		crop_at[tail_id] = at
	arr.remove_at(tail)
	bucket[cell] = arr

	# --- hueco en la tierra
	var hm := holes_mm[s]
	var hn := hm.visible_instance_count
	if hn < hm.instance_count:
		var b := Basis(Vector3.UP, crop_yaw[id]).scaled(Vector3.ONE * crop_scl[id])
		hm.set_instance_transform(hn, Transform3D(b, crop_pos[id] + Vector3(0, 0.012, 0)))
		hm.visible_instance_count = hn + 1

	var harvested := Cfg.CROPS_PER_SECTOR - alive_count[s]
	sector_progress.emit(s, harvested)
	if alive_count[s] == 0:
		sector_completed.emit(s)
	if era_dorada:
		dorada_cogida.emit(crop_pos[id])
	return true


func harvested_in(s: int) -> int:
	return Cfg.CROPS_PER_SECTOR - alive_count[s]


func field_percent() -> float:
	var total := 0
	for s in Cfg.SECTORS:
		total += Cfg.CROPS_PER_SECTOR - alive_count[s]
	return float(total) / Cfg.CROPS_TOTAL * 100.0


# ----------------------------------------------------------------- guardado ---

## 3600 bits = 450 bytes. Antes se guardaban posicion y rotacion de cada
## cultivo: 183 KB para datos que la semilla ya determina.
func alive_mask() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize((Cfg.CROPS_TOTAL + 7) / 8)
	out.fill(0)
	for id in Cfg.CROPS_TOTAL:
		if crop_alive[id] == 1:
			out[id >> 3] |= 1 << (id & 7)
	return out


## Una partida guardada con un campo mas pequeno (gv sectores por lado) se
## coloca en el campo nuevo: pegada al borde sur, que es donde esta el patio, y
## centrada de este a oeste. Asi las coordenadas del mundo en X no cambian y en
## Z se desplazan lo mismo que el patio. Lo que no existia queda en pie y
## cerrado. Devuelve { states, mask, dz } o {} si la mascara no es de 140 por
## sector (partidas de antes de los 14 por surco: se empieza de cero).
static func migrar_cuadricula(states: PackedByteArray, mask: PackedByteArray, gv: int) -> Dictionary:
	var por := Cfg.CROPS_PER_SECTOR
	if gv >= Cfg.GRID or mask.size() != (gv * gv * por + 7) / 8:
		return {}
	var ns := PackedByteArray()
	ns.resize(Cfg.SECTORS)
	ns.fill(0)
	var nm := PackedByteArray()
	nm.resize((Cfg.CROPS_TOTAL + 7) / 8)
	nm.fill(0xFF)
	var dx := (Cfg.GRID - gv) / 2
	for s in gv * gv:
		var t := (s / gv) * Cfg.GRID + (s % gv) + dx
		if s < states.size():
			ns[t] = states[s]
		for k in por:
			var oid := s * por + k
			if (mask[oid >> 3] & (1 << (oid & 7))) == 0:
				var nid := t * por + k
				nm[nid >> 3] &= ~(1 << (nid & 7))
	return { "states": ns, "mask": nm, "dz": -(Cfg.GRID - gv) * Cfg.SECTOR_SIZE * 0.5 }


func apply_mask(mask: PackedByteArray) -> void:
	# Partida de antes de los 14 por surco (100 por sector): se conserva lo
	# recogido de cada sector en proporcion, en vez de replantarlo todo
	# con los sectores marcados como acabados.
	const VIEJO := 100
	if mask.size() == (Cfg.SECTORS * VIEJO + 7) / 8 and Cfg.CROPS_PER_SECTOR != VIEJO:
		for s in Cfg.SECTORS:
			var h := 0
			for k in VIEJO:
				var oid := s * VIEJO + k
				if (mask[oid >> 3] & (1 << (oid & 7))) == 0:
					h += 1
			var muertas := roundi(float(h) / VIEJO * Cfg.CROPS_PER_SECTOR)
			for k in Cfg.CROPS_PER_SECTOR:
				crop_alive[s * Cfg.CROPS_PER_SECTOR + k] = 0 if k < muertas else 1
		_refill_from_alive()
		return
	if mask.size() != (Cfg.CROPS_TOTAL + 7) / 8:
		push_warning("mascara de tamano inesperado: %d" % mask.size())
		return
	for id in Cfg.CROPS_TOTAL:
		crop_alive[id] = 1 if (mask[id >> 3] & (1 << (id & 7))) != 0 else 0
	_refill_from_alive()


## Vuelve a plantar todo el campo y lo deja cerrado: «Nueva cosecha».
func replantar() -> void:
	crop_alive.fill(1)
	sector_state.fill(0)
	_refill_from_alive()


## Reconstruye MultiMeshes, huecos y rejilla desde el bitmask. Se llama una
## vez al cargar, no por fotograma.
func _refill_from_alive() -> void:
	for s in Cfg.SECTORS:
		var sc := PackedInt32Array()
		sc.resize(Cfg.CROPS_PER_SECTOR)
		var n := 0
		var hm := holes_mm[s]
		var hn := 0
		for i in Cfg.CROPS_PER_SECTOR:
			var id := s * Cfg.CROPS_PER_SECTOR + i
			if crop_alive[id] == 1:
				var xf := _xform(id)
				mm[s].set_instance_transform(n, xf)
				mm_far[s].set_instance_transform(n, xf)
				sc[n] = id
				crop_slot[id] = n
				n += 1
			else:
				crop_slot[id] = -1
				var b := Basis(Vector3.UP, crop_yaw[id]).scaled(Vector3.ONE * crop_scl[id])
				hm.set_instance_transform(hn, Transform3D(b, crop_pos[id] + Vector3(0, 0.012, 0)))
				hn += 1
		# Las ranuras muertas van al final, en cualquier orden.
		var w := n
		for i in Cfg.CROPS_PER_SECTOR:
			var id := s * Cfg.CROPS_PER_SECTOR + i
			if crop_alive[id] == 0:
				sc[w] = id
				w += 1
		slot_crop[s] = sc
		alive_count[s] = n
		mm[s].visible_instance_count = n
		mm_far[s].visible_instance_count = n
		hm.visible_instance_count = hn
	_rebuild_cells()
	for s in Cfg.SECTORS:
		_paint_frame(s)
	_refrescar_doradas()
