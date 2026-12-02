extends Node3D
class_name Deposit
## El Granero: nave agricola en el patio de la granja, con interior de verdad.
##
## El origen del nodo es el punto de recepcion, justo dentro del porton: ahi se
## vacia la carga (a mano o desde una maquina) y de ahi parte la pila. La nave
## se extiende hacia -Z; el porton mira a +Z, hacia la portera del campo.
##
## Lo almacenado se ve sin numeros: primero crece un monton conico en la
## recepcion, y cuando el monton llega a su tope se van llenando los palots
## apilados contra las paredes. Las plantas de procesado lo vacian al reves.

const Build := preload("res://src/Build.gd")

const OPEN_RADIUS := 9.0
const ANCHO := 9.0            ## luz de la nave (X)
const FONDO := 12.0           ## largo de la nave (Z), desde el porton hacia atras
const ALERO := 4.4            ## altura de las paredes
const CUMBRE := 2.3           ## lo que sube el tejado sobre el alero
const PUERTA_W := 4.6
const PUERTA_H := 3.8
const MURO := 0.14

const PILA_MAX := 260         ## zanahorias del monton de recepcion
const POR_PALOT := 25         ## zanahorias que representa cada palot lleno
const PALOT := Vector3(0.95, 0.78, 1.15)
const PALOT_VIS := 18         ## zanahorias dibujadas en cada palot

var door_l: Node3D
var door_r: Node3D
var _pile_mm: MultiMesh
var _bins_mm: MultiMesh
var _bins: Array[Vector3] = []   ## centro de cada palot, en orden de llenado
var _open := 0.0
var _bump := 0.0
var _wobble := 0.0                ## coletazo de los portones al recibir cosecha
var _stock := 0
var _shown := 0.0                 ## el monton crece suave, no a saltos
var _cuerpo: Node3D               ## toda la obra: lo que tiembla al recibir
var _bascula: Label3D             ## visor de la bascula: el peso de la ultima entrega


func _ready() -> void:
	_cuerpo = Node3D.new()
	_cuerpo.name = "Obra"
	add_child(_cuerpo)
	_build_shell()
	_build_roof()
	_build_doors()
	_build_interior()
	_build_silo()
	_build_collision()
	# Cientos de piezas -> una malla por material: de ~600 dibujados a ~12.
	Build.fusionar(_cuerpo)
	Build.fusionar(door_l)
	Build.fusionar(door_r)


# ------------------------------------------------------------------ obra ---

func _zc() -> float:
	return -FONDO * 0.5 + 0.5


func _build_shell() -> void:
	var A := Assets
	var zc := _zc()
	var frente := 0.5
	# Solera interior y explanada de hormigon delante del porton.
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(ANCHO - 0.1, 0.05, FONDO - 0.1)), A.concrete_mat, Vector3(0, 0.025, zc)))
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(PUERTA_W + 2.4, 0.05, 4.6)), A.concrete_mat, Vector3(0, 0.022, frente + 2.3)))

	# Zocalo de hormigon alrededor, un poco volado sobre las tablas.
	var zh := 0.55
	for sx in [-1.0, 1.0]:
		_cuerpo.add_child(Build.mi(Build.caja(Vector3(MURO + 0.12, zh, FONDO + 0.12)), A.concrete_mat, Vector3(sx * ANCHO * 0.5, zh * 0.5, zc)))
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(ANCHO + 0.12, zh, MURO + 0.12)), A.concrete_mat, Vector3(0, zh * 0.5, frente - FONDO)))
	var lado_w := (ANCHO - PUERTA_W) * 0.5
	for sx in [-1.0, 1.0]:
		_cuerpo.add_child(Build.mi(Build.caja(Vector3(lado_w, zh, MURO + 0.12)), A.concrete_mat, Vector3(sx * (PUERTA_W * 0.5 + lado_w * 0.5), zh * 0.5, frente)))

	# Paredes de tablas verticales sobre el zocalo.
	var ph := ALERO - zh
	var py := zh + ph * 0.5
	for sx in [-1.0, 1.0]:
		var lado := Build.mi(Build.panel_tablas(FONDO, ph, MURO, 30, 11), A.wood_mat, Vector3(sx * ANCHO * 0.5, py, zc), Vector3(0, PI * 0.5, 0))
		_cuerpo.add_child(lado)
	_cuerpo.add_child(Build.mi(Build.panel_tablas(ANCHO, ph, MURO, 22, 12), A.wood_mat, Vector3(0, py, frente - FONDO)))
	for sx in [-1.0, 1.0]:
		_cuerpo.add_child(Build.mi(Build.panel_tablas(lado_w, ph, MURO, 6, 13), A.wood_mat, Vector3(sx * (PUERTA_W * 0.5 + lado_w * 0.5), py, frente)))
	# Dintel sobre el porton.
	var dh := ALERO - PUERTA_H
	_cuerpo.add_child(Build.mi(Build.panel_tablas_h(PUERTA_W, dh, MURO, 2), A.wood_mat, Vector3(0, PUERTA_H + dh * 0.5, frente)))

	# Hastiales: triangulo de tablas en los dos frentes.
	for zz in [frente, frente - FONDO]:
		var tri := PrismMesh.new()
		tri.size = Vector3(ANCHO, CUMBRE, MURO)
		_cuerpo.add_child(Build.mi(tri, A.wood_mat, Vector3(0, ALERO + CUMBRE * 0.5, zz)))
	# Ventilacion en el hastial del frente: rejilla oscura con marco naranja.
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(1.1, 0.56, 0.06)), A.plastic_light_mat, Vector3(0, ALERO + 1.3, frente + 0.08)))
	for k in 3:
		_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.94, 0.07, 0.07)), A.steel_dark_mat, Vector3(0, ALERO + 1.15 + k * 0.15, frente + 0.12)))

	# Pilastras naranjas en las esquinas y marco del porton.
	for sx in [-1.0, 1.0]:
		for zz in [frente, frente - FONDO]:
			_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.22, ALERO, 0.22)), A.plastic_light_mat, Vector3(sx * ANCHO * 0.5, ALERO * 0.5, zz)))
		_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.16, PUERTA_H, 0.2)), A.plastic_light_mat, Vector3(sx * PUERTA_W * 0.5, PUERTA_H * 0.5, frente + 0.02)))
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(PUERTA_W + 0.16, 0.16, 0.2)), A.plastic_light_mat, Vector3(0, PUERTA_H, frente + 0.02)))

	# Ventanas laterales: marco blanco, vidrio oscuro, travesano.
	for sx in [-1.0, 1.0]:
		for zz in [zc + 2.6, zc - 2.6]:
			var x: float = sx * (ANCHO * 0.5 + 0.06)
			_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.08, 1.05, 1.55)), A.plastic_mat, Vector3(x, 2.75, zz)))
			_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.1, 0.85, 1.35)), A.steel_dark_mat, Vector3(x + sx * 0.01, 2.75, zz)))
			_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.12, 0.06, 1.4)), A.plastic_mat, Vector3(x + sx * 0.02, 2.75, zz)))
			_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.2, 0.07, 1.7)), A.plastic_light_mat, Vector3(x + sx * 0.04, 2.2, zz)))

	# Rotulo en el hastial, por encima del carril: chapa naranja, letras blancas.
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(2.9, 0.5, 0.06)), A.plastic_light_mat, Vector3(0, ALERO + 0.42, frente + 0.1)))
	var rot := Label3D.new()
	rot.text = "GRANERO"
	rot.font = Cfg.fuente("Black")
	rot.font_size = 72
	rot.pixel_size = 0.0042
	rot.outline_size = 10
	rot.outline_modulate = Color(0.62, 0.22, 0.03)
	rot.modulate = Color(1, 1, 1)
	rot.position = Vector3(0, ALERO + 0.42, frente + 0.135)
	rot.double_sided = false
	Build.encajar(rot, 2.9, 0.5)
	_cuerpo.add_child(rot)


func _build_roof() -> void:
	var A := Assets
	var zc := _zc()
	var vuelo := 0.5
	var ang := atan2(CUMBRE, ANCHO * 0.5)
	var largo := (ANCHO * 0.5 + vuelo) / cos(ang)
	var cumbre := Vector3(0, ALERO + CUMBRE + 0.05, zc)
	for sx in [-1.0, 1.0]:
		var dir := Vector3(sx * cos(ang), -sin(ang), 0)
		var piv := Node3D.new()
		piv.position = cumbre + dir * largo * 0.5
		piv.rotation.z = -sx * ang
		_cuerpo.add_child(piv)
		piv.add_child(Build.mi(Build.chapa(FONDO + 0.9, largo, 0.26, 0.035), A.galv_mat, Vector3.ZERO, Vector3(0, PI * 0.5, 0)))
		# Canalon y bajantes en el alero.
		var borde := cumbre + dir * largo
		_cuerpo.add_child(Build.mi(Build.canalon(FONDO + 0.9, 0.085), A.plastic_mat, borde + Vector3(sx * 0.04, -0.07, 0), Vector3(0, PI * 0.5, 0)))
		for zz in [0.62, 0.38 - FONDO]:
			_cuerpo.add_child(Build.mi(Build.tubo(0.055, borde.y - 0.1, 8), A.plastic_mat, Vector3(borde.x - sx * 0.06, (borde.y - 0.1) * 0.5, zz)))
	# Caballete de cumbrera.
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.36, 0.14, FONDO + 0.95)), A.steel_dark_mat, cumbre + Vector3(0, 0.03, 0)))
	# Aireador en la cumbre.
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.7, 0.4, 2.2)), A.galv_mat, cumbre + Vector3(0, 0.2, 0)))
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.95, 0.06, 2.5)), A.steel_dark_mat, cumbre + Vector3(0, 0.42, 0)))


func _build_doors() -> void:
	var A := Assets
	# Carril de los portones correderos, por fuera, sobre el hueco.
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(PUERTA_W * 2.0 + 0.4, 0.12, 0.12)), A.steel_dark_mat, Vector3(0, PUERTA_H + 0.18, 0.68)))
	for side in [-1.0, 1.0]:
		var hoja := Node3D.new()
		hoja.position = Vector3(side * PUERTA_W * 0.25, 0, 0.74)
		add_child(hoja)
		var w := PUERTA_W * 0.5 + 0.05
		hoja.add_child(Build.mi(Build.panel_tablas(w, PUERTA_H - 0.06, 0.08, 8, 21 + int(side)), A.wood_mat, Vector3(0, PUERTA_H * 0.5, 0)))
		# Cruz de San Andres naranja: la marca de un porton de granero.
		var diag := sqrt(w * w + PUERTA_H * PUERTA_H) * 0.92
		var a := atan2(PUERTA_H, w)
		for s2 in [-1.0, 1.0]:
			hoja.add_child(Build.mi(Build.caja(Vector3(diag, 0.14, 0.05)), A.plastic_light_mat, Vector3(0, PUERTA_H * 0.5, 0.06), Vector3(0, 0, s2 * a)))
		for yy in [0.2, PUERTA_H - 0.2]:
			hoja.add_child(Build.mi(Build.caja(Vector3(w, 0.16, 0.06)), A.plastic_light_mat, Vector3(0, yy, 0.06)))
		# Rodaduras sobre el carril.
		for xx in [-w * 0.32, w * 0.32]:
			hoja.add_child(Build.mi(Build.caja(Vector3(0.14, 0.22, 0.1)), A.steel_dark_mat, Vector3(xx, PUERTA_H + 0.08, -0.02)))
		# Las hojas cierran el hueco: con el porton cerrado no se pasa.
		Build.solido(hoja, Vector3(w, PUERTA_H, 0.2), Vector3(0, PUERTA_H * 0.5, 0))
		if side < 0.0:
			door_l = hoja
		else:
			door_r = hoja


func _build_interior() -> void:
	var A := Assets
	var zc := _zc()
	# Cerchas de celosia vistas y correa de cumbrera.
	var n := 5
	for i in n:
		var z := 0.5 - FONDO * (i + 0.5) / n
		_cuerpo.add_child(Build.mi(Build.cercha(ANCHO - MURO, CUMBRE - 0.18, 6, 0.11), A.wood_warm_mat, Vector3(0, ALERO - 0.02, z)))
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.12, 0.16, FONDO)), A.wood_warm_mat, Vector3(0, ALERO + CUMBRE - 0.25, zc)))

	# Luz calida colgada de las cerchas, con su pantalla.
	for z in [-2.6, -8.2]:
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.86, 0.66)
		luz.light_energy = 1.5
		luz.omni_range = 9.0
		luz.shadow_enabled = false
		luz.position = Vector3(0, ALERO - 0.45, z)
		add_child(luz)
		_cuerpo.add_child(Build.mi(Build.tubo(0.012, 0.9, 4, false), A.steel_dark_mat, Vector3(0, ALERO - 0.05, z)))
		var pantalla := CylinderMesh.new()
		pantalla.top_radius = 0.08; pantalla.bottom_radius = 0.34; pantalla.height = 0.22; pantalla.radial_segments = 14
		_cuerpo.add_child(Build.mi(pantalla, A.steel_dark_mat, Vector3(0, ALERO - 0.55, z)))
		var bombilla := SphereMesh.new()
		bombilla.radius = 0.09; bombilla.height = 0.18; bombilla.radial_segments = 8; bombilla.rings = 4
		var bm := StandardMaterial3D.new()
		bm.emission_enabled = true
		bm.emission = Color(1.0, 0.85, 0.6)
		bm.emission_energy_multiplier = 3.0
		bm.albedo_color = Color(1.0, 0.95, 0.85)
		_cuerpo.add_child(Build.mi(bombilla, bm, Vector3(0, ALERO - 0.66, z)))

	# Palots contra las paredes: dos filas laterales y una al fondo, dos alturas.
	var palot := Build.cajon(PALOT.x, PALOT.y, PALOT.z)
	var pos_x := ANCHO * 0.5 - MURO - PALOT.x * 0.5 - 0.06
	var base: Array[Vector3] = []
	for k in 8:
		for sx in [-1.0, 1.0]:
			base.append(Vector3(sx * pos_x, 0, -2.2 - k * 1.2))
	for k in 5:
		base.append(Vector3(-2.4 + k * 1.2, 0, 0.5 - FONDO + MURO + PALOT.x * 0.5 + 0.06))
	# Orden de llenado: el piso de abajo entero, luego el de arriba; dentro de
	# cada piso del fondo hacia el porton, que es como se llena un almacen.
	base.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	for piso in 2:
		for p in base:
			_bins.append(p + Vector3(0, PALOT.y * 0.5 + piso * (PALOT.y + 0.04), 0))
	var cajas := MultiMesh.new()
	cajas.transform_format = MultiMesh.TRANSFORM_3D
	cajas.mesh = palot
	cajas.instance_count = _bins.size()
	for i in _bins.size():
		var p := _bins[i]
		var giro := 0.0 if absf(p.x) > 3.0 else PI * 0.5
		cajas.set_instance_transform(i, Transform3D(Basis(Vector3.UP, giro + (i % 3 - 1) * 0.02), p))
	var ci := MultiMeshInstance3D.new()
	ci.multimesh = cajas
	ci.material_override = A.wood_warm_mat
	ci.name = "Palots"
	add_child(ci)

	# Zanahorias de los palots: PALOT_VIS por palot, en orden de llenado.
	_bins_mm = MultiMesh.new()
	_bins_mm.transform_format = MultiMesh.TRANSFORM_3D
	_bins_mm.mesh = Assets.carrot_loose_mesh
	_bins_mm.instance_count = _bins.size() * PALOT_VIS
	_bins_mm.visible_instance_count = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for b in _bins.size():
		var c := _bins[b]
		var lado_largo := absf(c.x) > 3.0
		for k in PALOT_VIS:
			var u := rng.randf_range(-0.36, 0.36)
			var v := rng.randf_range(-0.30, 0.30)
			# Colmado: mas alto en el centro, como cae el genero.
			var colmo := 0.11 * (1.0 - (u * u / 0.13 + v * v / 0.09))
			var off := Vector3(v, PALOT.y * 0.5 - 0.1 + colmo + rng.randf_range(0.0, 0.08), u) if lado_largo else Vector3(u, PALOT.y * 0.5 - 0.1 + colmo + rng.randf_range(0.0, 0.08), v)
			var bas := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.35, 0.35))
			_bins_mm.set_instance_transform(b * PALOT_VIS + k, Transform3D(bas.scaled(Vector3.ONE * rng.randf_range(1.15, 1.45)), c + off))
	var bi := MultiMeshInstance3D.new()
	bi.multimesh = _bins_mm
	bi.name = "Genero"
	add_child(bi)

	# Monton de recepcion: cono que se llena por capas desde abajo.
	_pile_mm = MultiMesh.new()
	_pile_mm.transform_format = MultiMesh.TRANSFORM_3D
	_pile_mm.mesh = Assets.carrot_loose_mesh
	_pile_mm.instance_count = PILA_MAX
	_pile_mm.visible_instance_count = 0
	var radio := 1.05
	var alto := 0.66
	for i in PILA_MAX:
		var f := float(i) / PILA_MAX
		# Lo que cabe por debajo de y en un cono crece como 1-(1-y/H)^3: se
		# invierte para que cada zanahoria caiga a la altura que le toca.
		var y := alto * (1.0 - pow(1.0 - f, 1.0 / 3.0))
		var r := radio * (1.0 - y / alto) * sqrt(rng.randf())
		var a := i * 2.39996 + rng.randf_range(-0.3, 0.3)
		var p := Vector3(cos(a) * r, y + 0.06, -3.1 + sin(a) * r * 0.85)
		# Tumbada, con la punta hacia fuera y abajo: el angulo de reposo.
		var bas := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.35, 0.35))
		_pile_mm.set_instance_transform(i, Transform3D(bas.scaled(Vector3.ONE * rng.randf_range(1.6, 2.0)), p))
	var pi := MultiMeshInstance3D.new()
	pi.multimesh = _pile_mm
	pi.name = "Monton"
	add_child(pi)

	# Carretilla de mano y bascula junto al monton: dicen "aqui se trabaja".
	# Bascula de plataforma: chapa con filo naranja, columna y visor inclinado.
	_cuerpo.add_child(Build.mi(Build.caja_bisel(Vector3(1.2, 0.08, 1.2), 0.03), A.steel_dark_mat, Vector3(2.2, 0.05, -0.9)))
	# Visor de la bascula: digitos ambar sobre la chapa.
	_bascula = Label3D.new()
	_bascula.text = "0.0 kg"
	_bascula.font = Cfg.fuente("Black")
	_bascula.font_size = 40
	_bascula.pixel_size = 0.0032
	_bascula.modulate = Color(1.0, 0.72, 0.2)
	_bascula.position = Vector3(2.2, 0.12, -0.9)
	_bascula.rotation.x = -PI * 0.5
	add_child(_bascula)
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(1.24, 0.03, 0.05)), A.plastic_light_mat, Vector3(2.2, 0.1, -0.29)))
	_cuerpo.add_child(Build.mi(Build.tubo(0.035, 1.0, 8), A.steel_dark_mat, Vector3(2.2, 0.55, -1.46)))
	_cuerpo.add_child(Build.mi(Build.caja_bisel(Vector3(0.36, 0.24, 0.1), 0.03), A.plastic_mat, Vector3(2.2, 1.1, -1.42), Vector3(-0.45, 0, 0)))
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.28, 0.14, 0.02)), A.steel_dark_mat, Vector3(2.2, 1.11, -1.37), Vector3(-0.45, 0, 0)))
	# Raya amarilla de pasillo desde el porton.
	for sx in [-1.0, 1.0]:
		_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.08, 0.01, 6.5)), A.plastic_light_mat, Vector3(sx * 1.25, 0.056, -3.0)))
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(1.0, 0.14, 1.2)), A.wood_warm_mat, Vector3(-2.3, 0.08, -0.9)))
	_cuerpo.add_child(Build.mi(Build.cajon(0.62, 0.34, 0.44), A.wood_warm_mat, Vector3(-2.3, 0.32, -0.9)))
	_cuerpo.add_child(Build.mi(Build.cajon(0.62, 0.34, 0.44), A.wood_warm_mat, Vector3(-2.25, 0.67, -0.88), Vector3(0, 0.12, 0)))


func _build_silo() -> void:
	var A := Assets
	var c := Vector3(ANCHO * 0.5 + 2.6, 0, _zc() - 2.0)
	_cuerpo.add_child(Build.mi(Build.caja(Vector3(4.6, 0.3, 4.6)), A.concrete_mat, c + Vector3(0, 0.15, 0)))
	_cuerpo.add_child(Build.mi(Build.tubo(1.9, 7.2, 22), A.galv_mat, c + Vector3(0, 0.3 + 3.6, 0)))
	# Aros de refuerzo cada metro: la chapa del silo se lee curvada.
	for k in 7:
		_cuerpo.add_child(Build.mi(Build.tubo(1.93, 0.06, 22, false), A.steel_dark_mat, c + Vector3(0, 0.9 + k * 1.0, 0)))
	var techo := CylinderMesh.new()
	techo.top_radius = 0.15; techo.bottom_radius = 2.1; techo.height = 1.25; techo.radial_segments = 22
	_cuerpo.add_child(Build.mi(techo, A.plastic_mat, c + Vector3(0, 7.5 + 0.62, 0)))
	_cuerpo.add_child(Build.mi(Build.tubo(0.28, 0.4, 10), A.plastic_light_mat, c + Vector3(0, 8.9, 0)))
	# Escalera de gato con aros de proteccion.
	var ex := c + Vector3(-1.98, 0, 0.0)
	for sz in [-0.22, 0.22]:
		_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.05, 7.4, 0.05)), A.steel_dark_mat, ex + Vector3(0, 3.9, sz)))
	for k in 22:
		_cuerpo.add_child(Build.mi(Build.caja(Vector3(0.04, 0.04, 0.44)), A.steel_dark_mat, ex + Vector3(0, 0.5 + k * 0.33, 0)))
	# Tubo de carga del silo al granero.
	_cuerpo.add_child(Build.mi(Build.tubo(0.16, 3.4, 10), A.plastic_light_mat, c + Vector3(-2.2, 6.6, 0), Vector3(0, 0, 1.05)))


func _build_collision() -> void:
	var zc := _zc()
	var frente := 0.5
	var lado_w := (ANCHO - PUERTA_W) * 0.5
	var cajas := [
		[Vector3(MURO + 0.12, 4.0, FONDO), Vector3(-ANCHO * 0.5, 2.0, zc)],
		[Vector3(MURO + 0.12, 4.0, FONDO), Vector3(ANCHO * 0.5, 2.0, zc)],
		[Vector3(ANCHO, 4.0, MURO + 0.12), Vector3(0, 2.0, frente - FONDO)],
		[Vector3(lado_w, 4.0, MURO + 0.12), Vector3(-(PUERTA_W * 0.5 + lado_w * 0.5), 2.0, frente)],
		[Vector3(lado_w, 4.0, MURO + 0.12), Vector3(PUERTA_W * 0.5 + lado_w * 0.5, 2.0, frente)],
		# Filas de palots: no se atraviesan.
		[Vector3(PALOT.x, 1.6, 9.8), Vector3(-(ANCHO * 0.5 - MURO - PALOT.x * 0.5), 0.8, -6.4)],
		[Vector3(PALOT.x, 1.6, 9.8), Vector3(ANCHO * 0.5 - MURO - PALOT.x * 0.5, 0.8, -6.4)],
		[Vector3(6.2, 1.6, PALOT.x), Vector3(0, 0.8, frente - FONDO + MURO + PALOT.x * 0.5)],
		# Silo.
		[Vector3(4.0, 8.0, 4.0), Vector3(ANCHO * 0.5 + 2.6, 4.0, zc - 2.0)],
	]
	var body := StaticBody3D.new()
	body.name = "Muros"
	for c in cajas:
		var sh := BoxShape3D.new()
		sh.size = c[0]
		var col := CollisionShape3D.new()
		col.shape = sh
		col.position = c[1]
		body.add_child(col)
	add_child(body)


# ------------------------------------------------------------- servicio ---

func near(p: Vector3) -> bool:
	return p.distance_to(global_position) <= Cfg.DUMP_RADIUS


## Donde cae la carga dentro de la nave: encima del monton de recepcion.
func punto_pila() -> Vector3:
	return global_position + Vector3(0.0, 0.8, -3.1)


## Punto delante del porton donde descargan las maquinas.
func unload_point() -> Vector3:
	return global_position + Vector3(0, 0, 5.0)


## Llegada de cosecha: la bascula marca el peso y el granero da el golpe.
## El recuento lo lleva Farm (set_stock).
func receive(n: int) -> void:
	_bump = 1.0
	_wobble = 1.0
	if _bascula:
		_bascula.text = "%.1f kg" % (n * Cfg.KG_ZANAHORIA)


## Cuanto hay almacenado: lo dibujan el monton y los palots.
func set_stock(n: int) -> void:
	_stock = clampi(n, 0, Cfg.ALMACEN)


func stock_shown() -> int:
	return int(_shown)


func tick(dt: float, player_pos: Vector3) -> void:
	var want := 1.0 if player_pos.distance_to(global_position + Vector3(0, 0, 1.0)) < OPEN_RADIUS else 0.0
	_open = move_toward(_open, want, dt * 1.6)
	var e := _open * _open * (3.0 - 2.0 * _open)
	_bump = move_toward(_bump, 0.0, dt * 3.0)
	_wobble = move_toward(_wobble, 0.0, dt * 1.6)
	var flap := sin(_wobble * TAU * 2.5) * _wobble * 0.05
	# Correderas: cada hoja se va hacia su lado por fuera del muro.
	if door_l: door_l.position.x = -PUERTA_W * 0.25 - e * PUERTA_W * 0.52 - flap
	if door_r: door_r.position.x = PUERTA_W * 0.25 + e * PUERTA_W * 0.52 + flap
	_cuerpo.scale = Vector3.ONE * (1.0 + sin(_bump * PI) * 0.004)
	# El monton se acerca a lo almacenado a su paso: nunca salta.
	_shown = move_toward(_shown, float(_stock), maxf(40.0, absf(_stock - _shown) * 2.5) * dt)
	var s := int(_shown)
	_pile_mm.visible_instance_count = mini(s, PILA_MAX)
	var resto := maxi(s - PILA_MAX, 0)
	var llenos := mini(int(ceil(resto / float(POR_PALOT))), _bins.size())
	_bins_mm.visible_instance_count = llenos * PALOT_VIS
