extends Node3D
## El personaje: un conejo granjero con peto. Se ve entero en tercera persona;
## en primera persona solo proyecta su sombra (se ve en el suelo al andar).
## Sin class_name (ver Build.gd): se carga con preload.
##
## Todo sale de Progreso: pelaje, ojos, pelo, bigotes, sombrero, camiseta,
## peto, botas, manga y guantes. Los colores van en materiales propios que se
## recolorean al cambiar (refrescar); las formas que cambian (sombrero, pelo,
## bigotes) se rehacen en su nodo.
##
## Esqueleto a mano con pivotes: caderas, hombros, cuello y orejas. La
## animacion es procedural (animar): paso, balanceo, respiracion, brazo de la
## herramienta y orejas con muelle, que es lo que le da vida a un conejo.

const Build := preload("res://src/Build.gd")

const CADERA_Y := 0.56
const HOMBRO_Y := 1.12
const CUELLO_Y := 1.24

var mano_der: Node3D                    ## donde se engancha la herramienta
var _cuerpo: Node3D
var _cabeza: Node3D
var _oreja_l: Node3D
var _oreja_r: Node3D
var _brazo_l: Node3D
var _brazo_r: Node3D
var _pierna_l: Node3D
var _pierna_r: Node3D
var _cola: Node3D
var _sombrero_n: Node3D
var _pelo_n: Node3D
var _bigote_n: Node3D
var _herr: Node3D

var _m := {}                            ## materiales que se recolorean
var _solo_sombra := false

var _fase := 0.0
var _t := 0.0
var _oreja_a := 0.0                     ## angulo de las orejas (muelle)
var _oreja_v := 0.0
var _brazo_herr := 0.0                  ## 0 suelto .. 1 herramienta al frente
var _parpadeo := 3.0
var _ojos: Array[Node3D] = []


func _ready() -> void:
	for k in ["pelo", "claro", "camiseta", "peto", "botas", "manga", "mano", "pupila"]:
		_m[k] = Assets.tela(Color.WHITE, true)
	(_m["pupila"] as StandardMaterial3D).roughness = 0.25
	(_m["pupila"] as StandardMaterial3D).normal_enabled = false
	_construir()
	refrescar()
	Progreso.changed.connect(refrescar)


# ----------------------------------------------------------------- piezas ---

func _mi(padre: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.rotation = rot
	n.scale = scl
	padre.add_child(n)
	return n


## Capsula tendida de a a b, radio r.
func _caps(padre: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var d := b - a
	var largo := maxf(d.length(), 0.001)
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = largo + 2.0 * r
	cm.radial_segments = 14
	cm.rings = 4
	var n := MeshInstance3D.new()
	n.mesh = cm
	n.material_override = mat
	var dir := d / largo
	var q := Quaternion(Vector3.UP, dir) if dir.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)
	n.transform = Transform3D(Basis(q), (a + b) * 0.5)
	padre.add_child(n)
	return n


func _bola(padre: Node3D, p: Vector3, r: float, mat: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r; s.height = r * 2.0; s.radial_segments = 18; s.rings = 9
	return _mi(padre, s, mat, p, Vector3.ZERO, scl)


func _pivote(padre: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	padre.add_child(n)
	return n


func _pint(c: Color) -> Material:
	return Assets.pintura(c, 0.35)


# ------------------------------------------------------------------ modelo ---

func _construir() -> void:
	var pelo: Material = _m["pelo"]
	var claro: Material = _m["claro"]

	# Piernas: pivote en la cadera; pernera del peto, tobillo de pelo y bota.
	for lado in [-1.0, 1.0]:
		var pv := _pivote(self, Vector3(lado * 0.14, CADERA_Y, 0))
		_caps(pv, Vector3.ZERO, Vector3(0, -0.34, 0), 0.10, _m["peto"])
		_caps(pv, Vector3(0, -0.36, 0), Vector3(0, -0.40, 0), 0.075, pelo)
		var bota := _mi(pv, Build.caja_bisel(Vector3(0.18, 0.12, 0.30), 0.05), _m["botas"], Vector3(0, -0.49, -0.05))
		bota.name = "Bota"
		_caps(pv, Vector3(0, -0.47, 0.02), Vector3(0, -0.40, 0.02), 0.085, _m["botas"])
		if lado < 0.0: _pierna_l = pv
		else: _pierna_r = pv

	_cuerpo = _pivote(self, Vector3(0, 0, 0))
	# Tronco: barriga de pelo claro, camiseta arriba, peto abajo con su pechera
	# y sus tirantes.
	_caps(_cuerpo, Vector3(0, 0.66, 0), Vector3(0, 1.08, 0), 0.30, _m["camiseta"])
	var pantalon := CylinderMesh.new()
	pantalon.top_radius = 0.315; pantalon.bottom_radius = 0.30; pantalon.height = 0.30; pantalon.radial_segments = 18
	_mi(_cuerpo, pantalon, _m["peto"], Vector3(0, 0.66, 0))
	_bola(_cuerpo, Vector3(0, 0.56, 0), 0.30, _m["peto"], Vector3(1.05, 0.55, 1.05))
	_mi(_cuerpo, Build.caja_bisel(Vector3(0.34, 0.30, 0.06), 0.03), _m["peto"], Vector3(0, 0.93, -0.27), Vector3(-0.12, 0, 0))
	_mi(_cuerpo, Build.caja_bisel(Vector3(0.10, 0.06, 0.02), 0.01), _pint(Color(0.95, 0.80, 0.30)), Vector3(0, 0.98, -0.31), Vector3(-0.12, 0, 0))
	for lado in [-1.0, 1.0]:
		_caps(_cuerpo, Vector3(lado * 0.14, 1.06, -0.27), Vector3(lado * 0.16, 1.20, 0.0), 0.028, _m["peto"])
		_caps(_cuerpo, Vector3(lado * 0.16, 1.20, 0.0), Vector3(lado * 0.14, 0.92, 0.28), 0.028, _m["peto"])
		_bola(_cuerpo, Vector3(lado * 0.14, 1.05, -0.30), 0.025, _pint(Color(0.95, 0.80, 0.30)))
	# Cola de algodon.
	_cola = _pivote(_cuerpo, Vector3(0, 0.66, 0.31))
	_bola(_cola, Vector3.ZERO, 0.11, claro)

	# Brazos: pivote en el hombro; manga corta de camiseta, brazo de pelo y mano.
	for lado in [-1.0, 1.0]:
		var pv := _pivote(_cuerpo, Vector3(lado * 0.34, HOMBRO_Y, 0))
		_caps(pv, Vector3.ZERO, Vector3(lado * 0.03, -0.18, 0), 0.095, _m["camiseta"])
		_caps(pv, Vector3(lado * 0.03, -0.16, 0), Vector3(lado * 0.04, -0.40, 0), 0.075, _m["manga"])
		_bola(pv, Vector3(lado * 0.04, -0.48, 0), 0.085, _m["mano"])
		if lado < 0.0:
			_brazo_l = pv
		else:
			_brazo_r = pv
			mano_der = _pivote(pv, Vector3(lado * 0.04, -0.48, -0.02))

	# Cabeza: pivote en el cuello.
	_cabeza = _pivote(_cuerpo, Vector3(0, CUELLO_Y, 0))
	_bola(_cabeza, Vector3(0, 0.24, 0), 0.29, pelo, Vector3(1.0, 0.95, 0.98))
	for lado in [-1.0, 1.0]:
		_bola(_cabeza, Vector3(lado * 0.12, 0.15, -0.20), 0.11, claro)          # mofletes
	_bola(_cabeza, Vector3(0, 0.15, -0.25), 0.085, claro)                       # hocico
	_bola(_cabeza, Vector3(0, 0.21, -0.32), 0.042, _pint(Color(0.96, 0.52, 0.62)))   # nariz
	for lado in [-1.0, 1.0]:
		_mi(_cabeza, Build.caja_bisel(Vector3(0.045, 0.06, 0.02), 0.008), _pint(Color(0.98, 0.97, 0.94)),
			Vector3(lado * 0.024, 0.06, -0.30))                                 # paletas
	# Ojos: blanco, iris del color elegido y brillo.
	for lado in [-1.0, 1.0]:
		var ojo := _pivote(_cabeza, Vector3(lado * 0.11, 0.29, -0.22))
		_bola(ojo, Vector3.ZERO, 0.065, _pint(Color(0.99, 0.99, 0.98)), Vector3(1.0, 1.15, 0.8))
		_bola(ojo, Vector3(lado * 0.004, 0.0, -0.035), 0.040, _m["pupila"], Vector3(1.0, 1.15, 0.7))
		_bola(ojo, Vector3(lado * 0.012 - 0.012, 0.02, -0.062), 0.012, _pint(Color(1, 1, 1)))
		_ojos.append(ojo)
	# Orejas: pivote arriba de la cabeza, con su interior rosa.
	for lado in [-1.0, 1.0]:
		var pv := _pivote(_cabeza, Vector3(lado * 0.11, 0.46, 0.03))
		pv.rotation.z = -lado * 0.16
		_caps(pv, Vector3.ZERO, Vector3(0, 0.44, 0.02), 0.075, pelo).scale = Vector3(1.0, 1.0, 0.62)
		_caps(pv, Vector3(0, 0.06, -0.035), Vector3(0, 0.40, -0.02), 0.045, _pint(Color(0.97, 0.66, 0.72))).scale = Vector3(1.0, 1.0, 0.4)
		if lado < 0.0: _oreja_l = pv
		else: _oreja_r = pv

	_sombrero_n = _pivote(_cabeza, Vector3(0, 0.46, 0.0))
	_pelo_n = _pivote(_cabeza, Vector3(0, 0.48, -0.10))
	_bigote_n = _pivote(_cabeza, Vector3(0, 0.15, -0.28))


## Recolorea todo y rehace lo que cambia de forma. Lo llama Progreso.changed.
func refrescar() -> void:
	if _m.is_empty():
		return
	var piel := Progreso.piel_color()
	(_m["pelo"] as StandardMaterial3D).albedo_color = piel
	(_m["claro"] as StandardMaterial3D).albedo_color = piel.lerp(Color(1.0, 0.98, 0.94), 0.55)
	(_m["camiseta"] as StandardMaterial3D).albedo_color = Progreso.CAMISETAS[Progreso.camiseta]["color"]
	(_m["peto"] as StandardMaterial3D).albedo_color = Progreso.PETOS[Progreso.peto]["color"]
	(_m["botas"] as StandardMaterial3D).albedo_color = Progreso.BOTAS[Progreso.botas]["color"]
	(_m["manga"] as StandardMaterial3D).albedo_color = piel
	(_m["mano"] as StandardMaterial3D).albedo_color = Progreso.mano_color()
	(_m["pupila"] as StandardMaterial3D).albedo_color = Progreso.OJOS[Progreso.ojos]["color"]
	_hacer_sombrero()
	_hacer_pelo()
	_hacer_bigotes()
	_aplicar_sombra()


func _vaciar(n: Node3D) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func _hacer_sombrero() -> void:
	_vaciar(_sombrero_n)
	var s: Dictionary = Progreso.SOMBREROS[Progreso.sombrero]
	var c: Color = s["color"]
	var tela := Assets.tela(c)
	match String(s["kind"]):
		"paja":
			_mi(_sombrero_n, _cil(0.46, 0.035), tela, Vector3(0, -0.02, 0))
			_mi(_sombrero_n, _cono(0.20, 0.25, 0.16), tela, Vector3(0, 0.06, 0))
			_mi(_sombrero_n, _cil(0.255, 0.05), Assets.tela(Color(0.80, 0.22, 0.20)), Vector3(0, 0.0, 0))
		"gorra":
			_bola(_sombrero_n, Vector3(0, -0.04, 0.0), 0.27, tela, Vector3(1.0, 0.55, 1.0))
			_mi(_sombrero_n, Build.caja_bisel(Vector3(0.36, 0.025, 0.22), 0.01), tela, Vector3(0, -0.08, -0.30), Vector3(0.12, 0, 0))
			_bola(_sombrero_n, Vector3(0, 0.10, 0.0), 0.03, Assets.tela(c.darkened(0.3)))
		"panuelo":
			_bola(_sombrero_n, Vector3(0, -0.07, 0.02), 0.285, tela, Vector3(1.02, 0.50, 1.02))
			_bola(_sombrero_n, Vector3(0.0, -0.12, 0.29), 0.06, tela)
			_caps(_sombrero_n, Vector3(0.0, -0.13, 0.31), Vector3(0.08, -0.26, 0.36), 0.035, tela)
			_caps(_sombrero_n, Vector3(0.0, -0.13, 0.31), Vector3(-0.07, -0.25, 0.37), 0.035, tela)
		"casco":
			_bola(_sombrero_n, Vector3(0, -0.04, 0.0), 0.29, _pint(c), Vector3(1.0, 0.62, 1.0))
			_mi(_sombrero_n, _cil(0.34, 0.03), _pint(c), Vector3(0, -0.08, 0))
			_mi(_sombrero_n, Build.caja_bisel(Vector3(0.06, 0.06, 0.40), 0.02), _pint(c.darkened(0.12)), Vector3(0, 0.13, 0))
		"copa":
			_mi(_sombrero_n, _cil(0.36, 0.03), tela, Vector3(0, -0.02, 0))
			_mi(_sombrero_n, _cil(0.21, 0.36), tela, Vector3(0, 0.16, 0))
			_mi(_sombrero_n, _cil(0.215, 0.06), Assets.tela(Color(0.82, 0.18, 0.20)), Vector3(0, 0.04, 0))


func _hacer_pelo() -> void:
	_vaciar(_pelo_n)
	var m: Material = _m["pelo"]
	match String(Progreso.PELOS[Progreso.pelo]["kind"]):
		"mechon":
			for k in 3:
				var a := (k - 1) * 0.45
				_caps(_pelo_n, Vector3(0, -0.03, 0), Vector3(sin(a) * 0.08, 0.10, -0.05 - absf(a) * 0.02), 0.03 - k % 2 * 0.004, m)
		"cresta":
			for k in 4:
				_bola(_pelo_n, Vector3(0, 0.02 + (1.5 - absf(k - 1.5)) * 0.02, k * 0.07), 0.055, m, Vector3(0.55, 1.3, 1.0))
		"rizos":
			for k in 5:
				var a := TAU * k / 5.0
				_bola(_pelo_n, Vector3(cos(a) * 0.07, 0.01 + (k % 2) * 0.03, sin(a) * 0.05), 0.05, m)


func _hacer_bigotes() -> void:
	_vaciar(_bigote_n)
	if Progreso.bigote != 0:
		return
	var m := _pint(Color(0.97, 0.97, 0.96))
	for lado in [-1.0, 1.0]:
		for k in 3:
			var y := 0.02 - k * 0.022
			_caps(_bigote_n, Vector3(lado * 0.06, y, 0.0), Vector3(lado * 0.22, y + (k - 1) * 0.035, 0.05), 0.0045, m)


func _cil(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = 24; c.rings = 1
	return c


func _cono(rt: float, rb: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = 24; c.rings = 1
	return c


# -------------------------------------------------------- herramienta y vista ---

## Pone en la mano derecha la herramienta (un modelo suelto de ToolView, sin
## brazo). Escala de tercera persona: la de primera esta hecha para la camara.
func poner_herramienta(modelo: Node3D) -> void:
	if _herr and is_instance_valid(_herr):
		_herr.queue_free()
	_herr = modelo
	if modelo == null:
		return
	modelo.scale = Vector3.ONE * 2.2
	modelo.rotation = Vector3(0, 0, 0)
	modelo.position = Vector3(0, 0, 0.10)
	mano_der.add_child(modelo)
	_aplicar_sombra()


## Primera persona: el conejo no se ve, pero su sombra si.
func solo_sombra(on: bool) -> void:
	_solo_sombra = on
	_aplicar_sombra()


func _aplicar_sombra() -> void:
	_sombra_rec(self)


func _sombra_rec(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if _solo_sombra \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_sombra_rec(c)


## Boca de la herramienta en el mundo (las zanahorias vuelan hacia aqui).
func boca() -> Vector3:
	if _herr and is_instance_valid(_herr):
		var mk := _herr.get_node_or_null("Boquilla") as Node3D
		if mk:
			return mk.global_position
	return mano_der.global_position


# ---------------------------------------------------------------- animacion ---

## speed01: 0 quieto .. 1 corriendo. pitch: hacia donde mira la camara.
func animar(dt: float, speed01: float, recogiendo: bool, en_suelo: bool, pitch: float) -> void:
	_t += dt
	if en_suelo:
		_fase += dt * (4.0 + 6.0 * speed01) * minf(speed01 * 4.0, 1.0)
	var paso := sin(_fase) * speed01
	# Piernas y brazos en contrafase; el cuerpo sube dos veces por zancada.
	_pierna_l.rotation.x = paso * 0.75
	_pierna_r.rotation.x = -paso * 0.75
	var respira := sin(_t * 2.2) * 0.012
	_cuerpo.position.y = absf(sin(_fase)) * 0.06 * speed01 + respira
	_cuerpo.rotation.x = -speed01 * 0.10
	_cuerpo.rotation.z = sin(_fase) * 0.035 * speed01
	_brazo_herr = move_toward(_brazo_herr, 1.0 if recogiendo else 0.0, dt * 6.0)
	_brazo_l.rotation.x = -paso * 0.6
	_brazo_l.rotation.z = -0.12
	# Brazo de la herramienta: suelto con el paso, o al frente apuntando.
	var suelto := paso * 0.6
	var al_frente := -1.25 - pitch * 0.8 + sin(_t * 40.0) * 0.02
	_brazo_r.rotation.x = lerpf(suelto - 0.15, al_frente, _brazo_herr)
	_brazo_r.rotation.z = 0.12
	if mano_der:
		mano_der.rotation.x = lerpf(0.9, 1.25 + pitch * 0.8, _brazo_herr)
	# Cabeza: acompaña a la mirada a medias, y un leve vaiven al andar.
	_cabeza.rotation.x = clampf(-pitch * 0.45, -0.4, 0.4)
	_cabeza.rotation.z = -sin(_fase) * 0.04 * speed01
	# Orejas: muelle amortiguado. Se echan atras con la velocidad, rebotan con
	# cada paso y de vez en cuando dan un respingo.
	var objetivo := speed01 * 0.55 + absf(sin(_fase)) * 0.15 * speed01
	_oreja_v += ((objetivo - _oreja_a) * 60.0 - _oreja_v * 7.0) * minf(dt, 0.033)
	_oreja_a += _oreja_v * minf(dt, 0.033)
	var respingo := maxf(0.0, sin(_t * 0.7) - 0.96) * 6.0
	_oreja_l.rotation.x = _oreja_a + respingo * 0.3
	_oreja_r.rotation.x = _oreja_a * 0.9 - respingo * 0.2
	_cola.rotation.y = sin(_t * 7.0) * 0.4 * (0.3 + speed01)
	# Parpadeo cada pocos segundos.
	_parpadeo -= dt
	var cerrado := _parpadeo < 0.12
	if _parpadeo <= 0.0:
		_parpadeo = 2.5 + fposmod(_t * 1.7, 2.5)
	for o in _ojos:
		o.scale.y = 0.15 if cerrado else 1.0
