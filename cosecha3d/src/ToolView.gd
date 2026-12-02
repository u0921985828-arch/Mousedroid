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

const FLY_SLOTS := 48
const FLY_TIME := 0.42

var level := 0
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


## Piel y manga de la mano desnuda (nivel 0). Cacheados: se crean una vez.
var _piel: StandardMaterial3D
var _manga: StandardMaterial3D

func _piel_mat() -> StandardMaterial3D:
	if _piel == null:
		_piel = StandardMaterial3D.new()
		_piel.albedo_color = Color(0.92, 0.72, 0.56)
		_piel.roughness = 0.75
	return _piel


func _manga_mat() -> StandardMaterial3D:
	if _manga == null:
		_manga = StandardMaterial3D.new()
		_manga.albedo_color = Color(0.30, 0.40, 0.55)
		_manga.roughness = 0.95
	return _manga


func _build_model(lv: int) -> Node3D:
	var root := Node3D.new()
	var A := Assets
	var mk := Marker3D.new()
	mk.name = "Boquilla"
	match lv:
		0:  # Manos: antebrazo con manga, palma y dedos algo flexionados.
			var piel := _piel_mat()
			root.add_child(_mi(_cyl(0.034, 0.17, 10), _manga_mat(), Vector3(0, -0.006, 0.105), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.028, 0.05, 10), piel, Vector3(0, -0.004, 0.012), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.072, 0.024, 0.078)), piel, Vector3(0, 0, -0.045)))
			for f in 4:
				var fx := -0.027 + f * 0.018
				var largo := 0.060 if f == 1 or f == 2 else 0.050
				root.add_child(_mi(_cyl(0.0085, largo, 6), piel,
					Vector3(fx, -0.010, -0.084 - largo * 0.45), Vector3(PI / 2 + 0.38, 0, 0)))
			root.add_child(_mi(_cyl(0.010, 0.048, 6), piel,
				Vector3(-0.046, -0.006, -0.040), Vector3(PI / 2, 0.75, 0)))
			mk.position = Vector3(0, -0.018, -0.130)
		1:  # Desplantador
			root.add_child(_mi(_cyl(0.013, 0.17, 8), A.plastic_mat, Vector3(0, 0, 0.075), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.030, 0.016, 0.040)), A.metal_mat, Vector3(0, 0, -0.025)))
			root.add_child(_mi(_box(Vector3(0.072, 0.008, 0.135)), A.metal_mat, Vector3(0, -0.004, -0.110), Vector3(-0.22, 0, 0), Vector3(1, 1, 1)))
			mk.position = Vector3(0, -0.012, -0.172)
		2:  # Horca de mano
			root.add_child(_mi(_cyl(0.015, 0.16, 8), A.plastic_mat, Vector3(0, 0, 0.078), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.034, 0.018, 0.044)), A.metal_mat, Vector3(0, 0, -0.022)))
			for i in 3:
				var x := (i - 1) * 0.032
				root.add_child(_mi(_cyl(0.0055, 0.145, 6), A.metal_mat,
					Vector3(x, -0.010, -0.115), Vector3(PI / 2 - 0.20, 0, 0)))
			mk.position = Vector3(0, -0.020, -0.180)
		3:  # Azadilla: mango de madera, cuello curvo y hoja de cavar perpendicular.
			root.add_child(_mi(_cyl(0.015, 0.19, 8), A.plastic_mat, Vector3(0, 0, 0.080), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.007, 0.060, 6), A.metal_mat, Vector3(0, -0.012, -0.040), Vector3(PI / 2 - 0.55, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.080, 0.075, 0.008)), A.metal_mat, Vector3(0, -0.050, -0.070), Vector3(0.25, 0, 0)))
			mk.position = Vector3(0, -0.085, -0.075)
		4:  # Aspirador de huerta
			root.add_child(_mi(_cyl(0.046, 0.215, 14), A.plastic_mat, Vector3(0, 0.008, 0.055), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.050, 0.030, 14), A.metal_mat, Vector3(0, 0.008, -0.050), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cone(0.072, 0.145, 16), A.metal_mat, Vector3(0, 0.004, -0.140), Vector3(-PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.016, 0.085, 8), A.plastic_mat, Vector3(0, -0.050, 0.080), Vector3(0.30, 0, 0)))
			mk.position = Vector3(0, 0.004, -0.215)
		_:  # Recolector LSD-9
			root.add_child(_mi(_cyl(0.058, 0.250, 16), A.metal_mat, Vector3(0, 0.010, 0.070), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.066, 0.034, 16), A.plastic_mat, Vector3(0, 0.010, -0.058), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cone(0.096, 0.190, 20), A.metal_mat, Vector3(0, 0.006, -0.170), Vector3(-PI / 2, 0, 0)))
			var ring := TorusMesh.new(); ring.inner_radius = 0.090; ring.outer_radius = 0.102; ring.rings = 18; ring.ring_segments = 8
			root.add_child(_mi(ring, A.metal_mat, Vector3(0, 0.006, -0.258), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(_cyl(0.018, 0.100, 8), A.plastic_mat, Vector3(0, -0.058, 0.095), Vector3(0.30, 0, 0)))
			root.add_child(_mi(_box(Vector3(0.050, 0.026, 0.070)), A.plastic_mat, Vector3(0, 0.062, 0.030)))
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
	if _model:
		_apply_skin(_model)


func set_level(lv: int, animate := true) -> void:
	level = lv
	if _model:
		_model.queue_free()
	_model = _build_model(lv)
	add_child(_model)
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


func _tick_flight(dt: float) -> void:
	var target := global_position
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
