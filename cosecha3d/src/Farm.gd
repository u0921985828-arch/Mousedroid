extends Node3D
## La granja: el patio al sur de la finca con la cochera de maquinas, las
## cuatro parcelas de las plantas de procesado y el almacen del granero.
##
## Flujo del genero:
##   campo -> (jugador o maquina) -> granero: se cobra a precio de entrega y
##   entra en el almacen.
##   almacen -> plantas de procesado: cada una toma a su ritmo y paga su extra.
##   Sin plantas, el mayorista se lo lleva a granel (ya estaba cobrado).
## Si el almacen esta lleno, lo que llega se cobra igual pero no se procesa.

const Build := preload("res://src/Build.gd")
const MachineScript := preload("res://src/Machine.gd")

signal delivered(n: int)          ## una maquina ha descargado n zanahorias
signal paid(coins: int)           ## lo que han ganado las plantas de procesado
signal rechazadas(n: int)         ## piezas que las plantas han apartado por malas
signal changed()

var field: Field
var deposit: Deposit
var acarreo: Node                 ## Acarreo: transporte visible de las entregas
var stock := 0
var maquinas: Array = []          ## nodos Machine por nivel (null si no esta)
var plantas := PackedByteArray()  ## 1 si la planta i esta construida
var ritmo_actual := 0.0           ## ud/s que se procesan ahora mismo

var _claims := {}                 ## sector -> maquina
var _acc := {}                    ## planta -> fraccion de zanahoria pendiente
var _coins := 0.0
var _pay_t := 0.0
var _granel := 0.0
var _lotes: Array = []            ## por parcela: {cartel, obra, anim, activa}
var _grava: StandardMaterial3D
var _t := 0.0


func setup(f: Field, d: Deposit) -> void:
	field = f
	deposit = d
	maquinas.resize(Cfg.MAQUINAS.size())
	plantas.resize(Cfg.PLANTAS.size())
	_build_patio()
	_build_cochera()
	# Patio y cochera son obra quieta: una malla por material.
	Build.fusionar(self)
	for i in Cfg.PLANTAS.size():
		_lotes.append({})
		_build_lote(i)


# ------------------------------------------------------------ economia ---

func machine_owned(i: int) -> bool:
	return maquinas[i] != null


func plant_owned(i: int) -> bool:
	return plantas[i] == 1


func can_buy_machine(i: int) -> bool:
	return not machine_owned(i) and (i == 0 or machine_owned(i - 1))


func can_buy_plant(i: int) -> bool:
	return not plant_owned(i) and (i == 0 or plant_owned(i - 1))


func parking_of(i: int) -> Vector3:
	return Vector3(2.0 + i * 8.0, 0.0, -72.0 + Cfg.PATIO_DZ)


func add_machine(i: int) -> void:
	if machine_owned(i):
		return
	var m: Node3D = MachineScript.new()
	m.tier = i
	m.field = field
	m.deposit = deposit
	m.farm = self
	m.acarreo = acarreo
	m.parking = parking_of(i)
	m.name = "Maquina%d" % i
	add_child(m)
	m.delivered.connect(func(n: int) -> void: delivered.emit(n))
	maquinas[i] = m
	changed.emit()


func add_plant(i: int, animar := true) -> void:
	if plant_owned(i):
		return
	plantas[i] = 1
	_build_lote(i)
	if animar:
		var obra: Node3D = _lotes[i]["obra"]
		obra.scale = Vector3(1.0, 0.02, 1.0)
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(obra, "scale", Vector3.ONE, 0.9)
	changed.emit()


## Entra genero en el almacen. Devuelve lo que no cabia.
func add_stock(n: int) -> int:
	var cabe := mini(n, Cfg.ALMACEN - stock)
	stock += cabe
	deposit.set_stock(stock)
	return n - cabe


func ritmo_total() -> float:
	var r := 0.0
	for i in Cfg.PLANTAS.size():
		if plant_owned(i):
			r += float(Cfg.PLANTAS[i]["ritmo"])
	return r


func tick(dt: float) -> void:
	_t += dt
	for m in maquinas:
		if m != null:
			m.tick(dt)
	_procesar(dt)
	_animar(dt)


func _procesar(dt: float) -> void:
	var antes := stock
	var alguna := false
	# Las que mas pagan eligen primero: el genero va a donde mas vale.
	for i in range(Cfg.PLANTAS.size() - 1, -1, -1):
		if not plant_owned(i):
			continue
		alguna = true
		var p: Dictionary = Cfg.PLANTAS[i]
		var a: float = _acc.get(i, 0.0) + float(p["ritmo"]) * dt
		var n := mini(int(a), stock)
		_acc[i] = a - int(a) if stock > 0 else 0.0
		if n > 0:
			stock -= n
			# La planta aparta lo que se le habia escapado al recoger: la mitad de la tasa.
			var malas := Cfg.tirar_malas(n, 0.5)
			if malas > 0:
				rechazadas.emit(malas)
			_coins += (n - malas) * float(p["extra"]) * Seeds.pay_mult()
		_lotes[i]["activa"] = n > 0 or (stock > 0 and a > 0.0)
	if not alguna and stock > 0:
		_granel += Cfg.GRANEL_RITMO * dt
		var g := mini(int(_granel), stock)
		_granel -= g
		stock -= g
	ritmo_actual = float(antes - stock) / maxf(dt, 0.0001)
	if stock != antes:
		deposit.set_stock(stock)
	_pay_t += dt
	if _pay_t >= 0.5 and _coins >= 1.0:
		_pay_t = 0.0
		var c := int(_coins)
		_coins -= c
		paid.emit(c)


# --------------------------------------------------------- reparto ---

## Sector para una maquina: asignado, con cultivo, sin otra maquina, y el mas
## cercano a donde esta. Se reserva al darlo.
func next_sector(m: Node3D) -> int:
	release(m)
	var best := -1
	var bd := INF
	for s in Cfg.SECTORS:
		if field.sector_state[s] != 1 or field.alive_count[s] == 0 or _claims.has(s):
			continue
		var d := Cfg.sector_center(s).distance_squared_to(m.position)
		if d < bd:
			bd = d
			best = s
	if best >= 0:
		_claims[best] = m
	return best


func release(m: Node3D) -> void:
	for s in _claims.keys():
		if _claims[s] == m:
			_claims.erase(s)


func info() -> Dictionary:
	var est: Array[String] = []
	for m in maquinas:
		est.append(m.estado_texto() if m != null else "")
	return { "stock": stock, "ritmo": ritmo_total(), "estados": est }


# ---------------------------------------------------------- guardado ---

func to_bytes() -> PackedByteArray:
	var b := PackedByteArray()
	var mm := 0
	for i in maquinas.size():
		if machine_owned(i):
			mm |= 1 << i
	var pm := 0
	for i in plantas.size():
		if plant_owned(i):
			pm |= 1 << i
	b.append(mm)
	b.append(pm)
	b.append(stock & 0xFF)
	b.append((stock >> 8) & 0xFF)
	return b


func from_bytes(b: PackedByteArray) -> void:
	if b.size() < 4:
		return
	for i in Cfg.MAQUINAS.size():
		if (b[0] >> i) & 1 == 1:
			add_machine(i)
	for i in Cfg.PLANTAS.size():
		if (b[1] >> i) & 1 == 1:
			add_plant(i, false)
	stock = clampi(b[2] | (b[3] << 8), 0, Cfg.ALMACEN)
	deposit.set_stock(stock)
	changed.emit()


func reset() -> void:
	for i in maquinas.size():
		if maquinas[i] != null:
			maquinas[i].queue_free()
			maquinas[i] = null
	_claims.clear()
	if acarreo != null:
		acarreo.vaciar()
	for i in plantas.size():
		if plant_owned(i):
			plantas[i] = 0
			_build_lote(i)
	stock = 0
	deposit.set_stock(0)
	changed.emit()


# --------------------------------------------------------------- patio ---

func _build_patio() -> void:
	_grava = StandardMaterial3D.new()
	# Zahorra clara, gris piedra calido: se distingue de la tierra del campo.
	_grava.albedo_color = Color(0.50, 0.46, 0.40)
	_grava.normal_enabled = true
	_grava.normal_texture = Assets.concrete_mat.normal_texture
	_grava.normal_scale = 0.3
	_grava.roughness = 0.95
	_grava.metallic_specular = 0.15
	_grava.uv1_triplanar = true
	_grava.uv1_world_triplanar = true
	_grava.uv1_scale = Vector3.ONE * 0.16
	Assets.acabado(_grava)
	var valla := -(Cfg.FIELD_SIZE * 0.5 + 3.0)
	var w := Cfg.YARD_X1 - Cfg.YARD_X0
	var d := valla - Cfg.YARD_Z1
	add_child(Build.mi(Build.caja(Vector3(w, 0.03, d)), _grava, Vector3((Cfg.YARD_X0 + Cfg.YARD_X1) * 0.5, 0.012, (valla + Cfg.YARD_Z1) * 0.5)))
	# Camino de la portera al granero, de hormigon, y bordillos.
	var largo := absf(valla - (Cfg.GRANERO_POS.z + 2.0))
	add_child(Build.mi(Build.caja(Vector3(Cfg.GATE_HALF * 2.0, 0.045, largo)), Assets.concrete_mat, Vector3(Cfg.GATE_X, 0.02, valla - largo * 0.5)))
	# Valla del patio: postes y dos largueros, mismo blanco que la de la finca.
	var x0 := Cfg.YARD_X0
	var x1 := Cfg.YARD_X1
	var z1 := Cfg.YARD_Z1
	var tramos := [
		[Vector3(x0, 0, valla), Vector3(x0, 0, z1)],
		[Vector3(x1, 0, valla), Vector3(x1, 0, z1)],
		[Vector3(x0, 0, z1), Vector3(x1, 0, z1)],
	]
	for t in tramos:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var l := a.distance_to(b)
		var n := int(l / 3.2)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			add_child(Build.mi(Build.tubo(0.07, 1.15, 7), Assets.wood_mat, p + Vector3(0, 0.575, 0)))
		for yy in [0.42, 0.92]:
			var m := Build.mi(Build.caja(Vector3(l, 0.07, 0.07)), Assets.wood_mat, (a + b) * 0.5 + Vector3(0, yy, 0))
			m.rotation.y = atan2(-(b - a).z, (b - a).x)
			add_child(m)


## Cochera abierta: porticos de acero, cubierta de chapa a un agua y el sitio
## de cada maquina pintado en el suelo.
func _build_cochera() -> void:
	var x0 := -1.5
	var x1 := 30.5
	var zf := -66.6 + Cfg.PATIO_DZ
	var zb := -78.0 + Cfg.PATIO_DZ
	var hf := 5.6
	var hb := 4.9
	var n := 6
	for k in n:
		var x := lerpf(x0, x1, float(k) / (n - 1))
		add_child(Build.mi(Build.caja(Vector3(0.24, hf, 0.24)), Assets.steel_dark_mat, Vector3(x, hf * 0.5, zf)))
		add_child(Build.mi(Build.caja(Vector3(0.24, hb, 0.24)), Assets.steel_dark_mat, Vector3(x, hb * 0.5, zb)))
		Build.solido(self, Vector3(0.4, hf, 0.4), Vector3(x, hf * 0.5, zf))
		Build.solido(self, Vector3(0.4, hb, 0.4), Vector3(x, hb * 0.5, zb))
		var viga := Build.mi(Build.caja(Vector3(0.18, 0.32, zf - zb + 0.6)), Assets.plastic_light_mat, Vector3(x, (hf + hb) * 0.5 + 0.1, (zf + zb) * 0.5))
		viga.rotation.x = atan2(hf - hb, zf - zb)
		add_child(viga)
	var piv := Node3D.new()
	piv.position = Vector3((x0 + x1) * 0.5, (hf + hb) * 0.5 + 0.32, (zf + zb) * 0.5)
	piv.rotation.x = atan2(hf - hb, zf - zb)
	add_child(piv)
	piv.add_child(Build.mi(Build.chapa(zf - zb + 1.4, x1 - x0 + 1.0, 0.26, 0.035), Assets.galv_mat, Vector3.ZERO, Vector3(0, PI * 0.5, 0)))
	Build.solido(self, Vector3(x1 - x0, 2.2, 0.3), Vector3((x0 + x1) * 0.5, 1.1, zb - 0.1))
	# Cerramiento trasero de tablas a media altura.
	add_child(Build.mi(Build.panel_tablas(x1 - x0, 2.2, 0.12, 40, 31), Assets.wood_mat, Vector3((x0 + x1) * 0.5, 1.1, zb - 0.1)))
	# Plazas pintadas y su numero.
	for i in Cfg.MAQUINAS.size():
		var p := parking_of(i)
		for sx in [-1.0, 1.0]:
			add_child(Build.mi(Build.caja(Vector3(0.12, 0.01, 8.0)), Assets.plastic_mat, p + Vector3(sx * 3.9, 0.035, -1.0)))
		var num := Label3D.new()
		num.text = "%d" % (i + 1)
		num.font = Cfg.fuente("Black")
		num.font_size = 96
		num.pixel_size = 0.012
		num.modulate = Color(1, 1, 1, 0.9)
		num.rotation.x = -PI * 0.5
		num.position = p + Vector3(0, 0.05, 2.3)
		add_child(num)
	_cartel("COCHERA", Vector3((x0 + x1) * 0.5, hf - 0.3, zf + 0.16), 3.6)


func _cartel(txt: String, pos: Vector3, ancho: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	# Panel grafito con canto naranja: la letra blanca se lee a pleno sol.
	n.add_child(Build.mi(Build.caja_bisel(Vector3(ancho, 0.5, 0.06), 0.02), Assets.steel_dark_mat))
	n.add_child(Build.mi(Build.caja(Vector3(ancho, 0.06, 0.07)), Assets.plastic_light_mat, Vector3(0, 0.25, 0)))
	var l := Label3D.new()
	l.text = txt
	l.font = Cfg.fuente("Black")
	l.font_size = 72
	l.pixel_size = 0.0042
	l.position = Vector3(0, -0.01, 0.045)
	l.double_sided = false
	Build.encajar(l, ancho, 0.5)
	n.add_child(l)
	return n


# ------------------------------------------------------------ parcelas ---

## Parcela vacia (solera, estacas y cartel con el precio) o la planta ya
## levantada. Se rehace entera al comprar.
func _build_lote(i: int) -> void:
	var lote: Dictionary = _lotes[i]
	for k in ["cartel", "obra"]:
		if lote.has(k) and is_instance_valid(lote[k]):
			(lote[k] as Node).queue_free()
	lote["anim"] = []
	lote["activa"] = false
	var c: Vector3 = Cfg.PARCELAS[i]
	var obra := Node3D.new()
	obra.position = c
	add_child(obra)
	lote["obra"] = obra
	obra.add_child(Build.mi(Build.caja(Vector3(11.0, 0.12, 9.0)), Assets.concrete_mat, Vector3(0, 0.06, 0)))
	if not plant_owned(i):
		# Estacas con cinta: aqui se va a construir.
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				obra.add_child(Build.mi(Build.caja(Vector3(0.08, 0.9, 0.08)), Assets.plastic_light_mat, Vector3(sx * 5.3, 0.45, sz * 4.3)))
		var p: Dictionary = Cfg.PLANTAS[i]
		var cartel := Node3D.new()
		cartel.position = Vector3(0, 0, 4.6)
		obra.add_child(cartel)
		# Postes DETRAS de la placa (z negativo): antes iban en su mismo plano,
		# la atravesaban y tapaban las letras.
		for sx in [-1.0, 1.0]:
			cartel.add_child(Build.mi(Build.caja(Vector3(0.1, 2.1, 0.1)), Assets.steel_dark_mat, Vector3(sx * 1.35, 1.05, -0.09)))
		cartel.add_child(Build.mi(Build.caja(Vector3(3.2, 1.2, 0.06)), Assets.plastic_mat, Vector3(0, 1.55, 0)))
		cartel.add_child(Build.mi(Build.caja(Vector3(3.2, 0.14, 0.07)), Assets.plastic_light_mat, Vector3(0, 2.15, 0)))
		var l := Label3D.new()
		l.text = "%s\nParcela libre\n%s monedas" % [p["name"], Cfg.fmt_num(int(p["cost"]))]
		l.font = Cfg.fuente("Bold")
		l.font_size = 48
		l.pixel_size = 0.0045
		l.modulate = Color(0.106, 0.122, 0.141)
		l.position = Vector3(0, 1.5, 0.045)
		l.double_sided = false
		Build.encajar(l, 3.2, 1.05)
		cartel.add_child(l)
		Build.fusionar(obra)
		for sx in [-1.0, 1.0]:
			Build.solido(obra, Vector3(0.3, 2.2, 0.3), Vector3(sx * 1.35, 1.1, 4.5))
		return
	match i:
		0: _planta_lavadero(obra, lote)
		1: _planta_envasadora(obra, lote)
		2: _planta_zumos(obra, lote)
		_: _planta_deshidratadora(obra, lote)
	var rotulo := _cartel(String(Cfg.PLANTAS[i]["name"]).to_upper(), Vector3.ZERO, 3.4)
	remove_child(rotulo)
	obra.add_child(rotulo)
	rotulo.position = Vector3(0, 0.0, 4.55) + Vector3(0, 0.9, 0)
	for sx in [-1.0, 1.0]:
		obra.add_child(Build.mi(Build.caja(Vector3(0.08, 1.1, 0.08)), Assets.steel_dark_mat, Vector3(sx * 1.4, 0.55, 4.55 - 0.09)))
	_fundir_obra(obra, lote)
	# La nave de la planta no se atraviesa; el cartel de delante queda libre.
	Build.solido(obra, Vector3(9.4, 3.6, 6.6), Vector3(0, 1.8, -0.6))


## Funde la obra de una planta salvo lo que se mueve (rotores, vapor).
func _fundir_obra(obra: Node3D, lote: Dictionary) -> void:
	var fuera := []
	for a: Dictionary in lote["anim"]:
		if a.has("nodo"):
			fuera.append(a["nodo"])
	Build.fusionar(obra, fuera)


## Cinta transportadora con zanahorias que avanzan cuando la planta trabaja.
func _cinta(obra: Node3D, lote: Dictionary, desde: Vector3, hasta: Vector3, n := 10) -> void:
	var largo := desde.distance_to(hasta)
	var mid := (desde + hasta) * 0.5
	var dir := (hasta - desde).normalized()
	var piv := Node3D.new()
	piv.position = mid
	piv.basis = Basis.looking_at(dir, Vector3.UP)
	obra.add_child(piv)
	piv.add_child(Build.mi(Build.caja(Vector3(0.7, 0.08, largo)), Assets.rubber_mat))
	for sx in [-1.0, 1.0]:
		piv.add_child(Build.mi(Build.caja(Vector3(0.06, 0.22, largo)), Assets.plastic_mat, Vector3(sx * 0.38, 0.06, 0)))
	var patas := int(largo / 1.6) + 1
	for k in patas:
		var p := desde.lerp(hasta, (k + 0.5) / patas)
		obra.add_child(Build.mi(Build.caja(Vector3(0.08, p.y, 0.08)), Assets.steel_dark_mat, Vector3(p.x, p.y * 0.5, p.z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Assets.carrot_loose_mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	obra.add_child(mi)
	(lote["anim"] as Array).append({ "tipo": "cinta", "mm": mm, "a": desde + Vector3(0, 0.08, 0), "b": hasta + Vector3(0, 0.08, 0), "n": n, "f": 0.0 })


func _gira(lote: Dictionary, nodo: Node3D, eje: Vector3, vel: float) -> void:
	(lote["anim"] as Array).append({ "tipo": "gira", "nodo": nodo, "eje": eje, "vel": vel })


func _vapor(obra: Node3D, lote: Dictionary, pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 18
	p.lifetime = 2.8
	p.emitting = false
	p.direction = Vector3(0.2, 1, 0)
	p.spread = 12.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0.25, 0.15, 0)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 2.2
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = Assets.mota_tex()
	m.albedo_color = Color(1, 1, 1, 0.42)
	q.material = m
	p.mesh = q
	obra.add_child(p)
	(lote["anim"] as Array).append({ "tipo": "vapor", "nodo": p })


func _nave(obra: Node3D, ancho: float, fondo: float, alto: float, pos: Vector3, semilla: int) -> void:
	for sx in [-1.0, 1.0]:
		obra.add_child(Build.mi(Build.panel_tablas(fondo, alto, 0.12, int(fondo * 2.4), semilla), Assets.wood_mat, pos + Vector3(sx * ancho * 0.5, alto * 0.5, 0), Vector3(0, PI * 0.5, 0)))
	for sz in [-1.0, 1.0]:
		obra.add_child(Build.mi(Build.panel_tablas(ancho, alto, 0.12, int(ancho * 2.4), semilla + 1), Assets.wood_mat, pos + Vector3(0, alto * 0.5, sz * fondo * 0.5)))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			obra.add_child(Build.mi(Build.caja(Vector3(0.2, alto, 0.2)), Assets.plastic_light_mat, pos + Vector3(sx * ancho * 0.5, alto * 0.5, sz * fondo * 0.5)))
	var cumbre := 1.1
	var ang := atan2(cumbre, ancho * 0.5)
	var largo := (ancho * 0.5 + 0.35) / cos(ang)
	for sx in [-1.0, 1.0]:
		var dir := Vector3(sx * cos(ang), -sin(ang), 0)
		var piv := Node3D.new()
		piv.position = pos + Vector3(0, alto + cumbre + 0.04, 0) + dir * largo * 0.5
		piv.rotation.z = -sx * ang
		obra.add_child(piv)
		piv.add_child(Build.mi(Build.chapa(fondo + 0.6, largo, 0.26, 0.03), Assets.galv_mat, Vector3.ZERO, Vector3(0, PI * 0.5, 0)))
	for sz in [-1.0, 1.0]:
		var tri := PrismMesh.new()
		tri.size = Vector3(ancho, cumbre, 0.12)
		obra.add_child(Build.mi(tri, Assets.wood_mat, pos + Vector3(0, alto + cumbre * 0.5, sz * fondo * 0.5)))


func _planta_lavadero(obra: Node3D, lote: Dictionary) -> void:
	# Cobertizo abierto a un agua sobre la linea de lavado.
	for sx in [-4.6, 0.0, 4.6]:
		obra.add_child(Build.mi(Build.caja(Vector3(0.2, 4.2, 0.2)), Assets.steel_dark_mat, Vector3(sx, 2.1, -3.4)))
		obra.add_child(Build.mi(Build.caja(Vector3(0.2, 3.5, 0.2)), Assets.steel_dark_mat, Vector3(sx, 1.75, 3.0)))
	var piv := Node3D.new()
	piv.position = Vector3(0, 4.0, -0.2)
	piv.rotation.x = atan2(0.7, 6.4)
	obra.add_child(piv)
	piv.add_child(Build.mi(Build.chapa(7.2, 10.4, 0.26, 0.03), Assets.galv_mat, Vector3.ZERO, Vector3(0, PI * 0.5, 0)))
	# Tolva de entrada, cinta, tambor lavador giratorio y salida.
	obra.add_child(Build.mi(Build.caja(Vector3(1.6, 1.1, 1.6)), Assets.plastic_light_mat, Vector3(-3.8, 0.9, 0.2)))
	_cinta(obra, lote, Vector3(-3.2, 1.3, 0.2), Vector3(-1.6, 2.0, 0.2), 6)
	var tambor := Node3D.new()
	tambor.position = Vector3(0.3, 1.9, 0.2)
	obra.add_child(tambor)
	tambor.add_child(Build.mi(Build.tubo(0.9, 3.4, 16), Assets.metal_mat, Vector3.ZERO, Vector3(0, 0, PI * 0.5)))
	for k in 4:
		tambor.add_child(Build.mi(Build.tubo(0.95, 0.1, 16, false), Assets.plastic_light_mat, Vector3(-1.5 + k, 0, 0), Vector3(0, 0, PI * 0.5)))
	_gira(lote, tambor, Vector3.RIGHT, 1.6)
	for sx in [-1.3, 1.3]:
		obra.add_child(Build.mi(Build.caja(Vector3(0.14, 1.1, 1.8)), Assets.steel_dark_mat, Vector3(0.3 + sx, 0.55, 0.2)))
	_cinta(obra, lote, Vector3(2.2, 1.6, 0.2), Vector3(4.2, 0.9, 0.2), 6)
	obra.add_child(Build.mi(Build.cajon(0.95, 0.78, 1.15), Assets.wood_warm_mat, Vector3(4.6, 0.51, 0.2)))
	# Deposito de agua y su tuberia.
	var agua := StandardMaterial3D.new()
	agua.albedo_color = Color(0.32, 0.55, 0.78)
	agua.roughness = 0.35
	Assets.acabado(agua)
	obra.add_child(Build.mi(Build.tubo(0.85, 2.4, 16), agua, Vector3(-3.2, 1.32, -2.6)))
	obra.add_child(Build.mi(Build.tubo(0.07, 3.0, 8), Assets.plastic_light_mat, Vector3(-1.6, 2.6, -1.6), Vector3(0, 0.8, PI * 0.5)))


func _planta_envasadora(obra: Node3D, lote: Dictionary) -> void:
	_nave(obra, 7.0, 5.6, 3.6, Vector3(-1.2, 0, -1.4), 41)
	# Puerta enrollable oscura con lamas.
	obra.add_child(Build.mi(Build.caja(Vector3(2.4, 2.6, 0.06)), Assets.steel_dark_mat, Vector3(-1.2, 1.3, 1.42)))
	for k in 8:
		obra.add_child(Build.mi(Build.caja(Vector3(2.4, 0.04, 0.08)), Assets.galv_mat, Vector3(-1.2, 0.2 + k * 0.32, 1.45)))
	# Cinta de salida hasta el palet de cajas de carton.
	_cinta(obra, lote, Vector3(1.4, 1.1, 0.6), Vector3(4.2, 0.8, 2.4), 8)
	var carton := StandardMaterial3D.new()
	carton.albedo_color = Color(0.76, 0.60, 0.40)
	carton.roughness = 0.9
	carton.vertex_color_use_as_albedo = true
	Assets.acabado(carton)
	obra.add_child(Build.mi(Build.caja(Vector3(1.2, 0.14, 1.0)), Assets.wood_warm_mat, Vector3(4.4, 0.13, 3.2)))
	for y in 3:
		for x in 2:
			for z in 2:
				obra.add_child(Build.mi(Build.caja(Vector3(0.56, 0.4, 0.46)), carton, Vector3(4.12 + x * 0.58, 0.42 + y * 0.42, 2.96 + z * 0.48), Vector3(0, (x + y + z) % 2 * 0.04, 0)))
	# Etiqueta naranja en las cajas: la zanahoria envasada.
	obra.add_child(Build.mi(Build.caja(Vector3(1.1, 0.16, 0.02)), Assets.plastic_light_mat, Vector3(4.42, 0.95, 3.72)))


func _planta_zumos(obra: Node3D, lote: Dictionary) -> void:
	# Tres depositos de acero inoxidable sobre patas.
	for k in 3:
		var p := Vector3(-3.4 + k * 2.6, 0, -1.8)
		for sx in [-0.7, 0.7]:
			for sz in [-0.7, 0.7]:
				obra.add_child(Build.mi(Build.caja(Vector3(0.12, 1.2, 0.12)), Assets.steel_dark_mat, p + Vector3(sx, 0.6, sz)))
		obra.add_child(Build.mi(Build.tubo(1.05, 3.6, 20), Assets.metal_mat, p + Vector3(0, 3.0, 0)))
		var cono := CylinderMesh.new()
		cono.top_radius = 0.15; cono.bottom_radius = 1.05; cono.height = 0.7; cono.radial_segments = 20
		obra.add_child(Build.mi(cono, Assets.metal_mat, p + Vector3(0, 5.15, 0)))
		var fondo := CylinderMesh.new()
		fondo.top_radius = 1.05; fondo.bottom_radius = 0.2; fondo.height = 0.5; fondo.radial_segments = 20
		obra.add_child(Build.mi(fondo, Assets.metal_mat, p + Vector3(0, 0.95, 0)))
		obra.add_child(Build.mi(Build.tubo(1.08, 0.1, 20, false), Assets.plastic_light_mat, p + Vector3(0, 3.0, 0)))
		# Escalera de gato por delante, hasta la boca de arriba.
		for sx in [-0.2, 0.2]:
			obra.add_child(Build.mi(Build.caja(Vector3(0.04, 4.1, 0.04)), Assets.steel_dark_mat, p + Vector3(sx, 3.25, 1.12)))
		for peld in 12:
			obra.add_child(Build.mi(Build.caja(Vector3(0.4, 0.03, 0.03)), Assets.steel_dark_mat, p + Vector3(0, 1.45 + peld * 0.32, 1.12)))
		var aspas := Node3D.new()
		aspas.position = p + Vector3(0, 5.6, 0)
		obra.add_child(aspas)
		aspas.add_child(Build.mi(Build.caja(Vector3(0.7, 0.08, 0.08)), Assets.steel_dark_mat))
		aspas.add_child(Build.mi(Build.caja(Vector3(0.08, 0.08, 0.7)), Assets.steel_dark_mat))
		_gira(lote, aspas, Vector3.UP, 2.4)
	# Tuberia naranja (el zumo) recorriendo los tres depositos.
	obra.add_child(Build.mi(Build.tubo(0.09, 7.2, 8), Assets.plastic_light_mat, Vector3(-0.8, 1.25, -0.4), Vector3(0, 0, PI * 0.5)))
	obra.add_child(Build.mi(Build.tubo(0.09, 2.4, 8), Assets.plastic_light_mat, Vector3(3.0, 1.25, 0.8), Vector3(PI * 0.5, 0, 0)))
	# Caseta de embotellado con su cinta de entrada.
	_nave(obra, 3.4, 3.0, 2.8, Vector3(3.4, 0, 2.2), 51)
	_cinta(obra, lote, Vector3(-4.6, 0.9, 2.4), Vector3(1.6, 0.9, 2.4), 10)


func _planta_deshidratadora(obra: Node3D, lote: Dictionary) -> void:
	# Tunel de secado de chapa con ventiladores arriba y chimenea humeante.
	obra.add_child(Build.mi(Build.caja(Vector3(9.0, 0.3, 3.0)), Assets.concrete_mat, Vector3(0, 0.15, -0.6)))
	obra.add_child(Build.mi(Build.caja_bisel(Vector3(9.0, 2.5, 2.6), 0.12), Assets.galv_mat, Vector3(0, 1.55, -0.6)))
	# Costillas del tunel y compuertas de inspeccion en el frente.
	for k in 6:
		obra.add_child(Build.mi(Build.caja(Vector3(0.12, 2.6, 2.72)), Assets.plastic_light_mat, Vector3(-4.0 + k * 1.6, 1.55, -0.6)))
	for k in 3:
		var x := -2.4 + k * 2.4
		obra.add_child(Build.mi(Build.caja_bisel(Vector3(1.2, 1.5, 0.06), 0.03), Assets.steel_dark_mat, Vector3(x, 1.4, 0.72)))
		obra.add_child(Build.mi(Build.caja(Vector3(0.3, 0.06, 0.06)), Assets.plastic_light_mat, Vector3(x + 0.35, 1.4, 0.77)))
	for k in 3:
		var base := Vector3(-3.0 + k * 3.0, 3.0, -0.6)
		obra.add_child(Build.mi(Build.tubo(0.55, 0.3, 14), Assets.plastic_mat, base))
		var helice := Node3D.new()
		helice.position = base + Vector3(0, 0.18, 0)
		obra.add_child(helice)
		for a in 3:
			helice.add_child(Build.mi(Build.caja(Vector3(0.9, 0.03, 0.16)), Assets.steel_dark_mat, Vector3.ZERO, Vector3(0, a * TAU / 3.0, 0.2)))
		_gira(lote, helice, Vector3.UP, 7.0)
	obra.add_child(Build.mi(Build.tubo(0.32, 6.0, 12), Assets.steel_dark_mat, Vector3(4.2, 3.0, -2.9)))
	obra.add_child(Build.mi(Build.tubo(0.4, 0.3, 12), Assets.plastic_light_mat, Vector3(4.2, 6.1, -2.9)))
	_vapor(obra, lote, Vector3(4.2, 6.3, -2.9))
	# Entrada y salida del tunel, y sacos de producto seco.
	_cinta(obra, lote, Vector3(-5.2, 0.8, 2.2), Vector3(-4.6, 1.2, -0.6), 4)
	_cinta(obra, lote, Vector3(4.6, 1.2, -0.6), Vector3(5.0, 0.8, 2.6), 4)
	var saco := StandardMaterial3D.new()
	saco.albedo_color = Color(0.93, 0.90, 0.82)
	saco.roughness = 0.92
	saco.vertex_color_use_as_albedo = true
	Assets.acabado(saco)
	for k in 6:
		obra.add_child(Build.mi(Build.caja(Vector3(0.62, 0.3, 0.9)), saco, Vector3(2.0 + (k % 3) * 0.66, 0.27 + (k / 3) * 0.31, 3.0), Vector3(0, (k % 2) * 0.08, 0)))


func _animar(dt: float) -> void:
	for lote: Dictionary in _lotes:
		if not lote.has("anim"):
			continue
		var on: bool = lote["activa"]
		for a: Dictionary in lote["anim"]:
			match a["tipo"]:
				"gira":
					var n: Node3D = a["nodo"]
					if on:
						n.rotate(a["eje"], float(a["vel"]) * dt)
				"vapor":
					(a["nodo"] as CPUParticles3D).emitting = on
				"cinta":
					var mm: MultiMesh = a["mm"]
					var cnt: int = a["n"]
					if on:
						a["f"] = fmod(float(a["f"]) + dt * 0.35, 1.0)
					mm.visible_instance_count = cnt if on else 0
					var pa: Vector3 = a["a"]
					var pb: Vector3 = a["b"]
					var dir := (pb - pa).normalized()
					for k in cnt:
						var u := fmod(float(a["f"]) + float(k) / cnt, 1.0)
						# Tumbadas a lo largo de la cinta, cada una con su giro.
						var b := Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, k * 1.7)
						mm.set_instance_transform(k, Transform3D(b.scaled(Vector3.ONE * 1.5), pa.lerp(pb, u)))
