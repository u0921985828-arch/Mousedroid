extends Node3D
## Mosca con cerebro de mosca. Sin class_name (ver Build.gd).
##
## No corre el conectoma de Drosophila (FlyWire, 2024: ~140 000 neuronas), que
## no cabe en un movil a 60 fps. Copia los circuitos que ese mapa y la
## etologia de la mosca dejan claros, cada uno como un modulo pequeño:
##
## - Vuelo en sacadas: tramos rectos y giros bruscos de 30-90 grados en
##   decimas de segundo. Asi vuela una mosca de verdad, no en curvas suaves.
## - Fibra gigante (escape): mide el "looming", lo rapido que crece el angulo
##   que ocupa el jugador en su ojo. Si pasa del umbral despega en sentido
##   contrario en el acto, sin pensar. Por eso es tan dificil cazarlas.
## - Olfato (cast & surge): con olor a cosecha avanza contra el gradiente y,
##   si lo pierde, zigzaguea de lado a lado hasta volver a encontrarlo.
## - Posarse y acicalarse: se para unos segundos en el suelo o en la pila.
##
## El zumbido es un AudioStreamPlayer3D propio: suena solo cuando vuela y
## sube de tono con la velocidad.

enum { POSADA, VUELO, HUIDA }

const Build := preload("res://src/Build.gd")

var casa := Vector3.ZERO               ## fuente de olor principal (la pila del granero)
var jugador: Node3D                    ## el que la espanta y, si lleva carga, la atrae
var estorbos: Array = []               ## huellas de edificios que no atraviesa
var zumbido: AudioStream

var _estado := VUELO
var _vel := Vector3.ZERO
var _rumbo := Vector3.FORWARD
var _t_estado := 0.0
var _t_sacada := 0.0
var _theta_prev := 0.0
var _lado := 1.0                       ## zigzag de busqueda
var _alas: Array[Node3D] = []
var _audio: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var negro := StandardMaterial3D.new()
	negro.albedo_color = Color(0.08, 0.08, 0.09)
	negro.roughness = 0.35
	var ojo := StandardMaterial3D.new()
	ojo.albedo_color = Color(0.70, 0.10, 0.08)
	ojo.roughness = 0.3
	var ala := StandardMaterial3D.new()
	ala.albedo_color = Color(0.85, 0.90, 1.0, 0.45)
	ala.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ala.cull_mode = BaseMaterial3D.CULL_DISABLED
	ala.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cuerpo := CapsuleMesh.new()
	cuerpo.radius = 0.012; cuerpo.height = 0.05; cuerpo.radial_segments = 8; cuerpo.rings = 2
	var c := MeshInstance3D.new(); c.mesh = cuerpo; c.material_override = negro
	c.rotation.x = PI * 0.5
	add_child(c)
	for lado in [-1.0, 1.0]:
		var e := SphereMesh.new(); e.radius = 0.008; e.height = 0.016; e.radial_segments = 6; e.rings = 3
		var o := MeshInstance3D.new(); o.mesh = e; o.material_override = ojo
		o.position = Vector3(lado * 0.007, 0.004, -0.022)
		add_child(o)
		var pv := Node3D.new()
		pv.position = Vector3(lado * 0.008, 0.008, 0.0)
		add_child(pv)
		var q := QuadMesh.new(); q.size = Vector2(0.04, 0.018)
		var w := MeshInstance3D.new(); w.mesh = q; w.material_override = ala
		w.position = Vector3(lado * 0.02, 0, 0.006)
		w.rotation.x = -PI * 0.5
		pv.add_child(w)
		_alas.append(pv)
	scale = Vector3.ONE * 1.6                # algo mayor que una real: si no, no se ve
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = zumbido
	_audio.unit_size = 0.6
	_audio.max_distance = 9.0
	_audio.volume_db = -14.0
	add_child(_audio)
	if zumbido:
		_audio.play()
	position = casa + Vector3(_rng.randf_range(-2, 2), _rng.randf_range(0.4, 1.4), _rng.randf_range(-2, 2))
	_rumbo = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()


## Angulo que ocupa el jugador en el ojo de la mosca (cabeza de ~0.4 m).
func _theta(d: float) -> float:
	return 2.0 * atan(0.4 / maxf(d, 0.05))


func _process(dt: float) -> void:
	if dt <= 0.0:
		return
	_t_estado += dt
	# --- fibra gigante: si el jugador se le echa encima, despega ya.
	if jugador:
		var d := position.distance_to(jugador.global_position + Vector3(0, 1.0, 0))
		var th := _theta(d)
		var looming := (th - _theta_prev) / dt
		_theta_prev = th
		if _estado != HUIDA and d < 4.0 and (looming > 1.2 or d < 0.7):
			_estado = HUIDA
			_t_estado = 0.0
			var lejos := position - jugador.global_position
			lejos.y = 0.0
			_rumbo = (lejos.normalized() + Vector3(0, 0.8, 0)).normalized()
			_vel = _rumbo * 5.5

	match _estado:
		POSADA: _posada(dt)
		VUELO: _vuelo(dt)
		HUIDA: _huida(dt)

	# Alas: aleteo visible a ~25 Hz de muestreo (la real va a 200 Hz).
	var volando := _estado != POSADA
	for k in _alas.size():
		var s := 1.0 if k == 0 else -1.0
		_alas[k].rotation.z = s * (sin(_t_estado * 160.0) * 0.9 if volando else -0.15)
	if _audio:
		_audio.volume_db = lerpf(_audio.volume_db, -12.0 if volando else -60.0, minf(dt * 8.0, 1.0))
		_audio.pitch_scale = 0.9 + minf(_vel.length() / 6.0, 0.5)


func _fuente() -> Vector3:
	# Con zanahorias encima, el jugador huele mas que la pila.
	if jugador and int(jugador.get("load_now")) > 0 and position.distance_to(jugador.global_position) < 14.0:
		return jugador.global_position + Vector3(0, 1.1, 0)
	return casa + Vector3(0, 0.6, 0)


func _vuelo(dt: float) -> void:
	_t_sacada -= dt
	var fuente := _fuente()
	var hacia := fuente - position
	var dist := hacia.length()
	if _t_sacada <= 0.0:
		_t_sacada = _rng.randf_range(0.18, 0.75)
		# Sacada: giro brusco. Con olor fuerte (cerca) la sacada sesga hacia
		# la fuente (surge); lejos, barrido lateral alterno (cast).
		var giro := deg_to_rad(_rng.randf_range(30.0, 90.0)) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var nuevo := _rumbo.rotated(Vector3.UP, giro)
		if dist > 0.5:
			var sesgo := clampf(1.6 / maxf(dist, 0.5), 0.15, 0.85)
			if dist > 6.0:
				_lado = -_lado
				nuevo = hacia.normalized().rotated(Vector3.UP, _lado * 0.9)
			nuevo = nuevo.lerp(hacia.normalized(), sesgo)
		nuevo.y = clampf(nuevo.y + _rng.randf_range(-0.4, 0.4), -0.5, 0.5)
		_rumbo = nuevo.normalized()
	_vel = _vel.lerp(_rumbo * 2.4, minf(dt * 12.0, 1.0))
	position = _libre(position + _vel * dt)
	position.y = clampf(position.y, 0.08, 2.6)
	if _vel.length() > 0.01:
		look_at(position + _vel, Vector3.UP)
	# Se posa de vez en cuando cerca del olor.
	if dist < 1.4 and _t_estado > 3.0 and _rng.randf() < dt * 0.6:
		_estado = POSADA
		_t_estado = 0.0
		_vel = Vector3.ZERO


## Una mosca no atraviesa una pared: si el paso da contra un muro mas alto que
## ella, desliza y cambia de rumbo. `position.y` deja que vuele por encima de
## lo bajo (un pretil, un palot) sin rodearlo.
func _libre(hacia: Vector3) -> Vector3:
	var p := Build.paso_libre(position, hacia, estorbos, 0.10, position.y)
	if not p.is_equal_approx(hacia):
		_rumbo = Vector3(-_rumbo.x, _rumbo.y, -_rumbo.z)
		_t_sacada = 0.0
	return p


func _posada(dt: float) -> void:
	position.y = move_toward(position.y, 0.03, dt * 1.5)
	# Acicalarse: frota las patas, un temblor minimo.
	rotation.z = sin(_t_estado * 30.0) * 0.05
	if _t_estado > _rng.randf_range(1.5, 5.0):
		_estado = VUELO
		_t_estado = 0.0
		_rumbo = Vector3(_rng.randf_range(-1, 1), 0.6, _rng.randf_range(-1, 1)).normalized()


func _huida(dt: float) -> void:
	position = _libre(position + _vel * dt)
	_vel = _vel.lerp(_rumbo * 3.5, minf(dt * 3.0, 1.0))
	position.y = clampf(position.y, 0.08, 3.5)
	if _vel.length() > 0.01:
		look_at(position + _vel, Vector3.UP)
	if _t_estado > 0.9:
		_estado = VUELO
		_t_estado = 0.0
