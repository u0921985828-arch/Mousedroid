extends Node3D
## Maquina de recoleccion. Cuatro niveles (Cfg.MAQUINAS), cada una con su
## modelo y la misma cabeza: elige un sector asignado, lo recorre surco a surco
## por pasadas en zigzag, arranca lo que pasa bajo su cabezal y, con la tolva
## llena, sale por la portera a descargar en el granero.
##
## No colisiona con nada: se mueve por puntos de ruta. La valla y la portera
## se respetan con la ruta (patio -> portera -> campo), no con fisica.

const Build := preload("res://src/Build.gd")

signal delivered(n: int)

## Pies del conductor en el marco de la maquina: sobre el suelo de su cabina.
## 0 y 1 en cabina, 2 y 3 sobre el lomo (las autonomas no tienen cabina).
const ASIENTOS := [Vector3(0.0, 1.46, -0.5), Vector3(0.0, 2.12, -1.6), Vector3(0.0, 2.45, 0.6), Vector3(0.0, 2.45, 0.6)]
const CAMARAS := [Vector3(1.0, 2.2, 8.5), Vector3(1.2, 2.6, 9.5), Vector3(1.3, 2.8, 10.5), Vector3(1.4, 3.2, 11.5)]
## Las alas del cabezal se pliegan hacia arriba para pasar por la portera (7,2 m
## de luz) y se abren al entrar en el campo. Angulo de plegado y tiempo (s).
const PLIEGUE_ANGULO := 1.75
const PLIEGUE_TIEMPO := 1.1
var tier := 0
var field: Field
var deposit: Deposit
var farm: Node                     ## Farm: reparte los sectores
var acarreo: Node                  ## Acarreo: la carga que vuela de la tolva al granero
var parking := Vector3.ZERO

var carga := 0
var estado := "patio"              ## patio, ida, cosecha, a_descargar, descarga
var sector := -1
var trabajando := false            ## algo que mostrar en la hoja de Granja

var _pasada := 0
var _ruta: Array[Vector3] = []
var _franja := Vector4.ZERO        ## z0, z1 de los surcos de la pasada; x de ida y vuelta
var _yaw := PI                     ## mirando al campo (+Z) desde el patio
var _wait := 0.0
var _ruedas: Array[Node3D] = []
var _rodillos: Array[Node3D] = []
var _baliza: StandardMaterial3D
var _tolva_mm: MultiMesh
var _polvo: CPUParticles3D
var _cabezal := 2.0                ## distancia del centro a la franja que arranca
var _radio_rueda := 0.5
var _t := 0.0
var conductor: Node3D              ## el jugador, si va al volante
var _mando := Vector2.ZERO         ## x: derecha, y: adelante (-1..1)
var _cosechando := false
var _alas: Array[Dictionary] = []   ## { piv: Node3D, lado: float, rod: Array }
var _pliegue := 1.0                 ## 1 plegado (patio y portera), 0 abierto


func spec() -> Dictionary:
	return Cfg.MAQUINAS[tier]


func filas() -> int:
	return int(spec()["filas"])


func tolva() -> int:
	return int(spec()["tolva"])


func _ready() -> void:
	match tier:
		0: _modelo_arrastrada()
		1: _modelo_autopropulsada()
		2: _modelo_autonoma(false)
		_: _modelo_autonoma(true)
	_build_polvo()
	# Chasis en una malla por material; ruedas, rodillos y alas se mueven: aparte.
	var mov: Array = []
	mov.append_array(_ruedas)
	mov.append_array(_rodillos)
	for a in _alas:
		mov.append(a["piv"])
	Build.fusionar($Chasis as Node3D, mov)
	for r in _ruedas:
		Build.fusionar(r)
	# Cada ala, en una malla por material; sus rodillos siguen girando sueltos.
	for a in _alas:
		Build.fusionar(a["piv"] as Node3D, a["rod"])
	position = parking
	rotation.y = _yaw
	_aplicar_pliegue()


# ------------------------------------------------------------ cerebro ---

func estado_texto() -> String:
	match estado:
		"patio": return "En el patio"
		"ida": return "Va a %s" % Cfg.sector_name(sector) if sector >= 0 else "En camino"
		"manual": return "Conduces · %d/%d" % [carga, tolva()]
		"cosecha": return "Cosechando %s · %d/%d" % [Cfg.sector_name(sector), carga, tolva()]
		"a_descargar": return "Al granero · %d/%d" % [carga, tolva()]
		"descarga": return "Descargando %d" % carga
		"aparcar": return "Vuelve al patio"
	return ""


func tick(dt: float) -> void:
	_t += dt
	_polvo.emitting = false
	match estado:
		"patio":
			_wait -= dt
			if _wait <= 0.0:
				_wait = 1.0
				_buscar_sector()
		"ida":
			if _sector_agotado():
				_soltar_y_seguir()
			elif _seguir(dt, false):
				_empezar_pasada()
		"cosecha":
			if _sector_agotado():
				_soltar_y_seguir()
				return
			var llegado := _seguir(dt, true)
			_arrancar()
			if carga >= tolva():
				_ir_a_descargar()
			elif llegado:
				_pasada += 1
				if not _planear_pasada():
					_soltar_y_seguir()
		"a_descargar":
			if _seguir(dt, false):
				estado = "descarga"
				_wait = 2.2
				_vuelca()
		"descarga":
			_wait -= dt
			_girar_hacia(deposit.global_position, dt)
			if _wait <= 0.0:
				if sector >= 0 and not _sector_agotado():
					_ruta = _ruta_al_campo(_inicio_pasada())
					estado = "ida"
				else:
					_soltar_y_seguir()
		"aparcar":
			if _seguir(dt, false):
				estado = "patio"
				_wait = 1.0
		"manual":
			_manual(dt)
	_animar(dt)


## La tolva vuelca: lo que lleva sale del tope y cuenta al caer en el monton.
func _vuelca() -> void:
	var n := carga
	carga = 0
	_llenar_tolva()
	if n > 0 and acarreo != null:
		acarreo.enviar(position + Vector3(0, 1.6, 0), deposit.punto_pila(), n, 1.6, Callable(self, "_entregado"))


func _entregado(n: int) -> void:
	delivered.emit(n)


func _buscar_sector() -> void:
	var s: int = farm.next_sector(self)
	if s < 0:
		return
	sector = s
	_pasada = 0
	if not _planear_pasada():
		_soltar_y_seguir()
		return
	_ruta = _ruta_al_campo(_inicio_pasada())
	estado = "ida"


func _sector_agotado() -> bool:
	return sector < 0 or field.sector_state[sector] != 1 or field.alive_count[sector] == 0


## Suelta el sector y busca otro; si no hay, descarga lo que lleve y aparca.
func _soltar_y_seguir() -> void:
	farm.release(self)
	sector = -1
	var s: int = farm.next_sector(self)
	if s >= 0:
		sector = s
		_pasada = 0
		if _planear_pasada():
			_ruta = _ruta_al_campo(_inicio_pasada())
			estado = "ida"
			return
		farm.release(self)
		sector = -1
	if carga > 0:
		_ir_a_descargar()
	else:
		_ruta = _ruta_al_patio(parking)
		estado = "aparcar"


func _ir_a_descargar() -> void:
	_ruta = _ruta_al_patio(deposit.unload_point())
	estado = "a_descargar"


## Coloca _franja en la siguiente pasada con algo que arrancar. Devuelve false
## si ya no queda ninguna en el sector.
func _planear_pasada() -> bool:
	var n_pasadas := int(ceil(float(Field.FILAS) / filas()))
	var origin := Cfg.sector_center(sector) - Vector3(Cfg.SECTOR_SIZE, 0, Cfg.SECTOR_SIZE) * 0.5
	while _pasada < n_pasadas:
		# La ultima pasada se corre hacia dentro: el cabezal entero queda sobre el
		# sector en vez de colgar sobre el vecino. Repasa surcos ya limpios.
		var f0 := mini(_pasada * filas(), maxi(Field.FILAS - filas(), 0))
		var f1 := mini(f0 + filas(), Field.FILAS) - 1
		var z0 := origin.z + Field.fila_z(f0) - 0.45
		var z1 := origin.z + Field.fila_z(f1) + 0.45
		var hay := field.query_rect(sector, origin.x - 1.0, origin.x + Cfg.SECTOR_SIZE + 1.0, z0, z1, 1)
		if not hay.is_empty():
			var ida := _pasada % 2 == 0
			# La cabecera se pasa lo que mide el cabezal: si va detras (remolque),
			# el tractor tiene que salir mas para que el cabezal limpie la punta.
			var ext := 2.0 + absf(_cabezal)
			var xa := origin.x - ext
			var xb := origin.x + Cfg.SECTOR_SIZE + ext
			_franja = Vector4(z0, z1, xa if ida else xb, xb if ida else xa)
			if estado == "cosecha":
				_ruta = [_inicio_pasada(), Vector3(_franja.w, 0, (z0 + z1) * 0.5)]
			return true
		_pasada += 1
	return false


func _inicio_pasada() -> Vector3:
	return Vector3(_franja.z, 0, (_franja.x + _franja.y) * 0.5)


func _empezar_pasada() -> void:
	estado = "cosecha"
	_ruta = [Vector3(_franja.w, 0, (_franja.x + _franja.y) * 0.5)]


## Lo que pasa bajo el cabezal sale de la tierra y entra en la tolva.
func _arrancar() -> void:
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var cab := position + fwd * _cabezal
	var ids := field.query_rect(sector, cab.x - 0.9, cab.x + 0.9, _franja.x, _franja.y, tolva() - carga)
	var n := 0
	for id in ids:
		if field.reap(id):
			n += 1
	if n > 0:
		carga += n
		_llenar_tolva()


# --------------------------------------------------------------- manual ---

## Donde se sienta quien conduce, en el mundo.
func asiento() -> Vector3:
	return global_transform * ASIENTOS[clampi(tier, 0, 3)]


## Altura de los ojos sobre el suelo del asiento: sentado en la cabina (de pie
## en la arrancadora y en el techo de la autonoma).
func ojo() -> float:
	return [1.0, 1.0, 1.62, 1.62][clampi(tier, 0, 3)]


## Camara exterior (derecha, arriba, atras) segun lo grande que es la maquina.
func camara_exterior() -> Vector3:
	return CAMARAS[clampi(tier, 0, 3)]


func subir(p: Node3D) -> void:
	farm.release(self)
	sector = -1
	_ruta.clear()
	conductor = p
	estado = "manual"
	trabajando = true
	_mando = Vector2.ZERO
	_wait = 0.6


## Deja el volante: la maquina sigue sola (descarga lo que lleve o busca sector).
func bajar() -> void:
	conductor = null
	_mando = Vector2.ZERO
	_cosechando = false
	_soltar_y_seguir()


func conducir(wish: Vector2) -> void:
	_mando = wish


## Zonas que no se pisan en el patio: la nave del granero con su silo y las
## parcelas de las plantas.
func _bloqueado(p: Vector3) -> bool:
	var d := deposit.global_position
	if p.x > d.x - 5.6 and p.x < d.x + 9.6 and p.z > d.z - 13.0 and p.z < d.z + 1.2:
		return true
	for c: Vector3 in Cfg.PARCELAS:
		if absf(p.x - c.x) < 6.4 and absf(p.z - c.z) < 5.4:
			return true
	return false


func _manual(dt: float) -> void:
	_polvo.emitting = false
	var avance := clampf(_mando.y, -1.0, 1.0)
	# Al volante rinde algo mas que sola, pero sin pasar de lo que se puede llevar.
	var vmax := minf(float(spec()["vel"]) * 1.5, 8.5)
	var paso := avance * (vmax if avance > 0.0 else vmax * 0.5) * dt
	# Gira solo si se mueve; en marcha atras el volante se invierte.
	if absf(avance) > 0.05:
		_yaw -= _mando.x * 1.05 * dt * signf(avance)
	rotation.y = _yaw
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var antes := position
	position += fwd * paso
	position = Player.confine(position)
	if _bloqueado(position):
		position = antes
		paso = 0.0
	for r in _ruedas:
		r.rotation.x -= paso / _radio_rueda
	_polvo.emitting = absf(paso) > 0.0005 and position.z > _valla()
	_cosechando = avance > 0.1 and carga < tolva()
	if _cosechando:
		_cosecha_libre(fwd)
	# Junto al granero la tolva vuelca sola, a ratos.
	if carga > 0 and position.distance_to(deposit.unload_point()) < 8.0 and absf(avance) < 0.4:
		_wait -= dt
		if _wait <= 0.0:
			_wait = 1.6
			_vuelca()
	else:
		_wait = 0.6


## Lo que cae bajo el cabezal sale de la tierra, sea del sector que sea.
func _cosecha_libre(fwd: Vector3) -> void:
	var cab := position + fwd * _cabezal
	var medio := 0.9 * filas() + 0.2
	var ids := field.query_cone(cab, fwd, medio + 1.4, 180.0, tolva() - carga)
	var lado := Vector3(fwd.z, 0, -fwd.x)
	var n := 0
	for id in ids:
		var d := field.crop_pos[id] - cab
		if absf(d.dot(lado)) <= medio and absf(d.dot(fwd)) <= 1.1:
			if field.reap(id):
				n += 1
	if n > 0:
		carga += n
		_llenar_tolva()


# --------------------------------------------------------------- rutas ---

func _valla() -> float:
	return -(Cfg.FIELD_SIZE * 0.5 + 3.0)


func _ruta_al_campo(destino: Vector3) -> Array[Vector3]:
	var r: Array[Vector3] = []
	if position.z < _valla() + 0.5:
		r.append(Vector3(Cfg.GATE_X, 0, _valla() - 6.0))
		r.append(Vector3(Cfg.GATE_X, 0, _valla() + 6.0))
	r.append(destino)
	return r


func _ruta_al_patio(destino: Vector3) -> Array[Vector3]:
	var r: Array[Vector3] = []
	if position.z > _valla() - 0.5:
		r.append(Vector3(Cfg.GATE_X, 0, _valla() + 6.0))
		r.append(Vector3(Cfg.GATE_X, 0, _valla() - 6.0))
	r.append(destino)
	return r


## Avanza por la ruta. Devuelve true al llegar al ultimo punto.
func _seguir(dt: float, cosechando: bool) -> bool:
	trabajando = estado != "patio"
	if _ruta.is_empty():
		return true
	var meta := _ruta[0]
	var to := meta - position
	to.y = 0.0
	var d := to.length()
	if d < 0.35:
		_ruta.remove_at(0)
		return _ruta.is_empty()
	var dif := _girar_hacia(meta, dt)
	var vel := float(spec()["vel"]) * (1.0 if cosechando else 1.7)
	# En los giros cerrados frena hasta casi parar y gira sobre si misma. Con un
	# suelo de velocidad (era 0,18) la maquina rodeaba el punto en un circulo mas
	# ancho que el margen de llegada y no llegaba nunca: se vio con las nuevas,
	# que van el doble de rapido.
	vel *= clampf(cos(dif), 0.0, 1.0)
	var paso := minf(vel * dt, d)
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	position += fwd * paso
	for r in _ruedas:
		r.rotation.x -= paso / _radio_rueda
	_polvo.emitting = paso > 0.0005 and position.z > _valla()
	return false


## Gira hacia el punto a su velocidad. Devuelve el angulo que aun le falta.
func _girar_hacia(meta: Vector3, dt: float) -> float:
	var to := meta - position
	if Vector2(to.x, to.z).length() < 0.05:
		return 0.0
	var want := atan2(-to.x, -to.z)
	var dif := wrapf(want - _yaw, -PI, PI)
	_yaw += clampf(dif, -1.1 * dt, 1.1 * dt)
	rotation.y = _yaw
	return absf(wrapf(want - _yaw, -PI, PI))


# ------------------------------------------------------------ aspecto ---

func _animar(dt: float) -> void:
	var activo := estado == "cosecha" or (estado == "manual" and _cosechando)
	for r in _rodillos:
		r.rotation.x += dt * (9.0 if activo else 1.5)
	# Las alas se pliegan junto a la portera y se abren ya dentro del campo.
	var objetivo := 1.0 if position.z < _valla() + 7.0 else 0.0
	if _pliegue != objetivo:
		_pliegue = move_toward(_pliegue, objetivo, dt / PLIEGUE_TIEMPO)
		_aplicar_pliegue()
	if _baliza != null:
		var on := trabajando and fmod(_t, 0.9) < 0.45
		_baliza.emission_energy_multiplier = 4.0 if on else 0.3
	# Traqueteo del motor: un milimetro arriba y abajo.
	if has_node("Chasis"):
		($Chasis as Node3D).position.y = sin(_t * 31.0) * 0.006 * (1.0 if trabajando else 0.3)


func _aplicar_pliegue() -> void:
	var k := smoothstep(0.0, 1.0, _pliegue)
	for a in _alas:
		(a["piv"] as Node3D).rotation.z = float(a["lado"]) * PLIEGUE_ANGULO * k


func _llenar_tolva() -> void:
	if _tolva_mm != null:
		_tolva_mm.visible_instance_count = int(round(float(carga) / tolva() * _tolva_mm.instance_count))


func _build_polvo() -> void:
	_polvo = CPUParticles3D.new()
	_polvo.amount = 24
	_polvo.lifetime = 1.4
	_polvo.local_coords = false
	_polvo.emitting = false
	_polvo.position = Vector3(0, 0.3, 1.2)
	_polvo.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_polvo.emission_box_extents = Vector3(minf(filas() * 0.9, 4.0), 0.1, 0.3)   # el tramo central; las alas van plegadas en el patio
	_polvo.direction = Vector3(0, 1, 0.6)
	_polvo.spread = 35.0
	_polvo.initial_velocity_min = 0.4
	_polvo.initial_velocity_max = 1.1
	_polvo.gravity = Vector3(0, -0.6, 0)
	_polvo.scale_amount_min = 0.25
	_polvo.scale_amount_max = 0.6
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = Assets.mota_tex()
	m.albedo_color = Color(0.55, 0.44, 0.30, 0.35)
	q.material = m
	_polvo.mesh = q
	add_child(_polvo)


# ------------------------------------------------------------- modelos ---
# Todas miran a -Z. Blanco de equipo, naranja de seguridad en lo que se mueve
# o se agarra, chasis oscuro y goma. Las piezas salen de Build y comparten
# acabado con el granero: maquinas y nave son de la misma finca.

func _chasis() -> Node3D:
	var c := Node3D.new()
	c.name = "Chasis"
	add_child(c)
	return c


func _rueda(c: Node3D, pos: Vector3, radio: float, ancho: float, tacos := 14) -> void:
	var piv := Node3D.new()
	piv.position = pos
	c.add_child(piv)
	var r := Build.mi(Build.tubo(radio, ancho, 18), Assets.rubber_mat, Vector3.ZERO, Vector3(0, 0, PI * 0.5))
	piv.add_child(r)
	# Tacos de la cubierta: dan la vuelta y se ve que gira.
	for k in tacos:
		var a := TAU * k / tacos
		piv.add_child(Build.mi(Build.caja(Vector3(ancho * 0.96, radio * 0.12, radio * 0.2)), Assets.rubber_mat,
			Vector3(0, sin(a) * radio, cos(a) * radio), Vector3(a, 0, 0)))
	# Llanta: el disco de color que delata el giro.
	piv.add_child(Build.mi(Build.tubo(radio * 0.58, ancho + 0.02, 12), Assets.plastic_light_mat, Vector3.ZERO, Vector3(0, 0, PI * 0.5)))
	piv.add_child(Build.mi(Build.caja(Vector3(ancho + 0.05, radio * 0.9, 0.06)), Assets.steel_dark_mat))
	_ruedas.append(piv)
	_radio_rueda = radio


## Cabezal arrancador: por cada fila, un par de correas inclinadas que pinzan
## las hojas y sacan la zanahoria, con su rodillo arriba y abajo.
func _cabezal_modelo(c: Node3D, z: float, n: int, alto := 1.0) -> void:
	var ancho := n * 1.8
	c.add_child(Build.mi(Build.caja(Vector3(ancho, 0.16, 0.22)), Assets.steel_dark_mat, Vector3(0, alto * 0.9, z + 0.4)))
	for i in n:
		var x := -ancho * 0.5 + 0.9 + i * 1.8
		for s in [-0.09, 0.09]:
			c.add_child(Build.mi(Build.caja(Vector3(0.06, 0.12, 1.55)), Assets.rubber_mat, Vector3(x + s, alto * 0.55, z), Vector3(-0.55, 0, 0)))
		# Puntero divisor: la nariz naranja que abre la fila.
		var punta := PrismMesh.new()
		punta.size = Vector3(0.34, 0.5, 0.26)
		c.add_child(Build.mi(punta, Assets.plastic_light_mat, Vector3(x, 0.16, z - 0.75), Vector3(-PI * 0.5, 0, 0)))
		for zz in [z - 0.55, z + 0.6]:
			var rod := Node3D.new()
			rod.position = Vector3(x, alto * 0.55 + (zz - z) * 0.6, zz)
			c.add_child(rod)
			rod.add_child(Build.mi(Build.tubo(0.07, 0.34, 8), Assets.plastic_mat, Vector3.ZERO, Vector3(0, 0, PI * 0.5)))
			_rodillos.append(rod)
	# Capota naranja sobre las correas y escudos laterales: el cabezal se lee
	# como la boca ancha de la maquina, no como un palo.
	c.add_child(Build.mi(Build.caja_bisel(Vector3(ancho + 0.1, 0.12, 1.25), 0.05), Assets.plastic_light_mat, Vector3(0, alto * 1.02, z + 0.1), Vector3(-0.3, 0, 0)))
	for sx in [-1.0, 1.0]:
		c.add_child(Build.mi(Build.caja_bisel(Vector3(0.1, 0.8, 1.5), 0.04), Assets.plastic_light_mat, Vector3(sx * ancho * 0.5, alto * 0.55, z)))
		# Patin que roza el suelo.
		c.add_child(Build.mi(Build.caja(Vector3(0.12, 0.06, 1.2)), Assets.steel_dark_mat, Vector3(sx * ancho * 0.5, 0.06, z - 0.1)))
	for i in n - 1:
		c.add_child(Build.mi(Build.caja(Vector3(0.06, 0.6, 1.3)), Assets.plastic_mat, Vector3(-ancho * 0.5 + 1.8 * (i + 1), alto * 0.5, z)))


## Tolva con zanahorias que se ven subir a medida que se llena.
func _tolva(c: Node3D, centro: Vector3, tam: Vector3, n_vis: int) -> void:
	# Paredes de chapa con el borde naranja.
	for sx in [-1.0, 1.0]:
		c.add_child(Build.mi(Build.caja(Vector3(0.06, tam.y, tam.z)), Assets.plastic_mat, centro + Vector3(sx * tam.x * 0.5, 0, 0)))
	for sz in [-1.0, 1.0]:
		c.add_child(Build.mi(Build.caja(Vector3(tam.x, tam.y, 0.06)), Assets.plastic_mat, centro + Vector3(0, 0, sz * tam.z * 0.5)))
	c.add_child(Build.mi(Build.caja(Vector3(tam.x, 0.06, tam.z)), Assets.steel_dark_mat, centro - Vector3(0, tam.y * 0.5, 0)))
	c.add_child(Build.mi(Build.caja(Vector3(tam.x + 0.12, 0.08, 0.1)), Assets.plastic_light_mat, centro + Vector3(0, tam.y * 0.5, tam.z * 0.5)))
	c.add_child(Build.mi(Build.caja(Vector3(tam.x + 0.12, 0.08, 0.1)), Assets.plastic_light_mat, centro + Vector3(0, tam.y * 0.5, -tam.z * 0.5)))
	_tolva_mm = MultiMesh.new()
	_tolva_mm.transform_format = MultiMesh.TRANSFORM_3D
	_tolva_mm.mesh = Assets.carrot_loose_mesh
	_tolva_mm.instance_count = n_vis
	_tolva_mm.visible_instance_count = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + tier
	for i in n_vis:
		var f := float(i) / n_vis
		var p := centro + Vector3(rng.randf_range(-0.42, 0.42) * tam.x, -tam.y * 0.45 + f * tam.y * 0.95, rng.randf_range(-0.42, 0.42) * tam.z)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.4, 0.4))
		_tolva_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * 1.6), p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _tolva_mm
	c.add_child(mmi)


func _cabina(c: Node3D, centro: Vector3, tam: Vector3) -> void:
	# Bastidor blanco, cristales oscuros en las cuatro caras, techo naranja.
	c.add_child(Build.mi(Build.caja_bisel(tam * Vector3(1.0, 0.96, 1.0), 0.1), Assets.steel_dark_mat, centro))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			c.add_child(Build.mi(Build.caja(Vector3(0.08, tam.y, 0.08)), Assets.plastic_mat, centro + Vector3(sx * tam.x * 0.5, 0, sz * tam.z * 0.5)))
	c.add_child(Build.mi(Build.caja_bisel(Vector3(tam.x + 0.2, 0.16, tam.z + 0.2), 0.07), Assets.plastic_light_mat, centro + Vector3(0, tam.y * 0.5 + 0.05, 0)))
	c.add_child(Build.mi(Build.caja(Vector3(tam.x, 0.12, tam.z)), Assets.plastic_mat, centro - Vector3(0, tam.y * 0.5, 0)))


func _baliza_en(c: Node3D, pos: Vector3) -> void:
	_baliza = StandardMaterial3D.new()
	_baliza.albedo_color = Color(1.0, 0.55, 0.12)
	_baliza.emission_enabled = true
	_baliza.emission = Color(1.0, 0.5, 0.08)
	_baliza.emission_energy_multiplier = 0.3
	c.add_child(Build.mi(Build.tubo(0.09, 0.16, 10), _baliza, pos))
	c.add_child(Build.mi(Build.tubo(0.11, 0.05, 10), Assets.steel_dark_mat, pos - Vector3(0, 0.1, 0)))


## Cabezal de `n` surcos en tres piezas: un tramo central que cabe por la
## portera y dos alas que se pliegan. Cada ala lleva su rueda de apoyo en la
## punta, como las sembradoras anchas de verdad.
func _cabezal_ancho(c: Node3D, z: float, n: int, alto: float) -> void:
	var centro := 3 if n % 2 == 1 else 4
	_cabezal_modelo(c, z, centro, alto)
	var w := (n - centro) / 2
	for lado in [-1.0, 1.0]:
		_ala(c, lado, centro, w, z, alto)


func _ala(c: Node3D, lado: float, centro: int, w: int, z: float, alto: float) -> void:
	var piv := Node3D.new()
	piv.position = Vector3(lado * centro * Cfg.PASO_SURCO * 0.5, 0, 0)
	c.add_child(piv)
	var cont := Node3D.new()
	cont.position = Vector3(lado * w * Cfg.PASO_SURCO * 0.5, 0, 0)
	piv.add_child(cont)
	var antes := _rodillos.size()
	_cabezal_modelo(cont, z, w, alto)
	var rod: Array = _rodillos.slice(antes)
	# Larguero que une el ala al tramo central y rueda de apoyo en la punta.
	var largo := w * Cfg.PASO_SURCO
	piv.add_child(Build.mi(Build.caja(Vector3(largo, 0.12, 0.14)), Assets.steel_dark_mat, Vector3(lado * largo * 0.5, alto * 1.0, z + 1.05)))
	var punta := lado * (largo - 0.15)
	piv.add_child(Build.mi(Build.caja(Vector3(0.08, alto * 0.9, 0.08)), Assets.steel_dark_mat, Vector3(punta, alto * 0.5, z + 1.05)))
	piv.add_child(Build.mi(Build.tubo(0.26, 0.18, 10), Assets.rubber_mat, Vector3(punta, 0.26, z + 1.05), Vector3(0, 0, PI * 0.5)))
	_alas.append({ "piv": piv, "lado": lado, "rod": rod })


func _modelo_arrastrada() -> void:
	var c := _chasis()
	# Tractor delante y la cosechadora detras, enganchada: el cabezal va bajo
	# el remolque, asi que arranca por detras del centro.
	_cabezal = -1.4
	c.add_child(Build.mi(Build.caja_bisel(Vector3(1.1, 0.62, 2.6), 0.18), Assets.plastic_light_mat, Vector3(0, 1.05, -2.2)))
	c.add_child(Build.mi(Build.caja_bisel(Vector3(1.0, 0.2, 2.45), 0.09), Assets.plastic_mat, Vector3(0, 1.44, -2.25)))
	c.add_child(Build.mi(Build.caja(Vector3(0.9, 0.4, 0.08)), Assets.steel_dark_mat, Vector3(0, 1.05, -3.52)))
	c.add_child(Build.mi(Build.tubo(0.06, 0.9, 8), Assets.steel_dark_mat, Vector3(0.35, 1.9, -2.9)))
	_cabina(c, Vector3(0, 2.05, -0.75), Vector3(1.4, 1.3, 1.4))
	for sx in [-1.0, 1.0]:
		_rueda(c, Vector3(sx * 0.95, 0.85, -0.75), 0.85, 0.48, 18)
		_rueda(c, Vector3(sx * 0.82, 0.48, -3.0), 0.48, 0.3, 14)
		c.add_child(Build.mi(Build.caja_bisel(Vector3(0.58, 0.1, 1.9), 0.04), Assets.plastic_light_mat, Vector3(sx * 0.95, 1.78, -0.75)))
	# Lanza de enganche y remolque cosechador.
	c.add_child(Build.mi(Build.caja(Vector3(0.14, 0.14, 1.6)), Assets.steel_dark_mat, Vector3(0, 0.75, 0.55)))
	c.add_child(Build.mi(Build.caja(Vector3(2.4, 0.2, 3.4)), Assets.steel_dark_mat, Vector3(0, 0.8, 2.9)))
	_cabezal_ancho(c, 1.6, filas(), 1.0)
	_tolva(c, Vector3(0, 1.65, 3.3), Vector3(2.2, 1.1, 2.0), 50)
	for sx in [-1.0, 1.0]:
		_rueda(c, Vector3(sx * 1.35, 0.55, 3.6), 0.55, 0.36, 14)
	# Elevador de cinta del cabezal a la tolva.
	c.add_child(Build.mi(Build.caja(Vector3(0.5, 0.1, 1.8)), Assets.rubber_mat, Vector3(0, 1.4, 2.25), Vector3(0.55, 0, 0)))
	_baliza_en(c, Vector3(0, 2.82, -0.75))


func _modelo_autopropulsada() -> void:
	var c := _chasis()
	_cabezal = 3.4
	c.add_child(Build.mi(Build.caja(Vector3(2.6, 0.35, 5.6)), Assets.steel_dark_mat, Vector3(0, 1.0, 0.4)))
	c.add_child(Build.mi(Build.caja_bisel(Vector3(2.5, 1.0, 1.8), 0.2), Assets.plastic_mat, Vector3(0, 1.7, 2.6)))
	c.add_child(Build.mi(Build.caja_bisel(Vector3(2.4, 0.14, 1.7), 0.06), Assets.plastic_light_mat, Vector3(0, 2.26, 2.6)))
	# Rejilla del motor en el costado.
	for k in 5:
		c.add_child(Build.mi(Build.caja(Vector3(0.05, 0.6, 0.12)), Assets.steel_dark_mat, Vector3(1.27, 1.75, 2.6 + (k - 2) * 0.3)))
	_cabina(c, Vector3(0, 2.75, -1.6), Vector3(1.8, 1.4, 1.6))
	for sx in [-1.0, 1.0]:
		_rueda(c, Vector3(sx * 1.45, 0.95, -1.4), 0.95, 0.6, 20)
		_rueda(c, Vector3(sx * 1.35, 0.7, 2.6), 0.7, 0.5, 16)
	_cabezal_ancho(c, -3.0, filas(), 1.1)
	_tolva(c, Vector3(0, 2.1, 0.55), Vector3(2.5, 1.4, 2.6), 70)
	c.add_child(Build.mi(Build.caja(Vector3(0.6, 0.1, 2.4)), Assets.rubber_mat, Vector3(0, 1.6, -1.95), Vector3(0.5, 0, 0)))
	c.add_child(Build.mi(Build.tubo(0.08, 1.0, 8), Assets.steel_dark_mat, Vector3(0.9, 3.0, 2.2)))
	_baliza_en(c, Vector3(0, 3.6, -1.6))


## La autonoma y su version XL comparten cuerpo; la XL lleva tolva doble, mastil
## alto y la franja de luz en cian para que se distingan de lejos.
func _modelo_autonoma(xl: bool) -> void:
	var c := _chasis()
	_cabezal = 3.9
	# Sin cabina: un cuerpo redondeado, orugas y un mastil de sensores.
	for sx in [-1.0, 1.0]:
		var oruga := Build.mi(Build.caja_bisel(Vector3(0.7, 1.0, 5.6), 0.42), Assets.rubber_mat, Vector3(sx * 1.6, 0.55, 0.3))
		c.add_child(oruga)
		for k in 4:
			_rueda(c, Vector3(sx * 1.6, 0.5, -1.8 + k * 1.4), 0.42, 0.74, 8)
		c.add_child(Build.mi(Build.caja_bisel(Vector3(0.8, 0.14, 4.9), 0.06), Assets.plastic_light_mat, Vector3(sx * 1.6, 1.1, 0.3)))
	c.add_child(Build.mi(Build.caja_bisel(Vector3(2.6, 1.3, 5.2), 0.34), Assets.plastic_mat, Vector3(0, 1.75, 0.5)))
	# Faldon oscuro y franja naranja a lo largo: rompen el bloque blanco.
	c.add_child(Build.mi(Build.caja_bisel(Vector3(2.66, 0.34, 5.0), 0.1), Assets.steel_dark_mat, Vector3(0, 1.22, 0.5)))
	for sx in [-1.0, 1.0]:
		c.add_child(Build.mi(Build.caja(Vector3(0.03, 0.14, 3.6)), Assets.plastic_light_mat, Vector3(sx * 1.31, 1.95, 0.7)))
		# Faros delanteros.
		c.add_child(Build.mi(Build.caja_bisel(Vector3(0.36, 0.16, 0.06), 0.03), Assets.steel_dark_mat, Vector3(sx * 0.95, 1.55, -2.12)))
	var morro := PrismMesh.new()
	morro.size = Vector3(2.6, 0.9, 1.2)
	c.add_child(Build.mi(morro, Assets.plastic_mat, Vector3(0, 2.0, -2.5), Vector3(-PI * 0.5, 0, 0)))
	# Franja de luz naranja: la "cara" del autonomo.
	var franja := StandardMaterial3D.new()
	franja.albedo_color = Color(0.30, 0.80, 1.0) if xl else Color(1.0, 0.55, 0.15)
	franja.emission_enabled = true
	franja.emission = Color(0.12, 0.62, 1.0) if xl else Color(1.0, 0.45, 0.08)
	franja.emission_energy_multiplier = 2.2
	c.add_child(Build.mi(Build.caja(Vector3(2.0, 0.12, 0.04)), franja, Vector3(0, 1.8, -2.12)))
	_cabezal_ancho(c, -3.5, filas(), 1.15)
	if xl:
		# Tolva doble: una segunda caja sobre la primera, con su borde naranja.
		_tolva(c, Vector3(0, 3.05, 1.1), Vector3(2.5, 2.2, 3.4), 110)
		c.add_child(Build.mi(Build.caja_bisel(Vector3(2.7, 0.14, 3.6), 0.05), Assets.plastic_light_mat, Vector3(0, 4.2, 1.1)))
	else:
		_tolva(c, Vector3(0, 3.05, 1.1), Vector3(2.5, 1.3, 3.4), 90)
	# Elevador del cabezal a la tolva: cinta en su canal, por encima del morro.
	c.add_child(Build.mi(Build.caja(Vector3(0.7, 0.1, 3.4)), Assets.rubber_mat, Vector3(0, 2.55, -2.2), Vector3(0.62, 0, 0)))
	for sx in [-1.0, 1.0]:
		c.add_child(Build.mi(Build.caja(Vector3(0.06, 0.3, 3.4)), Assets.plastic_light_mat, Vector3(sx * 0.38, 2.62, -2.2), Vector3(0.62, 0, 0)))
	var mastil := 2.6 if xl else 1.4
	c.add_child(Build.mi(Build.tubo(0.05, mastil, 6), Assets.steel_dark_mat, Vector3(0.8, 2.4 + mastil * 0.5, -1.6)))
	c.add_child(Build.mi(Build.caja(Vector3(0.5, 0.16, 0.3)), Assets.steel_dark_mat, Vector3(0.8, 2.45 + mastil, -1.6)))
	_baliza_en(c, Vector3(0.8, 2.65 + mastil, -1.6))
