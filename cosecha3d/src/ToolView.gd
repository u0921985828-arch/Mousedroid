extends Node3D
class_name ToolView
## La herramienta en la mano, con sus seis modelos y sus animaciones.
##
## Reparto de animacion, igual que en un juego de verdad:
##   * continuo y reactivo -> procedural en _process (balanceo, bob de paso,
##     vibracion de succion, retroceso). Una animacion enlatada aqui se nota
##     desacompasada del movimiento.
##   * discreto -> AnimationPlayer (cambio de herramienta, fogonazo).
##
## El vuelo de zanahorias es un pool en un MultiMesh aparte, en espacio de
## mundo: 48 ranuras, cero instanciacion durante la partida.

const Build := preload("res://src/Build.gd")
const FLY_SLOTS := 48
const FLY_TIME := 0.42

var level := 0
var personaje: Node3D                   ## en tercera persona las zanahorias vuelan a su mano
var _tercera := false
var nozzle := Vector3(0, 0, -0.45)      ## boca de la herramienta, local

var _model: Node3D
var _nozzle_marker: Marker3D
var _glow: OmniLight3D
var _anim: AnimationPlayer
var _rest := Vector3(0.26, -0.235, -0.52)

# --- estado de animacion procedural ---
var _t := 0.0
var _use_amt := 0.0                      ## 0..1, suavizado de "esta aspirando"
var _recoil := 0.0
var _bob_phase := 0.0
var _sway := Vector2.ZERO
var _spr_p := Vector3.ZERO               ## capa 3: muelle de impacto (desplazamiento)
var _spr_v := Vector3.ZERO               ##   y su velocidad; sobrepasa y vuelve
var _lag_acc := Vector3.ZERO             ## aceleracion del cuerpo en marco local (inercia)

# --- pool de zanahorias volando ---
var _fly_mm: MultiMesh
var _fly_from := PackedVector3Array()
var _fly_spin := PackedFloat32Array()
var _fly_t := PackedFloat32Array()        ## <0 = ranura libre
var _fly_next := 0


func _ready() -> void:
	_fly_from.resize(FLY_SLOTS)
	_fly_spin.resize(FLY_SLOTS)
	_fly_t.resize(FLY_SLOTS)
	for i in FLY_SLOTS:
		_fly_t[i] = -1.0

	_fly_mm = MultiMesh.new()
	_fly_mm.transform_format = MultiMesh.TRANSFORM_3D
	_fly_mm.mesh = Assets.carrot_mesh
	_fly_mm.instance_count = FLY_SLOTS
	_fly_mm.visible_instance_count = 0
	var fi := MultiMeshInstance3D.new()
	fi.multimesh = _fly_mm
	fi.name = "Volando"
	fi.top_level = true                  ## espacio de mundo, no sigue a la camara
	add_child(fi)

	_anim = AnimationPlayer.new()
	add_child(_anim)
	_build_anims()
	set_level(0, false)


# ------------------------------------------------------------------ modelos ---

func _mi(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = pos
	n.rotation = rot
	n.scale = scl
	# La herramienta en mano proyecta sombra al suelo (se ve al mirar abajo),
	# pero no recibe sombras: si no, su propia geometria se oscurece por dentro
	# y aparece una mancha de sombra en la mano aunque mires al horizonte.
	n.material_override = _sin_sombra(mat)
	return n


var _sin_sombra_cache := {}

func _sin_sombra(mat: Material) -> Material:
	if not (mat is StandardMaterial3D):
		return mat
	if not _sin_sombra_cache.has(mat):
		var copia := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		copia.disable_receive_shadows = true
		# Sin contorno de tinta: a esta distancia el halo oscuro se lee como una
		# sombra pegada a la pala. El sombreado en escalones ya da la forma.
		copia.next_pass = null
		_sin_sombra_cache[mat] = copia
	return _sin_sombra_cache[mat]


func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func _cyl(r: float, h: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


func _cone(r: float, h: float, sides := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r * 0.12
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


## Ropa del personaje: mano (guante o piel), muñeca (piel) y manga. Un
## material de cada, creado una vez y recoloreado en refresh_skin(): asi el
## cambio en el taller se ve al momento sin reconstruir el modelo. Se apuntan
## en la cache de _sin_sombra como ya tratados para que _mi no los copie.
var _piel: StandardMaterial3D
var _muneca: StandardMaterial3D
var _manga: StandardMaterial3D

## Tela comun de Assets (la misma trama que la ropa del espantapajaros), pero
## propia: se recolorea en vivo. La piel lleva menos trama y mas brillo.
func _ropa_mat(rough: float) -> StandardMaterial3D:
	var m := Assets.tela(Color.WHITE, true)
	m.roughness = rough
	if rough < 0.9:
		m.normal_scale = 0.08
	m.disable_receive_shadows = true
	_sin_sombra_cache[m] = m
	return m


func _piel_mat() -> StandardMaterial3D:
	if _piel == null:
		_piel = _ropa_mat(0.70)
		_colorear_ropa()
	return _piel


func _muneca_mat() -> StandardMaterial3D:
	if _muneca == null:
		_muneca = _ropa_mat(0.70)
		_colorear_ropa()
	return _muneca


func _manga_mat() -> StandardMaterial3D:
	if _manga == null:
		_manga = _ropa_mat(0.95)
		_colorear_ropa()
	return _manga


func _colorear_ropa() -> void:
	if _piel: _piel.albedo_color = Progreso.mano_color()
	if _muneca: _muneca.albedo_color = Progreso.piel_color()
	if _manga: _manga.albedo_color = Progreso.manga_color()


# ------------------------------------------------------------------ la mano ---
# Mano de verdad: dorso redondeado, cuatro dedos de dos falanges con su
# nudillo, pulgar de dos piezas, muñeca y manga con puño. Las falanges son
# capsulas tendidas entre dos puntos (_hueso), asi la postura se escribe como
# un esqueleto y no como cajas sueltas.

## Capsula de a a b (incluidas las puntas redondas) con radio r.
func _hueso(root: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var d := b - a
	var largo := d.length()
	if largo < 0.0001:
		return
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = largo + 2.0 * r
	cm.radial_segments = 10
	cm.rings = 3
	var n := MeshInstance3D.new()
	n.mesh = cm
	n.material_override = _sin_sombra(mat)
	var dir := d / largo
	var q := Quaternion(Vector3.UP, dir) if dir.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)
	n.transform = Transform3D(Basis(q), (a + b) * 0.5)
	root.add_child(n)


func _bola(root: Node3D, p: Vector3, r: float, mat: Material) -> void:
	var s := SphereMesh.new()
	s.radius = r; s.height = r * 2.0; s.radial_segments = 10; s.rings = 5
	root.add_child(_mi(s, mat, p))


## Muñeca y manga desde `w` (muñeca) hacia atras y abajo, con el puño de la manga.
func _antebrazo(root: Node3D, w: Vector3) -> void:
	var codo := w + Vector3(0.030, -0.040, 0.200)
	_hueso(root, w, w + (codo - w) * 0.18, 0.024, _muneca_mat())
	var c0 := w + (codo - w) * 0.16
	_hueso(root, c0, codo, 0.033, _manga_mat())
	var puno := TorusMesh.new()
	puno.inner_radius = 0.026; puno.outer_radius = 0.038; puno.rings = 14; puno.ring_segments = 8
	var pn := _mi(puno, _manga_mat(), c0)
	pn.basis = Basis(Quaternion(Vector3.UP, (codo - w).normalized()))
	root.add_child(pn)


## Mano abierta, palma abajo, relajada: como la de una foto. Cuatro dedos de
## tres falanges, algo separados y curvados hacia abajo, con su uña; dorso que
## se ensancha hacia los nudillos, pulgar largo con su almohadilla y muñeca fina.
func _mano_abierta(root: Node3D) -> void:
	var m := _piel_mat()
	var una := _color(Color(0.96, 0.82, 0.76), 0.0, 0.35)
	# Dorso y palma: dos elipsoides que se funden, sin aristas de caja.
	var pal := SphereMesh.new()
	pal.radius = 1.0; pal.height = 2.0; pal.radial_segments = 16; pal.rings = 8
	var p1n := _mi(pal, m, Vector3(0.002, 0.000, -0.052))
	p1n.scale = Vector3(0.043, 0.0125, 0.040)
	root.add_child(p1n)
	var p2n := _mi(pal, m, Vector3(0.002, -0.001, -0.016))
	p2n.scale = Vector3(0.032, 0.0125, 0.032)
	root.add_child(p2n)
	# Almohadilla del pulgar, bajo la palma.
	var thn := _mi(pal, m, Vector3(-0.025, -0.008, -0.030))
	thn.scale = Vector3(0.017, 0.011, 0.028)
	root.add_child(thn)
	# indice, corazon, anular, meñique: x del nudillo, largos de las tres falanges.
	var xs := [-0.0315, -0.0105, 0.0105, 0.0315]
	var falanges := [[0.038, 0.023, 0.019], [0.042, 0.026, 0.020], [0.039, 0.024, 0.019], [0.031, 0.018, 0.016]]
	var abre := [-0.20, -0.06, 0.08, 0.26]            # separacion lateral, rad
	var curva := [0.13, 0.17, 0.21, 0.26]             # cuanto se doblan hacia abajo
	for f in 4:
		var k := Vector3(xs[f], 0.000, -0.080 + (0.004 if f == 3 else 0.0) + (-0.002 if f == 1 else 0.0))
		_bola(root, k + Vector3(0, 0.003, 0), 0.0098, m)
		var p := k
		var cabeceo := 0.10
		var radios := [0.0088, 0.0079, 0.0071]
		for j in 3:
			cabeceo += float(curva[f]) * (0.55 + 0.45 * j)
			var d := Vector3(sin(float(abre[f])), -sin(cabeceo), -cos(cabeceo) * cos(float(abre[f]))).normalized()
			var q := p + d * float(falanges[f][j])
			_hueso(root, p, q, float(radios[j]), m)
			if j == 2:
				# Uña sobre la yema.
				var un := _mi(_box_bisel(Vector3(0.011, 0.002, 0.011), 0.0008), una, (p + q) * 0.5 + Vector3(0, float(radios[j]) * 0.78, 0))
				un.look_at_from_position(un.position, un.position + d, Vector3.UP)
				root.add_child(un)
			p = q
	# Pulgar: metacarpiano grueso, y dos falanges que salen hacia delante y fuera.
	var t0 := Vector3(-0.026, -0.008, -0.004)
	var t1 := Vector3(-0.046, -0.012, -0.030)
	var t2 := Vector3(-0.058, -0.017, -0.054)
	var t3 := Vector3(-0.060, -0.024, -0.075)
	_hueso(root, t0, t1, 0.0108, m)
	_hueso(root, t1, t2, 0.0096, m)
	_hueso(root, t2, t3, 0.0086, m)
	var unp := _mi(_box_bisel(Vector3(0.012, 0.002, 0.012), 0.0008), una, (t2 + t3) * 0.5 + Vector3(0, 0.0072, 0))
	root.add_child(unp)
	_antebrazo(root, Vector3(0.002, -0.004, 0.004))


## Puño cerrado sobre un mango que corre por el eje Z local, centrado en el
## origen. Agarre de escoba: dorso arriba, dedos que bajan por la izquierda y
## se meten por debajo, pulgar que cierra desde la derecha.
func _puno(root: Node3D) -> void:
	var m := _piel_mat()
	root.add_child(_mi(_box_bisel(Vector3(0.050, 0.024, 0.074), 0.010), m, Vector3(0.006, 0.030, 0.0), Vector3(0, 0, 0.35)))
	for f in 4:
		var z := -0.027 + f * 0.018
		var k := Vector3(-0.016, 0.034, z)
		var p1 := Vector3(-0.032, 0.008, z)
		var p2 := Vector3(-0.020, -0.020, z + 0.002)
		_bola(root, k, 0.0105, m)
		_hueso(root, k, p1, 0.0094, m)
		_hueso(root, p1, p2, 0.0086, m)
	_hueso(root, Vector3(0.028, 0.018, 0.030), Vector3(0.028, -0.006, 0.004), 0.0115, m)
	_hueso(root, Vector3(0.028, -0.006, 0.004), Vector3(0.010, -0.020, -0.016), 0.0100, m)


## Donde va el puño en cada herramienta y como se gira para que su eje Z
## siga el mango (el de las aspiradoras es una empuñadura de pistola).
const AGARRE := [Vector3.ZERO, Vector3(0, 0, 0.085), Vector3(0, 0, 0.100),
	Vector3(0, 0.004, 0.130), Vector3(0, -0.055, 0.090), Vector3(0, -0.062, 0.100)]
const AGARRE_ROT := [0.0, 0.0, 0.0, 0.0, 0.30 - PI * 0.5, 0.30 - PI * 0.5]

func _brazo(root: Node3D, lv: int) -> void:
	var i := clampi(lv, 0, AGARRE.size() - 1)
	var puno := Node3D.new()
	puno.position = AGARRE[i]
	puno.rotation.x = AGARRE_ROT[i]
	root.add_child(puno)
	_puno(puno)
	# La muñeca sale por detras del dorso, en el marco del modelo.
	_antebrazo(root, puno.transform * Vector3(0.010, 0.022, 0.044))


var _color_cache := {}

## Material liso de un color, cacheado: cada herramienta tiene el suyo.
func _color(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var k := "%s|%s|%s" % [c.to_html(), metal, rough]
	if not _color_cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = metal
		m.roughness = rough
		_color_cache[k] = m
	return _color_cache[k]


func _box_bisel(s: Vector3, b: float) -> Mesh:
	return Build.caja_bisel(s, b)


func _build_model(lv: int, con_brazo := true) -> Node3D:
	var root := Node3D.new()
	var A := Assets
	var mk := Marker3D.new()
	mk.name = "Boquilla"
	match lv:
		0:  # Manos: se recoge a mano limpia.
			_mano_abierta(root)
			mk.position = Vector3(0, -0.020, -0.135)
		1:  # Desplantador: pala de mano de hoja acanalada y mango de goma verde.
			var verde := _color(Color(0.20, 0.55, 0.28), 0.0, 0.55)
			root.add_child(_mi(_cyl(0.016, 0.150, 8), verde, Vector3(0, 0, 0.070), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.008, 0.050, 6), A.metal_mat, Vector3(0, -0.004, -0.030), Vector3(PI / 2, 0, 0)))
			# Hoja en cuchara: media caña tumbada, punta redondeada.
			root.add_child(_mi(_cyl(0.034, 0.120, 12), A.metal_mat, Vector3(0, -0.020, -0.105), Vector3(PI / 2 + 0.18, 0, 0), Vector3(1.0, 1.0, 0.30)))
			mk.position = Vector3(0, -0.026, -0.170)
		2:  # Horca de mano: mango de madera, virola roja y cuatro puas largas.
			var roja := _color(Color(0.78, 0.18, 0.14), 0.1, 0.5)
			root.add_child(_mi(_cyl(0.015, 0.200, 8), A.wood_warm_mat, Vector3(0, 0, 0.090), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.021, 0.050, 10), roja, Vector3(0, 0, -0.030), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.100, 0.014, 0.020)), A.metal_mat, Vector3(0, -0.004, -0.062)))
			for i in 4:
				var x := (i - 1.5) * 0.030
				root.add_child(_mi(_cone(0.0065, 0.150, 6), A.metal_mat, Vector3(x, -0.010, -0.140), Vector3(-PI / 2 + 0.10, 0, 0)))
			mk.position = Vector3(0, -0.018, -0.215)
		3:  # Azadilla: mango largo de madera, cuello acodado y pala ancha de cavar.
			var acero := _color(Color(0.44, 0.47, 0.52), 0.7, 0.35)
			root.add_child(_mi(_cyl(0.016, 0.300, 8), A.wood_warm_mat, Vector3(0, 0.004, 0.100), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.026, 0.010, 0.090)), acero, Vector3(0, -0.020, -0.075), Vector3(0.50, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.150, 0.100, 0.007)), acero, Vector3(0, -0.075, -0.115), Vector3(0.20, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.150, 0.010, 0.012)), A.metal_mat, Vector3(0, -0.026, -0.098), Vector3(0.20, 0, 0)))
			mk.position = Vector3(0, -0.118, -0.125)
		4:  # Aspirador de huerta: cuerpo cian, boca ancha de goma y asa trasera.
			var cian := _color(Color(0.10, 0.62, 0.74), 0.15, 0.40)
			root.add_child(_mi(_cyl(0.052, 0.260, 14), cian, Vector3(0, 0.008, 0.060), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.058, 0.030, 14), A.steel_dark_mat, Vector3(0, 0.008, -0.075), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cone(0.092, 0.150, 16), A.rubber_mat, Vector3(0, 0.004, -0.165), Vector3(-PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.020, 0.090, 8), A.plastic_mat, Vector3(0, -0.055, 0.090), Vector3(0.30, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.060, 0.030, 0.080)), A.steel_dark_mat, Vector3(0, 0.068, 0.040)))
			mk.position = Vector3(0, 0.004, -0.240)
		_:  # Recolector LSD-9: cañon ambar, aros de acero y tolva dorsal.
			var ambar := _color(Color(0.95, 0.55, 0.08), 0.25, 0.35)
			root.add_child(_mi(_cyl(0.066, 0.300, 18), ambar, Vector3(0, 0.010, 0.070), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.074, 0.040, 18), A.steel_dark_mat, Vector3(0, 0.010, -0.068), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cone(0.118, 0.220, 22), A.metal_mat, Vector3(0, 0.006, -0.200), Vector3(-PI / 2, 0, 0)))
			var ring := TorusMesh.new(); ring.inner_radius = 0.108; ring.outer_radius = 0.122; ring.rings = 20; ring.ring_segments = 8
			root.add_child(_mi(ring, A.steel_dark_mat, Vector3(0, 0.006, -0.304), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.020, 0.110, 8), A.plastic_mat, Vector3(0, -0.062, 0.100), Vector3(0.30, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.090, 0.060, 0.110)), A.steel_dark_mat, Vector3(0, 0.080, 0.050)))
			root.add_child(_mi(_box(Vector3(0.040, 0.010, 0.060)), _color(Color(0.3, 0.9, 0.4), 0.0, 0.3), Vector3(0, 0.113, 0.050)))
			mk.position = Vector3(0, 0.004, -0.312)
	if lv > 0 and con_brazo:
		_brazo(root, lv)
	root.add_child(mk)
	return root


## Skin del mango: cambia solo el plastico claro, una copia tintada por skin
## (cacheada; nada se crea por fotograma).
var _tint_cache := {}

func _skin_mat() -> StandardMaterial3D:
	var key: int = Progreso.skin
	if not _tint_cache.has(key):
		var base: StandardMaterial3D = Assets.plastic_light_mat
		var m := base.duplicate() as StandardMaterial3D
		m.albedo_color = base.albedo_color * Progreso.skin_tint()
		_tint_cache[key] = m
	return _tint_cache[key]


func _apply_skin(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override == Assets.plastic_light_mat:
			(c as MeshInstance3D).material_override = _skin_mat()
		_apply_skin(c)


## Llamado al cambiar la skin elegida en el taller.
func refresh_skin() -> void:
	_colorear_ropa()
	if _model:
		_apply_skin(_model)


func set_level(lv: int, animate := true) -> void:
	level = lv
	if _model:
		_model.queue_free()
	_model = _build_model(lv)
	add_child(_model)
	_model.visible = not _tercera
	_apply_skin(_model)
	_nozzle_marker = _model.get_node("Boquilla")
	nozzle = _nozzle_marker.position

	if _glow == null:
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1.0, 0.76, 0.34)
		_glow.omni_range = 1.4
		_glow.light_energy = 0.0
		_glow.shadow_enabled = false
		add_child(_glow)
	_glow.position = nozzle

	# Las herramientas grandes se llevan mas a la derecha y mas abajo: si no,
	# el LSD-9 tapa media pantalla.
	var bulk := lv / 5.0
	_rest = Vector3(0.24 + bulk * 0.080, -0.225 - bulk * 0.050, -0.60 - bulk * 0.080)
	if lv == 0:
		# A mano limpia no hay herramienta que enseñar: la mano se adelanta y
		# sube para que se vea entera, no solo la manga en la esquina.
		_rest = Vector3(0.16, -0.165, -0.38)
	position = _rest
	if animate:
		_anim.play("cambio")


# --------------------------------------------------------------- animaciones ---

## Animacion discreta construida a mano. Lo continuo no vive aqui: el
## resplandor de la boquilla lo lleva tick() siguiendo a _use_amt, que es lo
## que hay que seguir para que encienda y apague con el dedo.
func _build_anims() -> void:
	var lib := AnimationLibrary.new()

	# "cambio": la herramienta cae fuera de cuadro y vuelve a subir girando.
	var a := Animation.new()
	a.length = 0.46
	var ty := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(ty, ".:position:y")
	a.track_insert_key(ty, 0.00, -0.62)
	a.track_insert_key(ty, 0.22, -0.18)
	a.track_insert_key(ty, 0.34, -0.26)
	a.track_insert_key(ty, 0.46, -0.235)
	var tr := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(tr, ".:rotation:z")
	a.track_insert_key(tr, 0.00, -0.75)
	a.track_insert_key(tr, 0.30, 0.06)
	a.track_insert_key(tr, 0.46, 0.0)
	lib.add_animation("cambio", a)

	_anim.add_animation_library("", lib)


## Balanceo, bob de paso, retroceso y vibracion de succion. Todo aqui, en un
## solo sitio, sumado sobre la posicion de reposo.
func tick(dt: float, speed01: float, using: bool, grounded: bool) -> void:
	_t += dt
	_use_amt = move_toward(_use_amt, 1.0 if using else 0.0, dt * (9.0 if using else 5.0))
	_recoil = move_toward(_recoil, 0.0, dt * 4.5)

	# Bob: la fase avanza con la velocidad, no con el tiempo, para que al
	# pararse la herramienta se quede quieta en vez de seguir meciendose.
	if grounded:
		_bob_phase += dt * speed01 * 9.4
	var bob := Vector3(
		cos(_bob_phase) * 0.016 * speed01,
		(absf(sin(_bob_phase)) - 0.5) * 0.020 * speed01,
		0.0)

	# Sway: la herramienta se queda atras cuando giras la cabeza.
	var idle := Vector3(
		sin(_t * 0.9) * 0.0045,
		sin(_t * 1.27) * 0.0055,
		0.0)

	# Succion: temblor rapido de poca amplitud, mas el retroceso por tirar.
	var shake := Vector3.ZERO
	if _use_amt > 0.01:
		var amp := 0.0045 * _use_amt * (0.55 + 0.45 * (level / 5.0))
		shake = Vector3(
			sin(_t * 61.0) * amp,
			sin(_t * 47.0) * amp * 1.3,
			sin(_t * 53.0) * amp * 0.6)

	# Capa de impacto: muelle amortiguado. Cada tirón lo empuja y la herramienta
	# sobrepasa la posicion de reposo antes de asentarse. Paso fijo acotado para
	# que el muelle no diverja con un fotograma largo.
	var h := minf(dt, 0.033)
	# Subamortiguado (zeta ~0.3): rebota un poco, como un mango real y no como un resorte de juguete.
	_spr_v += (-_spr_p * 170.0 - _spr_v * 7.8 - _lag_acc * 0.17) * h
	_spr_p += _spr_v * h
	_spr_p = _spr_p.limit_length(0.045)
	_lag_acc = Vector3.ZERO

	position = _rest + bob + idle + shake + _spr_p \
		+ Vector3(-_sway.x * 0.09, -_sway.y * 0.07, _recoil * 0.055)
	rotation = Vector3(
		_sway.y * 0.14 + _use_amt * 0.03 + _spr_p.z * 2.4,
		-_sway.x * 0.18,
		_sway.x * 0.10 + sin(_bob_phase * 0.5) * 0.010 * speed01)

	_sway = _sway.lerp(Vector2.ZERO, clampf(dt * 7.0, 0, 1))
	if _glow:
		_glow.light_energy = _use_amt * (0.7 + 0.5 * (level / 5.0))

	_tick_flight(dt)


## Aceleracion del cuerpo (mundo). Se pasa cada fotograma desde Player.
func drag(acc_world: Vector3) -> void:
	var local := global_transform.basis.inverse() * acc_world
	_lag_acc = local.limit_length(40.0)


func on_look(delta: Vector2) -> void:
	_sway += delta * 0.9
	_sway = _sway.limit_length(1.0)


func kick() -> void:
	_recoil = minf(_recoil + 0.45, 1.0)
	# Tiron: un pequeño salto y un cabeceo hacia atras, que el muelle devuelve.
	_spr_v += Vector3(0.0, 0.32, -0.42)


# ------------------------------------------------ vuelo de las zanahorias ---

## Lanza una zanahoria desde el mundo hacia la boquilla. Si no hay ranura
## libre reusa la mas vieja: nunca asigna memoria.
func fling(world_pos: Vector3) -> void:
	var slot := -1
	for i in FLY_SLOTS:
		var k := (_fly_next + i) % FLY_SLOTS
		if _fly_t[k] < 0.0:
			slot = k
			break
	if slot < 0:
		slot = _fly_next
	_fly_next = (slot + 1) % FLY_SLOTS
	_fly_from[slot] = world_pos
	_fly_t[slot] = 0.0
	_fly_spin[slot] = randf_range(9.0, 17.0) * (1.0 if randf() > 0.5 else -1.0)
	kick()


## Herramienta sin brazo para la mano del personaje en tercera persona. A
## mano limpia (nivel 0) no hay herramienta: null.
## Punto de la boquilla en el mundo; sin modelo todavia, el propio nodo.
func boquilla() -> Vector3:
	return _nozzle_marker.global_position if _nozzle_marker else global_position


func modelo_suelto(lv: int) -> Node3D:
	if lv <= 0:
		return null
	var m := _build_model(lv, false)
	_apply_skin(m)
	return m


## Tercera persona: el modelo de primera se esconde (la mano la pone el
## personaje); el vuelo de zanahorias sigue vivo aqui y apunta a su mano.
func set_tercera(on: bool) -> void:
	_tercera = on
	if _model:
		_model.visible = not on
	if _glow:
		_glow.visible = not on


func _tick_flight(dt: float) -> void:
	var target := global_position
	if _tercera and personaje:
		target = personaje.call("boca")
	if _nozzle_marker:
		target = _nozzle_marker.global_position
	var live := 0
	for i in FLY_SLOTS:
		if _fly_t[i] < 0.0:
			continue
		_fly_t[i] += dt / FLY_TIME
		if _fly_t[i] >= 1.0:
			_fly_t[i] = -1.0
			continue
		var t: float = _fly_t[i]
		var from: Vector3 = _fly_from[i]
		# Arco: la zanahoria sale hacia arriba y luego es succionada. El punto
		# de control va alto para que se lea el tiron, no una recta.
		var ctrl := (from + target) * 0.5 + Vector3(0, 0.95 + from.distance_to(target) * 0.10, 0)
		var u := 1.0 - t
		var p := from * (u * u) + ctrl * (2.0 * u * t) + target * (t * t)
		# Encoge al entrar en la boquilla: desaparece engullida, no cortada.
		var sc := lerpf(1.0, 0.18, smoothstep(0.55, 1.0, t))
		var b := Basis(Vector3(0.3, 1, 0.2).normalized(), _fly_spin[i] * t * 2.0)
		b = b.rotated(Vector3.RIGHT, t * 3.1)
		_fly_mm.set_instance_transform(live, Transform3D(b.scaled(Vector3.ONE * sc), p))
		live += 1
	_fly_mm.visible_instance_count = live
