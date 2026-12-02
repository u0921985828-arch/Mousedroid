extends CharacterBody3D
class_name Player
## Jugador en primera persona. Movimiento, camara con bob, y el motor de la
## herramienta: cono mantenido con cadencia y tope de carga.
##
## La entrada no se lee aqui del tactil: la capa de HUD rellena input_move,
## input_look y holding. Asi el mismo jugador vale para raton, teclado y dedo
## sin ramas por plataforma repartidas por el codigo.

const PersonajeScript := preload("res://src/Personaje.gd")

signal picked(n: int, world_pos: Vector3)
signal load_changed(now: int, cap: int)

var input_move := Vector2.ZERO           ## x derecha, y adelante; -1..1
var input_look := Vector2.ZERO           ## se consume cada fotograma
var _zancada := 0.0                      ## metros andados desde el ultimo paso
var conduce: Node3D = null              ## maquina que lleva, si va al volante
var jump_request := false                ## salto pedido desde el tactil
var menu_open := false                   ## con un menu abierto no se mueve ni se recoge
var holding := false
var running := false

var field: Field
var tool_level := 0
var load_now := 0

var cam: Camera3D
var tool_view: ToolView
var personaje: Node3D                    ## el conejo: entero en tercera, sombra en primera
var tercera := false                     ## vista en tercera persona
var _tp := 0.0                           ## 0 primera .. 1 tercera (transicion suave)
var _ray: PhysicsRayQueryParameters3D

## Camara de tercera: por encima del hombro derecho, detras y algo alta.
const TERCERA_OFF := Vector3(0.62, 0.42, 3.1)
var _off3 := TERCERA_OFF                 ## la de la maquina al volante, si la hay

var _yaw := 0.0
var _pitch := -0.12
var _acc := 0.0                          ## resto de cadencia entre fotogramas
var _bob := 0.0
var _cam_base := Vector3(0, Cfg.EYE_HEIGHT, 0)
var _landed_kick := 0.0


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.70
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.85, 0)
	add_child(col)

	cam = Camera3D.new()
	cam.position = _cam_base
	cam.fov = 74.0
	cam.near = 0.05
	cam.far = 900.0
	add_child(cam)

	tool_view = ToolView.new()
	tool_view.name = "Herramienta"
	cam.add_child(tool_view)

	personaje = PersonajeScript.new()
	personaje.name = "Conejo"
	add_child(personaje)
	tool_view.personaje = personaje
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.exclude = [get_rid()]
	Progreso.changed.connect(_herr_personaje)
	set_tercera(Settings.tercera)


## Cambia de vista. La sombra del conejo se ve siempre.
func set_tercera(on: bool) -> void:
	tercera = on
	tool_view.set_tercera(on)
	personaje.call("solo_sombra", not on)


func _herr_personaje() -> void:
	personaje.call("poner_herramienta", tool_view.modelo_suelto(tool_level))


func tool_data() -> Dictionary:
	return Cfg.TOOLS[tool_level]


func capacity() -> int:
	return int(Progreso.stat(tool_level, "load"))


func set_tool(lv: int, animate := true) -> void:
	tool_level = clampi(lv, 0, Cfg.TOOLS.size() - 1)
	tool_view.set_level(tool_level, animate)
	_herr_personaje()
	load_changed.emit(load_now, capacity())


## De donde sale la carga: la boquilla, o la boca del conejo en tercera.
func punto_carga() -> Vector3:
	if tercera and personaje:
		return personaje.call("boca")
	return tool_view.boquilla()


func dump() -> int:
	var n := load_now
	load_now = 0
	load_changed.emit(0, capacity())
	return n


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		input_look += ev.relative * Cfg.LOOK_SENS_MOUSE * Settings.sens


## Una sola respuesta a "esta recogiendo?" para dedo, teclado, raton y mando.
## El clic izquierdo solo cuenta con el raton capturado: si no, un clic en un
## boton de la interfaz arrancaria zanahorias por debajo.
func harvesting() -> bool:
	if holding:
		return true
	if menu_open:
		return false
	if Input.is_action_pressed("recolectar"):
		return true
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func _physics_process(dt: float) -> void:
	_look(dt)
	_move(dt)


var _prev_vel := Vector3.ZERO


func _process(dt: float) -> void:
	_harvest(dt)
	# Inercia: la herramienta se queda atras con la aceleracion del cuerpo.
	var acc := (velocity - _prev_vel) / maxf(dt, 0.001)
	_prev_vel = velocity
	tool_view.drag(acc)
	var sp := Vector2(velocity.x, velocity.z).length() / Cfg.RUN_SPEED
	var usando := harvesting() and load_now < capacity()
	tool_view.tick(dt, clampf(sp, 0, 1), usando, is_on_floor())
	personaje.call("animar", dt, clampf(sp, 0, 1), usando, is_on_floor(), _pitch)
	_camera_bob(dt, sp)


# ------------------------------------------------------------------- mirada ---

func _look(dt: float) -> void:
	# Teclado sumado a lo que haya puesto la capa tactil.
	var look := input_look
	input_look = Vector2.ZERO
	var inv := -1.0 if Settings.invert_y else 1.0
	look.y *= inv
	# Stick derecho: velocidad constante, en radianes por segundo.
	if not menu_open:
		var rs := stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		if rs.length_squared() > 0.0:
			_yaw -= rs.x * 2.6 * Settings.sens * dt
			_pitch -= rs.y * inv * 1.8 * Settings.sens * dt
			_pitch = clampf(_pitch, -Cfg.PITCH_LIMIT, Cfg.PITCH_LIMIT)
	if look.length_squared() > 0.0:
		_yaw -= look.x * 0.0105
		_pitch -= look.y * 0.0105
		_pitch = clampf(_pitch, -Cfg.PITCH_LIMIT, Cfg.PITCH_LIMIT)
		tool_view.on_look(look * 0.012)
	# Al volante la mirada no da la vuelta entera: como mucho de lado y un poco atras.
	if conduce != null and is_instance_valid(conduce):
		var base: float = conduce.get("_yaw")
		_yaw = base + clampf(wrapf(_yaw - base, -PI, PI), -2.0, 2.0)
	rotation.y = _yaw
	cam.rotation.x = _pitch


# ---------------------------------------------------------------- movimiento ---

## Stick de mando con zona muerta y reescalado, para que el borde llegue a 1.
static func stick(ax: JoyAxis, ay: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(0, ax), Input.get_joy_axis(0, ay))
	var l := v.length()
	if l < PAD_DEAD:
		return Vector2.ZERO
	return v * ((minf(l, 1.0) - PAD_DEAD) / (1.0 - PAD_DEAD) / l)


const PAD_DEAD := 0.18


func _move(dt: float) -> void:
	var wish := input_move
	# Teclado encima del joystick.
	var kb := Vector2(
		Input.get_action_strength("derecha") - Input.get_action_strength("izquierda"),
		Input.get_action_strength("adelante") - Input.get_action_strength("atras"))
	if kb.length_squared() > 0.0:
		wish = kb
	else:
		var s := stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		if s.length_squared() > 0.0:
			wish = Vector2(s.x, -s.y)
	# Con un menu abierto el stick navega y no mueve al jugador.
	if menu_open:
		wish = Vector2.ZERO
	if wish.length() > 1.0:
		wish = wish.normalized()

	if conduce != null:
		if is_instance_valid(conduce):
			_cam_base.y = conduce.ojo()
			_off3 = conduce.camara_exterior()
			tool_view.visible = false
			conduce.conducir(wish)
			velocity = Vector3.ZERO
			position = conduce.asiento()
			position.y = maxf(position.y, 0.0)
			return
		conduce = null
	_cam_base.y = Cfg.EYE_HEIGHT
	_off3 = TERCERA_OFF
	tool_view.visible = true
	var speed: float = Cfg.RUN_SPEED if (running or Input.is_action_pressed("correr")) else Cfg.WALK_SPEED
	# Aspirando se anda mas despacio: si no, el jugador corre por encima del
	# cultivo sin que la herramienta llegue a cogerlo y parece que falla.
	if harvesting():
		speed *= 0.72
	var basis_f := -transform.basis.z
	var basis_r := transform.basis.x
	var target := (basis_r * wish.x + basis_f * wish.y) * speed
	target.y = 0.0

	# Cuestas: subir cansa y bajar empuja. La normal del suelo apunta cuesta
	# abajo en horizontal; lo que se avanza contra ella es subida.
	var cuesta := 1.0
	if is_on_floor() and target.length_squared() > 0.01:
		var n := get_floor_normal()
		var nh := Vector3(n.x, 0.0, n.z)
		if nh.length_squared() > 0.0001:
			var pend := nh.length() / maxf(n.y, 0.01)          # tan de la pendiente
			var contra := -target.normalized().dot(nh.normalized())
			cuesta = clampf(1.0 - 0.85 * pend * contra, 0.35, 1.18)
	target *= cuesta

	var horiz := Vector3(velocity.x, 0, velocity.z)
	var rate: float = Cfg.ACCEL if wish.length_squared() > 0.001 else Cfg.FRICTION
	if not is_on_floor():
		rate *= Cfg.CONTROL_AIRE
		if wish.length_squared() < 0.001:
			rate = 0.0                       # sin empuje, en el aire se conserva la velocidad
	horiz = horiz.move_toward(target, rate * dt * speed)
	velocity.x = horiz.x
	velocity.z = horiz.z

	if not is_on_floor():
		velocity.y = maxf(velocity.y - Cfg.GRAVEDAD * dt, -Cfg.V_TERMINAL)
	else:
		if velocity.y < -2.0:
			_landed_kick = minf(-velocity.y * 0.012, 0.09)
			Sfx.aterriza(-velocity.y / 8.0)
		velocity.y = 0.0

	# Despues de la gravedad: en el suelo, el salto no se borra con el apoyo.
	if (jump_request or Input.is_action_just_pressed("saltar")) and is_on_floor() and not menu_open:
		velocity.y = Cfg.JUMP_SPEED
		Sfx.salto()
	jump_request = false

	floor_snap_length = 0.45 if velocity.y <= 0.0 else 0.0     # pegado al suelo bajando cuestas
	move_and_slide()

	# Pasos: uno por zancada recorrida en el suelo.
	if is_on_floor():
		_zancada += Vector2(velocity.x, velocity.z).length() * dt
		var largo := 2.3 if (running or Input.is_action_pressed("correr")) else 1.8
		if _zancada >= largo:
			_zancada = 0.0
			Sfx.paso(Cfg.suelo_en(position), largo > 2.0)
	else:
		_zancada = 0.0

	position = confine(position)


## La valla no tiene cuerpo fisico: se respeta aqui. Dentro del campo, medio
## metro antes de la valla; por la portera se pasa al patio del sur, y en el
## patio la valla vuelve a cerrar por su lado. Estatico para que la sonda y
## las maquinas usen la misma regla.
static func confine(p: Vector3) -> Vector3:
	var lim := Cfg.FIELD_SIZE * 0.5 + 2.5
	var valla := -(Cfg.FIELD_SIZE * 0.5 + 3.0)
	# Portillo del oeste: un cuello de unos 8 m y despues, el monte entero.
	# Fuera de la franja del portillo la valla cierra por los dos lados: quien
	# se pega a ella desde dentro vuelve dentro, y desde fuera se queda fuera.
	if p.x < -lim and p.z > valla:
		if p.x < -(lim + 8.0):
			p.x = maxf(p.x, -400.0)
			p.z = clampf(p.z, -400.0, 400.0)
		elif absf(p.z - Cfg.PORT_Z) > Cfg.PORT_HALF:
			p.x = -lim if p.x > -(lim + 4.0) else -(lim + 8.0)
			if p.x < -(lim + 7.9):
				p.z = clampf(p.z, -400.0, 400.0)
			else:
				p.z = clampf(p.z, -lim, lim)
		return p
	if p.x < -lim + 1.5 and p.z > valla and absf(p.z - Cfg.PORT_Z) <= Cfg.PORT_HALF:
		p.z = clampf(p.z, -lim, lim)
		p.x = maxf(p.x, -400.0)
		return p
	if absf(p.x - Cfg.GATE_X) <= Cfg.GATE_HALF - 0.45:
		# En la portera: solo hacia delante y hacia atras.
		p.z = clampf(p.z, Cfg.YARD_Z1 + 0.5, lim)
	elif p.z < valla:
		p.x = clampf(p.x, Cfg.YARD_X0 + 0.5, Cfg.YARD_X1 - 0.5)
		p.z = clampf(p.z, Cfg.YARD_Z1 + 0.5, valla - 0.5)
	else:
		p.x = clampf(p.x, -lim, lim)
		p.z = clampf(p.z, -lim, lim)
	return p


## Desplazamiento de la camara de tercera, en el marco del jugador: orbita
## con la mirada vertical y se acerca si una pared se mete por medio.
func _tercera_off() -> Vector3:
	var off := Basis(Vector3.RIGHT, _pitch) * _off3
	var cabeza := global_transform * _cam_base
	var quiere := global_transform * (_cam_base + off)
	quiere.y = maxf(quiere.y, 0.35)
	_ray.from = cabeza
	_ray.to = quiere
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty():
		quiere = cabeza + ((hit["position"] as Vector3) - cabeza) * 0.85
	return global_transform.basis.inverse() * (quiere - cabeza)


func _camera_bob(dt: float, speed01: float) -> void:
	_tp = move_toward(_tp, 1.0 if tercera else 0.0, dt * 3.5)
	var tp := _tp * _tp * (3.0 - 2.0 * _tp)
	var off := _tercera_off() * tp if tp > 0.0 else Vector3.ZERO
	if Settings.reduce_motion or tp > 0.5:
		# En tercera el bob lo pone el conejo, no la camara.
		cam.position = _cam_base + off
		cam.rotation.z = 0.0
		_landed_kick = 0.0
		return
	if is_on_floor():
		_bob += dt * speed01 * 9.4
	_landed_kick = move_toward(_landed_kick, 0.0, dt * 0.35)
	# Vertical al doble de frecuencia que el lateral: es como anda la gente.
	var y := absf(sin(_bob)) * 0.028 * speed01 - _landed_kick
	var x := cos(_bob) * 0.022 * speed01
	cam.position = _cam_base + off + Vector3(x, y, 0) * (1.0 - tp)
	cam.rotation.z = -cos(_bob) * 0.011 * speed01


# -------------------------------------------------------------- recoleccion ---

## Cadencia acumulada: el resto fraccionario se guarda entre fotogramas, asi
## que 3,5 zanahorias por segundo son 3,5 de verdad y no 3 ni 4.
func _harvest(dt: float) -> void:
	if conduce != null:
		_acc = 0.0
		return
	var pressed := harvesting()
	if not pressed or field == null:
		_acc = 0.0
		return
	var cap := capacity()
	if load_now >= cap:
		_acc = 0.0
		return

	_acc += dt * Progreso.stat(tool_level, "rate")
	var want := int(_acc)
	if want <= 0:
		return
	_acc -= want
	want = mini(want, cap - load_now)
	if want <= 0:
		return

	# Desde la cabeza, no desde la camara: en tercera la camara va detras.
	var origin := global_transform * _cam_base
	var fwd := -cam.global_transform.basis.z
	var ids := field.query_cone(origin, fwd, Progreso.stat(tool_level, "range"), Progreso.stat(tool_level, "cone"), want)
	var n := 0
	for id in ids:
		var p: Vector3 = field.crop_pos[id]
		if field.reap(id):
			tool_view.fling(p + Vector3(0, 0.12, 0))
			n += 1
	if n > 0:
		load_now += n
		load_changed.emit(load_now, cap)
		Sfx.pop()
		picked.emit(n, origin)
