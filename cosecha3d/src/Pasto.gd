extends Node3D

const Terreno := preload("res://src/Terreno.gd")
const Build := preload("res://src/Build.gd")
## Vaca o caballo de pasto, fuera de la valla. Sin class_name (ver Build.gd).
##
## Tres estados: pastar (cabeza al suelo), pasear (anda despacio a un sitio
## de su prado) y descansar (quieto, cola al aire). Nunca se aleja de su
## casa mas que `radio`. Es decoracion viva: no colisiona ni se recoge.

var tipo := "vaca"                 ## "vaca" | "caballo"
var casa := Vector3.ZERO
var radio := 10.0
var estorbos: Array = []           ## huellas de edificios y vallas que no atraviesa
var color := Color(0.96, 0.95, 0.92)
var manchas := Color(0.10, 0.09, 0.09)
var crin := Color(0.10, 0.07, 0.05)

var _estado := "pastar"
var _t := 0.0
var _t_estado := 0.0
var _destino := Vector3.ZERO
var _cuello: Node3D
var _cola: Node3D
var _patas: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _alto := 1.0


func _ready() -> void:
	_rng.randomize()
	var caballo := tipo == "caballo"
	var pelo := Assets.tela(color)
	var oscuro := Assets.tela(manchas)
	var melena := Assets.tela(crin)
	var rosa := Assets.pintura(Color(0.85, 0.62, 0.58), 0.6)
	var s := 1.0 if not caballo else 1.12
	_alto = 0.98 if not caballo else 1.40
	var largo := 1.25 if not caballo else 1.05
	# Tronco
	_bola(self, Vector3(0, _alto, 0), 0.52 * s, pelo, Vector3(0.82 if not caballo else 0.62, 0.80 if not caballo else 0.80, largo))
	# Cuello y cabeza: cuelgan de un pivote en el pecho para poder bajar a pastar.
	_cuello = Node3D.new()
	_cuello.position = Vector3(0, _alto + 0.10, -largo * 0.40)
	add_child(_cuello)
	var lc := 0.55 if not caballo else 0.78
	_bola(_cuello, Vector3(0, 0.10, -lc * 0.35), 0.20 * s, pelo, Vector3(0.7, 0.8, 1.7 if caballo else 1.2))
	var cab := Node3D.new()
	cab.position = Vector3(0, 0.08, -lc * 0.85)
	_cuello.add_child(cab)
	_bola(cab, Vector3.ZERO, 0.19 * s, pelo, Vector3(0.78, 0.85, 1.45 if caballo else 1.15))
	_bola(cab, Vector3(0, -0.06, -0.20 * s), 0.12 * s, rosa if not caballo else oscuro, Vector3(0.9, 0.8, 1.0))
	for lado in [-1.0, 1.0]:
		_bola(cab, Vector3(lado * 0.10 * s, 0.13, 0.03), 0.06 * s, pelo, Vector3(1.6, 0.5, 0.8))
		_bola(cab, Vector3(lado * 0.085 * s, 0.04, -0.10 * s), 0.022, Assets.pintura(Color(0.02, 0.02, 0.02), 0.2))
	if caballo:
		# Crin a lo largo del cuello y flequillo.
		_bola(_cuello, Vector3(0, 0.22, -lc * 0.30), 0.07, melena, Vector3(0.4, 1.0, 3.2))
	else:
		# Cuernecitos.
		for lado in [-1.0, 1.0]:
			_bola(cab, Vector3(lado * 0.09 * s, 0.17, 0.0), 0.03, Assets.pintura(Color(0.92, 0.88, 0.76), 0.5), Vector3(0.7, 1.4, 0.7))
		# Manchas de vaca pintadas sobre el tronco.
		for k in 5:
			var a := _rng.randf() * TAU
			var p := Vector3(cos(a) * 0.30 * s, _alto + sin(a) * 0.26, _rng.randf_range(-0.40, 0.40))
			_bola(self, p, _rng.randf_range(0.10, 0.17), oscuro, Vector3(0.8, 0.8, 0.8))
		# Ubre.
		_bola(self, Vector3(0, _alto - 0.38, largo * 0.30), 0.11, rosa)
	# Patas en pivote de cadera.
	var alto_pata := _alto - (0.34 if not caballo else 0.22)
	for fz in [-1.0, 1.0]:
		for fx in [-1.0, 1.0]:
			var pv := Node3D.new()
			pv.position = Vector3(fx * 0.20 * s, alto_pata + 0.10, fz * largo * 0.42)
			add_child(pv)
			var cm := CylinderMesh.new()
			cm.top_radius = 0.065 * s; cm.bottom_radius = 0.045 * s; cm.height = alto_pata; cm.radial_segments = 7
			var leg := MeshInstance3D.new()
			leg.mesh = cm
			leg.material_override = pelo
			leg.position = Vector3(0, -alto_pata * 0.5, 0)
			pv.add_child(leg)
			_bola(pv, Vector3(0, -alto_pata, 0), 0.055 * s, oscuro, Vector3(1.0, 0.7, 1.2))
			_patas.append(pv)
	# Cola.
	_cola = Node3D.new()
	_cola.position = Vector3(0, _alto + 0.12, largo * 0.48)
	add_child(_cola)
	var cl := CylinderMesh.new()
	cl.top_radius = 0.02; cl.bottom_radius = 0.03 if caballo else 0.012; cl.height = 0.5 if caballo else 0.6; cl.radial_segments = 6
	var colita := MeshInstance3D.new()
	colita.mesh = cl
	colita.material_override = melena if caballo else pelo
	colita.position = Vector3(0, -0.28, 0)
	_cola.add_child(colita)
	position = casa + Vector3(_rng.randf_range(-radio, radio) * 0.7, 0, _rng.randf_range(-radio, radio) * 0.7)
	position.y = Terreno.altura(position.x, position.z)
	rotation.y = _rng.randf() * TAU


func _bola(padre: Node3D, p: Vector3, r: float, mat: Material, scl := Vector3.ONE) -> void:
	var sp := SphereMesh.new()
	sp.radius = r; sp.height = r * 2.0; sp.radial_segments = 12; sp.rings = 6
	var m := MeshInstance3D.new()
	m.mesh = sp; m.material_override = mat; m.position = p; m.scale = scl
	padre.add_child(m)


func _process(dt: float) -> void:
	_t += dt
	_t_estado += dt
	_cola.rotation.z = sin(_t * 1.6 + float(get_instance_id() % 5)) * 0.25
	if _t_estado > _rng.randf_range(5.0, 11.0) or (_estado == "pasear" and _llego()):
		_t_estado = 0.0
		var r := _rng.randf()
		_estado = "pastar" if r < 0.5 else ("pasear" if r < 0.85 else "descansar")
		if _estado == "pasear":
			_destino = casa + Vector3(_rng.randf_range(-radio, radio), 0, _rng.randf_range(-radio, radio))
	match _estado:
		"pastar":
			_cuello.rotation.x = lerpf(_cuello.rotation.x, 0.95 + sin(_t * 2.1) * 0.05, minf(dt * 2.0, 1.0))
			_quietas(dt)
		"pasear":
			_cuello.rotation.x = lerpf(_cuello.rotation.x, -0.08, minf(dt * 2.0, 1.0))
			_andar(dt)
		_:
			_cuello.rotation.x = lerpf(_cuello.rotation.x, -0.05, minf(dt * 2.0, 1.0))
			_quietas(dt)


func _llego() -> bool:
	var v := _destino - global_position
	v.y = 0.0
	return v.length() < 0.5


func _quietas(dt: float) -> void:
	for pv in _patas:
		pv.rotation.x = lerpf(pv.rotation.x, 0.0, minf(dt * 6.0, 1.0))


func _andar(dt: float) -> void:
	var v := _destino - global_position
	v.y = 0.0
	if v.length() < 0.05:
		return
	var dir := v.normalized()
	var vel := 0.9 if tipo == "vaca" else 1.2
	var antes := global_position
	var sitio := Build.paso_libre(antes, antes + dir * vel * dt, estorbos, 0.55)
	if sitio.is_equal_approx(antes):
		# Valla o pared de frente: a otro sitio de su prado.
		_destino = casa + Vector3(_rng.randf_range(-radio, radio), 0, _rng.randf_range(-radio, radio))
		return
	global_position = sitio
	global_position.y = Terreno.altura(global_position.x, global_position.z)
	dir = (sitio - antes).normalized()
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(dt * 2.5, 1.0))
	var ph := _t * vel * 3.2
	_patas[0].rotation.x = sin(ph) * 0.5
	_patas[3].rotation.x = sin(ph) * 0.5
	_patas[1].rotation.x = -sin(ph) * 0.5
	_patas[2].rotation.x = -sin(ph) * 0.5
