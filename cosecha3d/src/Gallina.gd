extends Node3D
## Gallina del patio con su cerebro de gallina. Sin class_name (ver Build.gd).
##
## Cuatro impulsos que compiten, el mas fuerte manda (como en la etologia
## clasica de Tinbergen): miedo, hambre, curiosidad y descanso.
## - Miedo: crece con lo cerca que esta el jugador y con lo rapido que llega.
##   Si gana, sale corriendo con las alas abiertas hasta sentirse a salvo.
## - Hambre: sube con el tiempo y baja picoteando el suelo.
## - Curiosidad: escoge un sitio cercano y va andando, a tirones de cabeza.
## - Descanso: se queda quieta, alerta, girando la cabeza.
## Nunca se aleja de su casa mas que `radio`.

const Build := preload("res://src/Build.gd")

var casa := Vector3.ZERO
var radio := 5.0
var jugador: Node3D
var estorbos: Array = []                ## huellas de edificios que no atraviesa
var color := Color(0.96, 0.95, 0.92)

var _hambre := 0.4
var _miedo := 0.0
var _estado := "descanso"
var _t := 0.0
var _t_estado := 0.0
var _destino := Vector3.ZERO
var _cabeza: Node3D
var _alas: Array[Node3D] = []
var _patas: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _prev_dist := 99.0


func _ready() -> void:
	_rng.randomize()
	var pluma := Assets.tela(color)
	var rojo := Assets.pintura(Color(0.88, 0.16, 0.14), 0.4)
	var pico := Assets.pintura(Color(0.98, 0.72, 0.18), 0.4)
	var negro := Assets.pintura(Color(0.05, 0.05, 0.05), 0.2)
	_bola(self, Vector3(0, 0.30, 0.02), 0.20, pluma, Vector3(0.85, 0.85, 1.1))
	_bola(self, Vector3(0, 0.40, 0.20), 0.10, pluma, Vector3(0.6, 1.3, 0.9))     # cola
	for lado in [-1.0, 1.0]:
		var pv := Node3D.new(); pv.position = Vector3(lado * 0.15, 0.34, 0.02); add_child(pv)
		_bola(pv, Vector3(0, -0.02, 0.02), 0.10, pluma, Vector3(0.35, 0.8, 1.2))
		_alas.append(pv)
		var pt := Node3D.new(); pt.position = Vector3(lado * 0.06, 0.16, 0.02); add_child(pt)
		var cm := CylinderMesh.new(); cm.top_radius = 0.012; cm.bottom_radius = 0.012; cm.height = 0.16; cm.radial_segments = 6
		var leg := MeshInstance3D.new(); leg.mesh = cm; leg.material_override = pico; leg.position = Vector3(0, -0.08, 0)
		pt.add_child(leg)
		_patas.append(pt)
	_cabeza = Node3D.new(); _cabeza.position = Vector3(0, 0.46, -0.14); add_child(_cabeza)
	_bola(_cabeza, Vector3.ZERO, 0.085, pluma)
	for k in 3:
		_bola(_cabeza, Vector3(0, 0.08 - absf(k - 1) * 0.015, -0.03 + k * 0.03), 0.028, rojo)
	_bola(_cabeza, Vector3(0, -0.06, -0.06), 0.025, rojo, Vector3(0.7, 1.3, 0.7))
	var co := CylinderMesh.new(); co.top_radius = 0.0; co.bottom_radius = 0.022; co.height = 0.06; co.radial_segments = 8
	var p := MeshInstance3D.new(); p.mesh = co; p.material_override = pico
	p.position = Vector3(0, -0.01, -0.10); p.rotation.x = -PI * 0.5
	_cabeza.add_child(p)
	for lado in [-1.0, 1.0]:
		_bola(_cabeza, Vector3(lado * 0.055, 0.02, -0.04), 0.014, negro)
	position = casa + Vector3(_rng.randf_range(-radio, radio) * 0.6, 0, _rng.randf_range(-radio, radio) * 0.6)


func _bola(padre: Node3D, p: Vector3, r: float, mat: Material, scl := Vector3.ONE) -> void:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 12; s.rings = 6
	var m := MeshInstance3D.new(); m.mesh = s; m.material_override = mat; m.position = p; m.scale = scl
	padre.add_child(m)


func _process(dt: float) -> void:
	_t += dt
	_t_estado += dt
	# --- impulsos
	_hambre = minf(_hambre + dt * 0.04, 1.0)
	var d := 99.0
	if jugador:
		var v := jugador.global_position - global_position
		v.y = 0.0
		d = v.length()
		var acercamiento := maxf(0.0, (_prev_dist - d) / maxf(dt, 0.001))
		_prev_dist = d
		var amenaza := clampf((3.2 - d) / 3.2, 0.0, 1.0) + clampf(acercamiento * 0.15, 0.0, 0.6) * float(d < 6.0)
		_miedo = maxf(_miedo - dt * 0.35, amenaza)
	var curiosidad := 0.35 + 0.25 * sin(_t * 0.31 + float(get_instance_id() % 7))
	var descanso := 0.3
	# --- el mas fuerte manda (con histeresis para no saltar cada fotograma)
	var nuevo := _estado
	if _miedo > 0.45:
		nuevo = "huida"
	elif _t_estado > 1.2:
		var mejor := maxf(_hambre, maxf(curiosidad, descanso))
		if mejor == _hambre: nuevo = "picotear"
		elif mejor == curiosidad: nuevo = "pasear"
		else: nuevo = "descanso"
	if nuevo != _estado:
		_estado = nuevo
		_t_estado = 0.0
		if _estado == "pasear":
			_destino = casa + Vector3(_rng.randf_range(-radio, radio), 0, _rng.randf_range(-radio, radio))
	match _estado:
		"huida": _huir(dt)
		"picotear": _picotear(dt)
		"pasear": _pasear(dt, 0.7)
		_: _descansar(dt)


func _andar_hacia(p: Vector3, vel: float, dt: float) -> bool:
	var v := p - global_position
	v.y = 0.0
	if v.length() < 0.15:
		return true
	var dir := v.normalized()
	# Sin navegacion: se prueba el paso y, si da contra un edificio, desliza.
	var antes := global_position
	var sitio := Build.paso_libre(antes, antes + dir * vel * dt, estorbos, 0.22)
	global_position = sitio
	if sitio.is_equal_approx(antes):
		# Pared de frente: a otro sitio, que si no se queda pegada empujando.
		_destino = casa + Vector3(_rng.randf_range(-radio, radio), 0, _rng.randf_range(-radio, radio))
		return true
	dir = (sitio - antes).normalized()
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(dt * 8.0, 1.0))
	var paso := sin(_t * vel * 14.0)
	_patas[0].rotation.x = paso * 0.6
	_patas[1].rotation.x = -paso * 0.6
	# Cabeceo de gallina: la cabeza se queda fija y luego da el tiron.
	_cabeza.position.z = -0.14 - fposmod(_t * vel * 2.0, 1.0) * 0.05
	return false


func _huir(dt: float) -> void:
	if jugador:
		var lejos := global_position - jugador.global_position
		lejos.y = 0.0
		var objetivo := global_position + lejos.normalized() * 2.0
		# Sin salirse de su patio.
		var off := objetivo - casa
		if off.length() > radio * 1.4:
			objetivo = casa + off.limit_length(radio * 1.4)
		_andar_hacia(objetivo, 3.2, dt)
	for k in _alas.size():
		_alas[k].rotation.z = (1.0 if k == 0 else -1.0) * (0.6 + sin(_t * 30.0) * 0.4)
	_cabeza.rotation.x = 0.2
	if _miedo < 0.2:
		_t_estado = 99.0


func _picotear(dt: float) -> void:
	for a in _alas:
		a.rotation.z = 0.0
	var golpe := maxf(0.0, sin(_t * 9.0))
	_cabeza.rotation.x = -0.9 * golpe
	_cabeza.position.y = 0.46 - 0.18 * golpe
	_hambre = maxf(_hambre - dt * 0.18, 0.0)
	if _hambre < 0.05:
		_t_estado = 99.0


func _pasear(dt: float, vel: float) -> void:
	_cabeza.rotation.x = 0.0
	_cabeza.position.y = 0.46
	for a in _alas:
		a.rotation.z = 0.0
	if _andar_hacia(_destino, vel, dt):
		_t_estado = 99.0


func _descansar(_dt: float) -> void:
	_cabeza.position.y = 0.46
	_cabeza.rotation.x = 0.0
	_cabeza.rotation.y = sin(_t * 1.7) * 0.6 * float(fposmod(_t, 3.0) < 1.5)
	for a in _alas:
		a.rotation.z = 0.0
