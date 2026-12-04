extends Node3D
## Controlador de la partida: mundo, sectores, economia, guardado.
##
## El bucle es el de la version HTML v29: recorres el sector asignado con la
## herramienta apretada, llenas la carga, la vacias en el deposito, con el
## dinero mejoras la herramienta, y al 100 % cobras y el Departamento te
## asigna los vecinos.
##
## El decorado fijo va fundido en MultiMeshes (valla, arboles, piedras) por lo
## mismo que en v28: 36 vallas sueltas son 36 dibujados que no hacen falta.

const SAVE_EVERY := 20.0
const START_SECTOR := Cfg.GRID / 2          ## borde sur, centrado: el primer encargo

var field: Field
var player: Player
var deposit: Deposit
var farm: Node3D
const Terreno := preload("res://src/Terreno.gd")
const SolScript := preload("res://src/Sol.gd")
const ClimaScript := preload("res://src/Clima.gd")
const FarmScript := preload("res://src/Farm.gd")
## Altura del triangulo de recogida sobre el suelo: justo encima del caballon.
const CONO_ALTO := 0.14
## Huellas en planta de edificios y vallas, para que los bichos las rodeen.
var _estorbos: Array = []
## Las matas de los surcos, una tanda por sector. Se construyen con el decorado
## (antes que el campo) y se le entregan al campo en cuanto existe.
var _matas_sector: Array[Node3D] = []
var _cull_t := 0.0
var hud: Hud
var sun: DirectionalLight3D
var env: Environment
var cielo_mat: ProceduralSkyMaterial   ## el cielo, que cambia con la hora
var hora := Cfg.HORA_INICIO            ## hora del dia: manda sobre luz, cielo y sombra
var hora_corre := true                 ## la sonda y las capturas la congelan
var _hora_puesta := -1.0               ## ultima hora ya volcada sobre la luz
var cone_mi: MeshInstance3D
var puff: CPUParticles3D
var coins: CPUParticles3D

var money := 0
const RaidScript := preload("res://src/Raid.gd")
const Build := preload("res://src/Build.gd")
const RuletaScript := preload("res://src/Ruleta.gd")
const AtrezzoScript := preload("res://src/Atrezzo.gd")
const AmbienteScript := preload("res://src/Ambiente.gd")
const MoscaScript := preload("res://src/Mosca.gd")
const GallinaScript := preload("res://src/Gallina.gd")
var raid: Node3D
var delivered := 0
var played := 0.0
var deposit_placed := false
var acarreo: Node                ## transporte visible: lo que vuela no cuenta hasta llegar
var current_sector := -1

var _save_t := 0.0
var _farm_ui_t := 0.0
var _rings: Array = []          ## ondas de sector completo en vuelo: {node, mat, t}
var _pop_cd := 0.0
var ruleta: Control
var ambiente: Node
var _boost_t := 0.0             ## segundos de monedas dobles (premio de la ruleta)
var _malas_carga := 0           ## piezas malas dentro de la carga del jugador
var _mala_cd := 0.0
var clima: Node3D
var _metas_t := 0.0              ## refresco del panel de metas
var _presti_t := 0.0             ## ventana para confirmar «Nueva cosecha»
var _combo := 0                 ## zanahorias seguidas sin parar de recoger
var _combo_t := 0.0             ## tiempo desde la ultima: pasado COMBO_VENTANA se corta
const COMBO_VENTANA := 1.4
const COMBO_HITO := 25          ## cada 25 seguidas, propina en monedas
var _cone_level := -1
var _probe := false
var _shots := false
## Lo que tarda cada fase del montaje, en milisegundos. Es el unico sitio donde
## se ve si el arranque se va por el campo, por el paisaje o por la interfaz;
## son diez llamadas a get_ticks_usec en toda la partida.
var tiempos: Dictionary = {}
var _t_fase := 0
## La pantalla de Inicio monta el juego por fases y dibuja su barra entre una y
## otra: con esto en true cada fase cede un fotograma. Fuera de ella (sonda,
## capturas) el montaje va de corrido y no se salta ni un fotograma.
var desde_inicio := false
signal fase_lista(nombre: String, hechas: int, total: int)
signal construido
const FASES_TOTAL := 10


func _ready() -> void:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	_probe = "--probe" in args
	_shots = "--shots" in args
	# Mientras se monta por fases no puede correr ni _process ni la entrada: el
	# jugador y el HUD todavia no existen.
	if desde_inicio:
		process_mode = Node.PROCESS_MODE_DISABLED
	_t_fase = Time.get_ticks_usec()
	_build_environment()
	await _fase("entorno")
	_build_ground()
	await _fase("suelo")
	_build_scenery()
	await _fase("decorado")

	field = Field.new()
	field.extra = _matas_sector
	field.name = "Campo"
	add_child(field)
	field.build()
	field.sector_progress.connect(_on_sector_progress)
	field.sector_completed.connect(_on_sector_completed)
	field.dorada_cogida.connect(_on_dorada)

	await _fase("campo")

	player = Player.new()
	player.name = "Jugador"
	player.field = field
	add_child(player)
	player.picked.connect(_on_picked)
	player.load_changed.connect(_on_load_changed)

	deposit = Deposit.new()
	deposit.name = "Granero"
	add_child(deposit)
	_place_granero()

	acarreo = (preload("res://src/Acarreo.gd") as GDScript).new()
	acarreo.name = "Acarreo"
	add_child(acarreo)

	farm = FarmScript.new()
	farm.name = "Granja"
	add_child(farm)
	farm.acarreo = acarreo
	farm.setup(field, deposit)
	farm.delivered.connect(func(n: int) -> void: _deliver(n, false))
	farm.paid.connect(func(c: int) -> void:
		money += c
		if not _probe:
			Metas.sumar("ganar", c, player.tool_level)
		hud.update_money(money))
	farm.rechazadas.connect(func(n: int) -> void:
		_abono(n)
		if _mala_cd <= 0.0:
			_mala_cd = 2.5
			Sfx.mala()
			hud.toast("La planta aparta %d %s malas" % [n, Cfg.plural()] if n > 1 else "La planta aparta una pieza mala", 1.6))
	farm.changed.connect(_refresh_farm)

	await _fase("jugador y granja")

	_build_cone()
	_build_particles()
	_build_ambient()
	var fauna: Node = (preload("res://src/Fauna.gd") as GDScript).new()
	add_child(fauna)
	# Musica, viento y voces de animales; luego los animales con su cerebro.
	ambiente = AmbienteScript.new()
	ambiente.name = "Ambiente"
	add_child(ambiente)
	ambiente.fauna = fauna
	await _fase("cono, aire y ambiente")
	_build_animales()
	await _fase("animales")
	var paisaje: Node3D = (preload("res://src/Paisaje.gd") as GDScript).new()
	paisaje.name = "Paisaje"
	add_child(paisaje)
	paisaje.poblar(player, _estorbos)
	ambiente.pasto = paisaje.pasto
	# Parcela del vecino, junto al borde este de la finca (dentro del alcance del jugador).
	await _fase("paisaje")
	raid = RaidScript.new()
	raid.name = "ParcelaVecino"
	raid.position = Vector3(Cfg.FIELD_SIZE * 0.5 + 9.0, 0.0, 0.0)
	add_child(raid)
	raid.raided.connect(_on_raided)
	raid.heat_changed.connect(func(h: int) -> void: hud.update_heat(h))

	# El HUD tiene que colgar de un CanvasLayer, no del Node3D. Un Control
	# cuyo padre no es un Control ancla contra un rectangulo de 0x0: los
	# paneles con ancla 0 quedaban bien de chiripa (el desplazamiento es
	# absoluto) y todo lo anclado a la derecha o abajo se iba a coordenadas
	# negativas. Los botones existian y eran invisibles.
	await _fase("parcela del vecino")
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	hud = Hud.new()
	hud.name = "HUD"
	ui.add_child(hud)
	hud.harvest_changed.connect(func(d: bool) -> void: player.holding = d)
	hud.dump_pressed.connect(_do_dump)
	hud.shop_toggled.connect(_toggle_shop)
	hud.buy_tool.connect(_do_buy)
	hud.buy_branch.connect(_do_branch)
	hud.buy_skin.connect(_do_skin)
	hud.buy_ropa.connect(_do_ropa)
	hud.buy_machine.connect(_do_machine)
	hud.buy_planta.connect(_do_planta)
	hud.seeds_toggled.connect(_toggle_seeds)
	hud.options_toggled.connect(_toggle_options)
	hud.seed_sell.connect(func(i: int) -> void:
		var got := Seeds.sell(i)
		if got > 0:
			money += got
			Sfx.coin()
			hud.toast("Vendidas · +%d monedas" % got, 1.6)
			hud.update_seeds(Seeds.total(), Seeds.distintas(), Seeds.found)
			_refresh_all())
	hud.seed_fuse.connect(func(i: int) -> void:
		var tgt := Seeds.fuse(i)
		if tgt >= 0:
			Sfx.seeds()
			hud.toast("Fundido · 1 %s" % Seeds.nombre(tgt), 2.0)
			hud.update_seeds(Seeds.total(), Seeds.distintas(), Seeds.found))
	Seeds.changed.connect(func() -> void: hud.update_seeds(Seeds.total(), Seeds.distintas(), Seeds.found))
	Seeds.rare_drop.connect(func(i: int) -> void:
		var v: Dictionary = Seeds.VARIEDADES[i]
		hud.toast("Semilla %s · variedad %s" % [Seeds.RARITIES[v["rarity"]], Seeds.nombre(i)], 2.8))
	ruleta = RuletaScript.new()
	ruleta.name = "Ruleta"
	hud.get_parent().add_child(ruleta)
	hud.ruleta_pressed.connect(_abrir_ruleta)
	hud.jump_pressed.connect(func() -> void: player.jump_request = true)
	hud.subir_pressed.connect(_do_subir)
	hud.vista_pressed.connect(_toggle_vista)
	ruleta.premio.connect(_on_premio)
	ruleta.cerrada.connect(func() -> void: hud.set_ruleta(ruleta.disponible()))

	hud.quality_cycled.connect(func() -> void:
		Quality.cycle()
		hud.toast("Calidad: %s" % Quality.tier_name(), 1.8))

	Quality.bind(env, sun)
	Quality.tier_changed.connect(func(_t: int, nm: String) -> void:
		hud.toast("Calidad ajustada a %s" % nm, 1.6))

	# La comprobacion parte siempre de una partida nueva: si no, el campo lo
	# dejo la ejecucion anterior y las cifras de cobertura no cuadran.
	Metas.azar = not _probe and not _shots
	clima = ClimaScript.new()
	clima.name = "Clima"
	add_child(clima)
	clima.iniciar(player, sun, env)
	Metas.encargo_hecho.connect(_on_encargo)
	Metas.evento_cambio.connect(_on_evento)
	Metas.album_premio.connect(_on_album)
	Seeds.changed.connect(_revisar_album)
	hud.prestigio_pressed.connect(_do_prestigio)
	if SaveGame.exists() and not _probe:
		_load()
	else:
		_new_game()
	if not _probe and not _shots:
		_metas_inicio()

	await _fase("interfaz y guardado")
	_refresh_all()
	if not _probe and not _shots and ruleta.disponible():
		hud.toast("Tienes una tirada en la ruleta" if Progreso.racha == 0
			else "Ruleta lista · racha de %d dias" % Progreso.racha, 4.0)
	if desde_inicio:
		process_mode = Node.PROCESS_MODE_INHERIT
	construido.emit()
	if _probe:
		_run_probe()
	elif _shots:
		var sh: Node = (load("res://src/Shots.gd") as GDScript).new()
		sh.name = "Shots"
		add_child(sh)
		sh.run(self)


## Cierra una fase del montaje y la apunta en milisegundos.
func _fase(nombre: String) -> void:
	var t := Time.get_ticks_usec()
	tiempos[nombre] = (t - _t_fase) / 1000.0
	fase_lista.emit(nombre, tiempos.size(), FASES_TOTAL)
	if desde_inicio:
		await get_tree().process_frame
	_t_fase = Time.get_ticks_usec()


# ------------------------------------------------------------------- el mundo ---

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	# Cielo limpio y profundo: azul intenso arriba que se aclara de golpe en el
	# horizonte. Sin bruma que lo lave todo (referencia: Moon Sweepers).
	mat.sky_top_color = Color(0.15, 0.37, 0.76)
	mat.sky_horizon_color = Color(0.70, 0.82, 0.94)
	mat.sky_curve = 0.09
	mat.ground_bottom_color = Color(0.22, 0.32, 0.14)
	mat.ground_horizon_color = Color(0.52, 0.62, 0.42)
	mat.sun_angle_max = 8.0
	mat.sun_curve = 0.06
	mat.energy_multiplier = 1.0
	sky.sky_material = mat
	cielo_mat = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Mitad cielo, mitad luz neutra: la sombra sale fria pero no azul pitufo.
	env.ambient_light_color = Color(0.93, 0.90, 0.78)
	env.ambient_light_sky_contribution = 0.25
	# Ambiente bajo: las sombras quedan frias y con cuerpo, no grises.
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	# Niebla de polvo, casi neutra: azul cielo sobre tierra marron da rosa.
	env.fog_light_color = Color(0.74, 0.83, 0.90)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.15
	env.fog_aerial_perspective = 0.05
	# ACES da una curva mas cinematografica que el filmic plano.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 2.4
	env.tonemap_exposure = 0.92
	# Brillo suave (lo activa Quality en escalon alto): solo florecen las luces.
	env.glow_intensity = 0.6
	env.glow_bloom = 0.16
	env.glow_strength = 1.1
	env.glow_hdr_threshold = 0.88
	env.glow_hdr_scale = 2.0
	# Colores vivos y comodos (no belico): un empujon de saturacion sobre el
	# filmic, que de por si apaga el color. Las texturas y el relieve se mantienen.
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.26   # mas color: era 1.16
	env.adjustment_contrast = 1.06
	env.adjustment_brightness = 1.0

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	# Rotacion, color, energia y opacidad de sombra las pone SolScript.aplicar()
	# a partir de la hora. Aqui queda solo lo que no depende de ella.
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 0.5           # sombras nitidas: son las que dibujan la escena (el probe lo exige)
	sun.shadow_bias = 0.03
	# Con el sol bajo, el caballon se sombreaba a si mismo en dientes de sierra
	# a lo largo del surco. El sesgo normal aparta el muestreo de la superficie.
	sun.shadow_normal_bias = 2.2
	sun.light_specular = 0.8
	add_child(sun)
	# Primera vuelta: deja luz, cielo y ambiente en la hora de inicio.
	SolScript.aplicar(hora, sun, env, cielo_mat)


func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(Cfg.FIELD_SIZE + 90.0, Cfg.FIELD_SIZE + 90.0)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = Assets.ground_mat
	mi.name = "Suelo"
	add_child(mi)

	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(Cfg.FIELD_SIZE + 90.0, 2.0, Cfg.FIELD_SIZE + 90.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, -1.0, 0)
	body.add_child(col)
	add_child(body)


## Valla, arboles y piedras: tres MultiMeshes, tres dibujados.
func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	var half := Cfg.FIELD_SIZE * 0.5

	# --- valla perimetral
	var post := BoxMesh.new()
	post.size = Vector3(0.12, 1.15, 0.12)
	var wood := StandardMaterial3D.new()
	# Valla blanca: borde limpio de la finca contra la tierra y el cielo.
	wood.albedo_color = Color(0.90, 0.90, 0.88)
	wood.roughness = 0.70
	wood.normal_enabled = true
	wood.normal_texture = Assets.metal_mat.normal_texture
	wood.normal_scale = 0.15
	Assets.acabado(wood)
	post.material = wood
	var step := 3.2
	var per_side := int((Cfg.FIELD_SIZE + 6.0) / step)
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.mesh = post
	fmm.instance_count = per_side * 4
	var k := 0
	for side in 4:
		for i in per_side:
			var d := -half - 3.0 + i * step
			var p: Vector3
			match side:
				0: p = Vector3(d, 0.57, -half - 3.0)
				1: p = Vector3(d, 0.57, half + 3.0)
				2: p = Vector3(-half - 3.0, 0.57, d)
				_: p = Vector3(half + 3.0, 0.57, d)
			var b := Basis(Vector3.UP, rng.randf_range(-0.12, 0.12))
			b = b.rotated(Vector3.FORWARD, rng.randf_range(-0.045, 0.045))
			# Hueco de la portera al patio: ahi no hay postes.
			if side == 0 and absf(d - Cfg.GATE_X) < Cfg.GATE_HALF + 0.3:
				b = Basis().scaled(Vector3.ZERO)
			# Portillo del oeste, para subir al monte.
			if side == 2 and absf(d - Cfg.PORT_Z) < Cfg.PORT_HALF + 0.3:
				b = Basis().scaled(Vector3.ZERO)
			fmm.set_instance_transform(k, Transform3D(b, p))
			k += 1
	var fi := MultiMeshInstance3D.new()
	fi.multimesh = fmm
	fi.name = "Valla"
	add_child(fi)

	# --- arboles al otro lado de la valla: una malla con tronco y copa
	var tree := _tree_mesh()
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	tmm.mesh = tree
	tmm.instance_count = 150
	for i in 150:
		var lejos := i >= 84
		var a := (TAU * i / 84.0 if not lejos else TAU * (i - 84) / 66.0 + 0.02) + rng.randf_range(-0.04, 0.04)
		var r := half + (rng.randf_range(8.0, 38.0) if not lejos else rng.randf_range(48.0, 85.0))
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = Terreno.altura(p.x, p.z)
		# Hueco reservado a la parcela del vecino: ningun arbol dentro.
		var en_patio := p.x > Cfg.YARD_X0 - 4.0 and p.x < Cfg.YARD_X1 + 4.0 and p.z < -half and p.z > Cfg.YARD_Z1 - 4.0
		if p.distance_to(Vector3(half + 9.0, 0, 0)) < 10.0 or en_patio:
			tmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), p))
			continue
		var sc := rng.randf_range(0.78, 1.45)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.2), sc))
		tmm.set_instance_transform(i, Transform3D(b, p))
	var ti := MultiMeshInstance3D.new()
	ti.multimesh = tmm
	ti.name = "Arboles"
	add_child(ti)

	# --- piedras dentro del campo, en los pasillos entre sectores
	var rock := SphereMesh.new()
	rock.radius = 0.30
	rock.height = 0.44
	rock.radial_segments = 8
	rock.rings = 5
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.49, 0.44, 0.36)
	rmat.roughness = 0.92
	rmat.normal_enabled = true
	rmat.normal_texture = Assets.ground_mat.normal_texture
	rmat.normal_scale = 0.8
	Assets.acabado(rmat)
	rock.material = rmat
	var rmm := MultiMesh.new()
	rmm.transform_format = MultiMesh.TRANSFORM_3D
	rmm.mesh = rock
	rmm.instance_count = 54
	for i in 54:
		var p := Vector3(rng.randf_range(-half, half), rng.randf_range(-0.10, 0.04), rng.randf_range(-half, half))
		var sc := rng.randf_range(0.45, 1.5)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.7, sc * rng.randf_range(0.8, 1.3)))
		rmm.set_instance_transform(i, Transform3D(b, p))
	var ri := MultiMeshInstance3D.new()
	ri.multimesh = rmm
	ri.name = "Piedras"
	add_child(ri)

	# --- rieles de la valla: dos largueros por lado unen los postes y la
	# convierten en una valla de verdad, no en postes sueltos.
	var rail_len := Cfg.FIELD_SIZE + 6.0
	for side in 4:
		for yy in [0.42, 0.92]:
			var horiz := side < 2
			var off := -half - 3.0 if side == 0 or side == 2 else half + 3.0
			if side == 0:
				# Linde del patio: dos tramos, uno a cada lado de la portera.
				for tramo in [[-half - 3.0, Cfg.GATE_X - Cfg.GATE_HALF], [Cfg.GATE_X + Cfg.GATE_HALF, half + 3.0]]:
					var r2 := BoxMesh.new()
					r2.size = Vector3(tramo[1] - tramo[0], 0.07, 0.07)
					r2.material = wood
					var m2 := MeshInstance3D.new()
					m2.mesh = r2
					m2.position = Vector3((tramo[0] + tramo[1]) * 0.5, yy, off)
					add_child(m2)
				continue
			if side == 2:
				# Valla oeste: dos tramos, con el portillo en medio.
				for tramo in [[-half - 3.0, Cfg.PORT_Z - Cfg.PORT_HALF], [Cfg.PORT_Z + Cfg.PORT_HALF, half + 3.0]]:
					var rw := BoxMesh.new()
					rw.size = Vector3(0.07, 0.07, tramo[1] - tramo[0])
					rw.material = wood
					var mw := MeshInstance3D.new()
					mw.mesh = rw
					mw.position = Vector3(off, yy, (tramo[0] + tramo[1]) * 0.5)
					add_child(mw)
				continue
			var rail := BoxMesh.new()
			rail.size = Vector3(rail_len, 0.07, 0.07) if horiz else Vector3(0.07, 0.07, rail_len)
			rail.material = wood
			var mi := MeshInstance3D.new()
			mi.mesh = rail
			mi.position = Vector3(0, yy, off) if horiz else Vector3(off, yy, 0)
			add_child(mi)
	_build_portera(half)

	_build_pradera(rng, half)
	_build_scatter(rng, half)
	_build_cesped(rng, half)

	var atr: Node3D = AtrezzoScript.new()
	atr.name = "Atrezzo"
	add_child(atr)
	atr.construir(half, rng)
	# Cientos de piezas sueltas fundidas en una malla por material: si no,
	# cada flor de jardinera era un dibujado.
	Build.fusionar(atr)


## Vegetacion y detalle esparcidos por el campo: hierba, flores y guijarros.
## Tres MultiMeshes mas, para que el suelo deje de ser tierra vacia de beta.
func _build_scatter(rng: RandomNumberGenerator, half: float) -> void:
	# hierba
	var grass := _grass_mesh()
	var gmm := MultiMesh.new()
	gmm.transform_format = MultiMesh.TRANSFORM_3D
	gmm.mesh = grass
	gmm.instance_count = 520
	for i in 520:
		var p := Vector3(rng.randf_range(-half - 2.0, half + 2.0), 0.0, rng.randf_range(-half - 2.0, half + 2.0))
		var sc := rng.randf_range(0.7, 1.25)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.2), sc))
		gmm.set_instance_transform(i, Transform3D(b, p))
	var gi := MultiMeshInstance3D.new()
	gi.multimesh = gmm
	gi.name = "Hierba"
	add_child(gi)

	# flores
	var flower := _flower_mesh()
	var lmm := MultiMesh.new()
	lmm.transform_format = MultiMesh.TRANSFORM_3D
	lmm.use_colors = true
	lmm.mesh = flower
	lmm.instance_count = 260
	var petals := [Color(1.0, 0.90, 0.35), Color(0.98, 0.98, 0.98), Color(1.0, 0.50, 0.75), Color(0.75, 0.60, 1.0),
		Color(1.0, 0.35, 0.30), Color(0.45, 0.65, 1.0)]
	for i in 260:
		var p := Vector3(rng.randf_range(-half - 1.0, half + 1.0), rng.randf_range(0.02, 0.10), rng.randf_range(-half - 1.0, half + 1.0))
		var sc := rng.randf_range(0.8, 1.4)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
		lmm.set_instance_transform(i, Transform3D(b, p))
		lmm.set_instance_color(i, petals[rng.randi() % petals.size()])
	var li := MultiMeshInstance3D.new()
	li.multimesh = lmm
	li.name = "Flores"
	add_child(li)

	# guijarros pequenos
	var peb := SphereMesh.new()
	peb.radius = 0.11; peb.height = 0.15; peb.radial_segments = 6; peb.rings = 3
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.55, 0.50, 0.42)
	pmat.roughness = 0.95
	peb.material = pmat
	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.mesh = peb
	pmm.instance_count = 140
	for i in 140:
		var p := Vector3(rng.randf_range(-half, half), rng.randf_range(-0.03, 0.02), rng.randf_range(-half, half))
		var sc := rng.randf_range(0.5, 1.6)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.7, sc))
		pmm.set_instance_transform(i, Transform3D(b, p))
	var pi := MultiMeshInstance3D.new()
	pi.multimesh = pmm
	pi.name = "Guijarros"
	add_child(pi)


## Pradera alrededor de la finca: suelo verde fuera de la valla (sin pisar el
## patio) y un cinturon de matas altas pegado a ella. Una malla y un MultiMesh.
func _build_pradera(rng: RandomNumberGenerator, half: float) -> void:
	var o := half + 260.0
	var f := half + 3.25
	var x0 := Cfg.YARD_X0
	var x1 := Cfg.YARD_X1
	var rects := [
		[-o, o, f, o],                        # sur
		[f, o, -f, f], [-o, -f, -f, f],       # este, oeste
		[-o, x0, -o, -f], [x1, o, -o, -f],    # norte, a los lados del patio
		[x0, x1, -o, Cfg.YARD_Z1],            # norte, detras del patio
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for r: Array in rects:
		var a := Vector3(r[0], 0.006, r[2])
		var b := Vector3(r[1], 0.006, r[2])
		var c := Vector3(r[1], 0.006, r[3])
		var d := Vector3(r[0], 0.006, r[3])
		for v: Vector3 in [a, c, b, a, d, c]:
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Assets.meadow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Pradera"
	add_child(mi)

	# Matas altas: densas junto a la valla y aclarando hacia fuera.
	var grass := _grass_mesh()
	var n := 3200
	var gmm := MultiMesh.new()
	gmm.transform_format = MultiMesh.TRANSFORM_3D
	gmm.mesh = grass
	gmm.instance_count = n
	var vecino := Vector3(half + 9.0, 0, 0)
	for i in n:
		var lado := rng.randi() % 4
		var dist := f + 0.2 + pow(rng.randf(), 1.8) * 26.0
		var t := rng.randf_range(-half - 40.0, half + 40.0)
		var p: Vector3
		match lado:
			0: p = Vector3(t, 0, dist)
			1: p = Vector3(t, 0, -dist)
			2: p = Vector3(dist, 0, t)
			_: p = Vector3(-dist, 0, t)
		var fuera := p.x > x0 - 1.0 and p.x < x1 + 1.0 and p.z < -half and p.z > Cfg.YARD_Z1 - 1.0
		fuera = fuera or p.distance_to(vecino) < 7.5
		var sc := 0.0 if fuera else rng.randf_range(1.0, 2.1)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.35), sc))
		gmm.set_instance_transform(i, Transform3D(b, p))
	var gi := MultiMeshInstance3D.new()
	gi.multimesh = gmm
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.name = "PraderaMatas"
	add_child(gi)

	# Flores sueltas en la pradera: puntos de color sobre el verde.
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.use_colors = true
	fmm.mesh = _flower_mesh()
	fmm.instance_count = 1200
	var petals := [Color(1.0, 0.88, 0.25), Color(0.98, 0.98, 0.96), Color(1.0, 0.55, 0.18), Color(0.80, 0.55, 1.0),
		Color(0.98, 0.28, 0.32), Color(0.40, 0.60, 1.0), Color(1.0, 0.50, 0.78)]
	for i in 1200:
		var dist := f + 0.5 + pow(rng.randf(), 1.4) * 30.0
		var t := rng.randf_range(-half - 40.0, half + 40.0)
		var p: Vector3
		match i % 4:
			0: p = Vector3(t, 0.03, dist)
			1: p = Vector3(t, 0.03, -dist)
			2: p = Vector3(dist, 0.03, t)
			_: p = Vector3(-dist, 0.03, t)
		var fuera := p.x > x0 - 1.0 and p.x < x1 + 1.0 and p.z < -half and p.z > Cfg.YARD_Z1 - 1.0
		fuera = fuera or p.distance_to(vecino) < 7.5
		var sc := 0.0 if fuera else rng.randf_range(1.1, 1.8)
		fmm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), p))
		fmm.set_instance_color(i, petals[rng.randi() % petals.size()])
	var fi := MultiMeshInstance3D.new()
	fi.multimesh = fmm
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fi.name = "PraderaFlores"
	add_child(fi)


## Mata de hierba: tres pares de hojas cruzadas, degradado verde en vertice.
func _grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Color(0.22, 0.44, 0.14)
	var tipc := Color(0.52, 0.80, 0.30)
	for blade in 5:
		var a := TAU * blade / 5.0
		var dir := Vector3(cos(a), 0, sin(a)) * 0.10
		var lean := Vector3(cos(a + 0.6), 0, sin(a + 0.6)) * 0.07
		var h := 0.34 + 0.08 * (blade % 2)
		var top := dir * 1.4 + lean + Vector3(0, h, 0)
		var w := Vector3(-dir.z, 0, dir.x) * 0.9
		_tri3c(st, -w, w, top, base, base, tipc)
		_tri3c(st, w, -w, top, base, base, tipc)
	st.generate_normals()
	var mesh := st.commit()
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Plano: la hierba cruzada deja normales laterales que quedaban casi negras
	# a contraluz. Asi es siempre verde vivo, el truco estilizado de siempre.
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(0, mt)
	return mesh


## Flor: cinco petalos en abanico mas centro. Color por instancia (use_colors).
func _flower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# capullo: petalos que suben y se abren desde un centro bajo
	var c := Vector3(0, 0.04, 0)
	for k in 5:
		var a := TAU * k / 5.0
		var out := Vector3(cos(a), 0, sin(a))
		var tip := c + out * 0.10 + Vector3(0, 0.16, 0)
		var w := Vector3(-out.z, 0, out.x) * 0.045
		_tri3c(st, c - w, c + w, tip, Color(0.95, 0.9, 0.5), Color(0.95, 0.9, 0.5), Color.WHITE)
	var mesh := st.commit()
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.roughness = 0.8
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mt)
	return mesh


## _tri3 con color por vertice (degradado).
func _tri3c(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca); st.add_vertex(a)
	st.set_color(cb); st.add_vertex(b)
	st.set_color(cc); st.add_vertex(c)


func _tree_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# tronco: base ensanchada (raices) que afina hacia arriba, en dos tramos
	var segs := 7
	var trunk_lo := Color(0.30, 0.19, 0.10)
	var trunk_hi := Color(0.42, 0.28, 0.15)
	for s in segs:
		var a0 := TAU * s / segs
		var a1 := TAU * (s + 1) / segs
		for tramo in [[0.0, 0.42, 1.6, 0.26], [1.6, 0.26, 3.3, 0.17]]:
			var y0: float = tramo[0]; var rb: float = tramo[1]
			var y1: float = tramo[2]; var rt: float = tramo[3]
			var p0 := Vector3(cos(a0) * rb, y0, sin(a0) * rb)
			var p1 := Vector3(cos(a1) * rb, y0, sin(a1) * rb)
			var q0 := Vector3(cos(a0) * rt, y1, sin(a0) * rt)
			var q1 := Vector3(cos(a1) * rt, y1, sin(a1) * rt)
			var cl := trunk_lo.lerp(trunk_hi, y0 / 3.3)
			_tri3(st, p0, q0, q1, cl)
			_tri3(st, p0, q1, p1, cl)
	# copa: cinco lobulos facetados apilados, hechos a mano para no pagar una
	# SphereMesh de 200 triangulos por arbol. Verde mas claro arriba (al sol).
	# Seis lobulos de cuatro filas, no siete de cinco: la copa son 150 arboles
	# a 518 triangulos y la mitad de cada esfera queda dentro de la de al lado.
	for lobe in 6:
		var c := Vector3(cos(lobe * 2.4) * 0.95, 3.5 + lobe * 0.44, sin(lobe * 2.4) * 0.95)
		var rad := 1.72 - lobe * 0.15
		var rows := 4
		for r in rows:
			var t0 := float(r) / rows * PI
			var t1 := float(r + 1) / rows * PI
			for s in segs:
				var a0 := TAU * s / segs
				var a1 := TAU * (s + 1) / segs
				var updn := (c.y - 3.3 + cos(t0) * rad) / 3.0
				var col := Color(0.14, 0.38, 0.10).lerp(Color(0.44, 0.74, 0.24), clampf(updn, 0.0, 1.0))
				_tri3(st, c + _sph(rad, t0, a0), c + _sph(rad, t1, a0), c + _sph(rad, t1, a1), col)
				_tri3(st, c + _sph(rad, t0, a0), c + _sph(rad, t1, a1), c + _sph(rad, t0, a1), col)
	st.generate_normals()
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.84
	m.surface_set_material(0, mat)
	return m


func _sph(r: float, theta: float, phi: float) -> Vector3:
	return Vector3(sin(theta) * cos(phi) * r, cos(theta) * r, sin(theta) * sin(phi) * r)


func _tri3(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c]:
		st.set_color(col)
		st.add_vertex(v)


## Huella del cono en el suelo: dice al jugador exactamente que va a coger.
## Se reconstruye solo al cambiar de herramienta, no por fotograma.
func _build_cone() -> void:
	cone_mi = MeshInstance3D.new()
	cone_mi.name = "HuellaCono"
	cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cone_mi)
	_rebuild_cone()


func _rebuild_cone() -> void:
	if _cone_level == player.tool_level:
		return
	_cone_level = player.tool_level
	var reach := Progreso.stat(_cone_level, "range")
	var half_a := deg_to_rad(Progreso.stat(_cone_level, "cone"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 22
	var inner := reach * Cfg.CLOSE_CLEAN
	# Hueco en el centro: el cuerpo del jugador no queda tapado por el triangulo.
	var hueco := minf(0.9, reach * 0.5)
	# El sector del cono, con el borde mas brillante.
	for i in steps:
		var a0 := -half_a + 2.0 * half_a * i / steps
		var a1 := -half_a + 2.0 * half_a * (i + 1) / steps
		var p0 := Vector3(sin(a0) * reach, 0, -cos(a0) * reach)
		var p1 := Vector3(sin(a1) * reach, 0, -cos(a1) * reach)
		var q0 := Vector3(sin(a0) * hueco, 0, -cos(a0) * hueco)
		var q1 := Vector3(sin(a1) * hueco, 0, -cos(a1) * hueco)
		_tri3(st, q0, p0, p1, Color(1.0, 0.78, 0.30, 0.12))
		_tri3(st, q0, p1, q1, Color(1.0, 0.78, 0.30, 0.12))
	# Borde del cono: franja fina en el arco y en los dos radios, para que el
	# limite se lea aunque el relleno sea casi transparente.
	var rim := 0.07
	var rim_col := Color(1.0, 0.86, 0.45, 0.6)
	for i in steps:
		var a0 := -half_a + 2.0 * half_a * i / steps
		var a1 := -half_a + 2.0 * half_a * (i + 1) / steps
		var o0 := Vector3(sin(a0) * reach, 0.003, -cos(a0) * reach)
		var o1 := Vector3(sin(a1) * reach, 0.003, -cos(a1) * reach)
		var n0 := Vector3(sin(a0) * (reach - rim), 0.003, -cos(a0) * (reach - rim))
		var n1 := Vector3(sin(a1) * (reach - rim), 0.003, -cos(a1) * (reach - rim))
		_tri3(st, n0, o0, o1, rim_col)
		_tri3(st, n0, o1, n1, rim_col)
	for sgn in [-1.0, 1.0]:
		var edge := Vector3(sin(sgn * half_a), 0.0, -cos(sgn * half_a))
		var side := Vector3(-edge.z, 0.0, edge.x).normalized() * 0.035
		var tip := edge * reach + Vector3(0, 0.003, 0)
		_tri3(st, -side + Vector3(0, 0.003, 0), side + Vector3(0, 0.003, 0), tip + side, rim_col)
		_tri3(st, -side + Vector3(0, 0.003, 0), tip + side, tip - side, rim_col)
	# El circulo de limpieza de cerca.
	for i in 24:
		var a0 := TAU * i / 24.0
		var a1 := TAU * (i + 1) / 24.0
		_tri3(st, Vector3.ZERO,
			Vector3(sin(a0) * inner, 0.001, -cos(a0) * inner),
			Vector3(sin(a1) * inner, 0.001, -cos(a1) * inner),
			Color(0.42, 0.90, 0.48, 0.065))
	st.generate_normals()
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Con `no_depth_test` el triangulo se pintaba ENCIMA de la mano en primera
	# persona: media mano amarilla. Ahora respeta la profundidad y en cambio
	# flota por encima de la cresta del caballon, que es lo que lo tapaba.
	mat.no_depth_test = false
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.surface_set_material(0, mat)
	cone_mi.mesh = m


## Sin esto el color de la particula no llega al pixel y todo sale blanco.
func _particle_mat() -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.roughness = 0.9
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return mt


## Vida ambiente: motas de polvo flotando al sol e insectos revoloteando.
## Cuelgan del jugador para seguirle; con local_coords=false las particulas
## se quedan en el mundo y se las deja atras al andar.
func _build_ambient() -> void:
	# --- polvo en suspension
	var dust_mat := StandardMaterial3D.new()
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dust_mat.vertex_color_use_as_albedo = true
	dust_mat.albedo_color = Color(1.0, 0.95, 0.82, 0.22)
	# Mota redonda y que se apaga al pegarse a la camara: un quad de 5 cm a
	# 10 cm del ojo era un cuadrado gris de 50 px en mitad del cielo.
	dust_mat.albedo_texture = Assets.mota_tex()
	dust_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	dust_mat.distance_fade_min_distance = 0.6
	dust_mat.distance_fade_max_distance = 1.6
	var dq := QuadMesh.new(); dq.size = Vector2(0.05, 0.05)
	dust_mat.disable_receive_shadows = true
	dq.material = dust_mat
	var dust := CPUParticles3D.new()
	dust.name = "Polvo"
	dust.mesh = dq
	dust.amount = 110
	dust.lifetime = 8.0
	dust.preprocess = 6.0
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(13, 5, 13)
	dust.direction = Vector3(0.2, 1.0, 0.1)
	dust.spread = 50.0
	dust.gravity = Vector3(0.05, 0.03, 0.0)
	dust.initial_velocity_min = 0.04
	dust.initial_velocity_max = 0.22
	dust.damping_min = 0.05
	dust.damping_max = 0.2
	dust.scale_amount_min = 0.4
	dust.scale_amount_max = 1.3
	dust.position = Vector3(0, 2.0, 0)
	player.add_child(dust)

	# --- enjambre de insectos cerca del jugador
	var bug_mat := StandardMaterial3D.new()
	bug_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bug_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bug_mat.albedo_color = Color(0.10, 0.08, 0.06)
	var bq := SphereMesh.new()
	bq.radius = 0.018; bq.height = 0.036; bq.radial_segments = 6; bq.rings = 3
	bq.material = bug_mat
	var bugs := CPUParticles3D.new()
	bugs.name = "Insectos"
	bugs.mesh = bq
	bugs.amount = 38
	bugs.lifetime = 2.6
	bugs.local_coords = false
	bugs.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bugs.emission_box_extents = Vector3(5, 1.4, 5)
	bugs.direction = Vector3(1, 0.2, 0)
	bugs.spread = 180.0
	bugs.gravity = Vector3.ZERO
	bugs.initial_velocity_min = 0.3
	bugs.initial_velocity_max = 0.9
	bugs.damping_min = 1.2
	bugs.damping_max = 2.4
	bugs.scale_amount_min = 0.7
	bugs.scale_amount_max = 1.2
	bugs.position = Vector3(0, 1.1, -1.5)
	player.add_child(bugs)



func _build_particles() -> void:
	# Tierra que salta donde estas aspirando.
	puff = CPUParticles3D.new()
	puff.name = "Tierra"
	puff.emitting = false
	puff.amount = 36
	puff.lifetime = 0.55
	puff.local_coords = false
	puff.direction = Vector3(0, 1, 0)
	puff.spread = 42.0
	puff.initial_velocity_min = 1.0
	puff.initial_velocity_max = 2.6
	puff.gravity = Vector3(0, -Cfg.GRAVEDAD, 0)
	puff.scale_amount_min = 0.05
	puff.scale_amount_max = 0.13
	puff.color = Assets.C_SOIL
	var pm := SphereMesh.new()
	pm.radius = 0.5; pm.height = 1.0; pm.radial_segments = 6; pm.rings = 3
	pm.material = _particle_mat()
	puff.mesh = pm
	puff.scale_amount_min = 0.03
	puff.scale_amount_max = 0.085
	add_child(puff)

	# Monedas al cobrar un sector.
	coins = CPUParticles3D.new()
	coins.name = "Monedas"
	coins.emitting = false
	coins.one_shot = true
	coins.amount = 48
	coins.lifetime = 1.5
	coins.local_coords = false
	coins.direction = Vector3(0, 1, 0)
	coins.spread = 32.0
	coins.initial_velocity_min = 5.0
	coins.initial_velocity_max = 9.0
	coins.gravity = Vector3(0, -Cfg.GRAVEDAD, 0)
	coins.angular_velocity_min = -720.0
	coins.angular_velocity_max = 720.0
	coins.scale_amount_min = 0.10
	coins.scale_amount_max = 0.17
	coins.color = Color(1.0, 0.82, 0.30)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5; cm.bottom_radius = 0.5; cm.height = 0.12; cm.radial_segments = 8; cm.rings = 1
	cm.material = _particle_mat()
	coins.mesh = cm
	add_child(coins)


# ------------------------------------------------------------------- partida ---

## Posicion fija del granero: en la entrada de la finca, junto al sitio de
## aparicion del primer sector.
## Robo a la parcela del vecino: el botin va directo a la cuenta, sin pasar por el granero.
func _on_raided(gain: int) -> void:
	money += gain
	Sfx.coin()
	hud.update_money(money)
	hud.toast("Robado al vecino · +%s monedas · vigilancia %d / %d" % [Cfg.fmt_num(gain), raid.heat, RaidScript.MAX_HEAT], 2.0)


func _granero_pos() -> Vector3:
	return Cfg.GRANERO_POS


## Portera del patio: dos postes gruesos, travesano con rotulo y las dos hojas
## abiertas contra la valla. Es lo primero que se ve del patio desde el campo.
func _build_portera(half: float) -> void:
	var z := -half - 3.0
	var gx := Cfg.GATE_X
	var gh := Cfg.GATE_HALF
	for sx in [-1.0, 1.0]:
		add_child(Build.mi(Build.caja(Vector3(0.32, 3.4, 0.32)), Assets.wood_warm_mat, Vector3(gx + sx * (gh + 0.2), 1.7, z)))
		add_child(Build.mi(Build.caja(Vector3(0.4, 0.12, 0.4)), Assets.plastic_light_mat, Vector3(gx + sx * (gh + 0.2), 3.44, z)))
		Build.solido(self, Vector3(0.5, 3.4, 0.5), Vector3(gx + sx * (gh + 0.2), 1.7, z))
		# Hoja abierta: bastidor de tubo con su diagonal, girada hacia el campo.
		var hoja := Node3D.new()
		hoja.position = Vector3(gx + sx * gh, 0, z)
		hoja.rotation.y = sx * -1.35
		add_child(hoja)
		var w := gh - 0.1
		for yy in [0.25, 1.15]:
			hoja.add_child(Build.mi(Build.caja(Vector3(w, 0.07, 0.07)), Assets.plastic_mat, Vector3(-sx * w * 0.5, yy, 0)))
		hoja.add_child(Build.mi(Build.caja(Vector3(0.07, 1.0, 0.07)), Assets.plastic_mat, Vector3(-sx * w, 0.7, 0)))
		var diag := sqrt(w * w + 0.81)
		hoja.add_child(Build.mi(Build.caja(Vector3(diag, 0.06, 0.06)), Assets.plastic_light_mat, Vector3(-sx * w * 0.5, 0.7, 0), Vector3(0, 0, sx * atan2(0.9, w))))
	add_child(Build.mi(Build.caja(Vector3(gh * 2.0 + 0.9, 0.3, 0.3)), Assets.wood_warm_mat, Vector3(gx, 3.25, z)))
	add_child(Build.mi(Build.caja(Vector3(3.4, 0.5, 0.06)), Assets.plastic_light_mat, Vector3(gx, 2.8, z + 0.18)))
	var l := Label3D.new()
	l.text = "PATIO DE LA GRANJA"
	l.font = Cfg.fuente("Black")
	l.font_size = 64
	l.pixel_size = 0.0042
	l.position = Vector3(gx, 2.8, z + 0.22)
	l.double_sided = false
	var pix := l.pixel_size
	Build.encajar(l, 3.4, 0.5)
	add_child(l)
	var l2 := l.duplicate() as Label3D
	l2.pixel_size = pix
	l2.text = "CAMPO"
	l2.position = Vector3(gx, 2.8, z - 0.22)
	l2.rotation.y = PI
	add_child(Build.mi(Build.caja(Vector3(1.6, 0.5, 0.06)), Assets.plastic_light_mat, Vector3(gx, 2.8, z - 0.18)))
	Build.encajar(l2, 1.6, 0.5)
	add_child(l2)


func _place_granero() -> void:
	deposit.position = _granero_pos()
	deposit.visible = true
	deposit_placed = true


func _new_game(conservar := false) -> void:
	player.conduce = null
	if not conservar:
		Metas.reset_total()
	_malas_carga = 0
	money = 0
	Progreso.reset()
	farm.reset()
	player.tool_view.refresh_skin()
	delivered = 0
	played = 0.0
	field.set_state(START_SECTOR, 1)
	var c := Cfg.sector_center(START_SECTOR)
	player.position = c + Vector3(0, 0.05, Cfg.SECTOR_SIZE * 0.36)
	player.set_tool(0, false)
	_place_granero()
	hud.toast("Sector %s asignado · de momento, a mano"
		% Cfg.sector_name(START_SECTOR), 6.0)


func _load() -> void:
	player.conduce = null
	var st := SaveGame.load_state()
	if st.is_empty():
		_new_game()
		return
	field.world_seed = st["seed"]
	money = st["money"]
	delivered = st["delivered"]
	played = st["played"]
	var states: PackedByteArray = st["states"]
	var mask: PackedByteArray = st["mask"]
	var pos: Vector3 = st["pos"]
	# Partida de un campo mas pequeno (9x9): se coloca en el nuevo, pegada al patio.
	for gv in [9, 6]:
		if states.size() == gv * gv and gv != Cfg.GRID:
			var mig := Field.migrar_cuadricula(states, mask, gv)
			if mig.is_empty():
				_new_game()
				return
			states = mig["states"]
			mask = mig["mask"]
			pos.z += float(mig["dz"])
			break
	for s in mini(states.size(), Cfg.SECTORS):
		field.sector_state[s] = states[s]
	field.apply_mask(mask)
	player.position = pos
	player.rotation.y = st["yaw"]
	player._yaw = st["yaw"]
	player.set_tool(st["tool"], false)
	player.load_now = mini(st["load"], player.capacity())
	Seeds.from_bytes(st.get("seeds", PackedByteArray()))
	Progreso.reset()
	Progreso.from_bytes(st.get("prog", PackedByteArray()))
	farm.reset()
	farm.from_bytes(st.get("farm", PackedByteArray()))
	player.tool_view.refresh_skin()
	_cone_level = -1
	_place_granero()
	hud.toast("Partida recuperada · %s monedas · %.1f %% del campo" % [Cfg.fmt_num(money), field.field_percent()], 3.6)


func _save() -> void:
	if acarreo != null:
		acarreo.completar_todo()
	SaveGame.save({
		"seed": field.world_seed,
		"money": money,
		"tool": player.tool_level,
		"load": player.load_now,
		"played": played,
		"delivered": delivered,
		"pos": player.position,
		"yaw": player.rotation.y,
		"dep_pos": deposit.position,
		"dep_placed": deposit_placed,
		"states": field.sector_state,
		"mask": field.alive_mask(),
		"seeds": Seeds.to_bytes(),
		"prog": Progreso.to_bytes(),
		"farm": farm.to_bytes(),
	})
	if not _probe:
		Metas.guardar()


# -------------------------------------------------------------------- acciones ---

func _toggle_options() -> void:
	if hud.shop_visible():
		hud.set_shop(false, money, player.tool_level)
	if hud.seeds_visible():
		hud.set_seeds(false)
	hud.set_options(not hud.options_visible())


func _toggle_seeds() -> void:
	if hud.shop_visible():
		hud.set_shop(false, money, player.tool_level)
	hud.set_seeds(not hud.seeds_visible())


func _do_plant() -> void:
	# El granero es fijo; no se planta ni se mueve.
	pass


## Maquina propia mas cercana al jugador (a menos de 6 m), o null.
var _vista_antes := false


func _maquina_cerca() -> Node3D:
	var mejor: Node3D = null
	var dmin := 6.0
	for mq in farm.maquinas:
		if mq == null:
			continue
		var d := player.position.distance_to((mq as Node3D).global_position)
		if d < dmin:
			dmin = d
			mejor = mq
	return mejor


func _actualiza_subir() -> void:
	if player.conduce != null:
		hud.set_subir("Bajar")
	elif _maquina_cerca() != null and not hud.shop_visible():
		hud.set_subir("Subir")
	else:
		hud.set_subir("")


## Sube o baja de la maquina de al lado: al volante, el pulgar o WASD la
## llevan y el cabezal cosecha al avanzar; el granero recibe lo que descargues.
func _do_subir() -> void:
	if player.menu_open:
		return
	if player.conduce != null:
		var mq := player.conduce
		player.conduce = null
		player.tool_view.visible = true
		player.set_tercera(_vista_antes)
		player.position = mq.global_position + mq.global_transform.basis.x * 3.4
		player.position.y = 0.05
		mq.bajar()
		hud.toast("Bajas de la máquina: sigue sola", 3.0)
		return
	var cerca := _maquina_cerca()
	if cerca == null:
		return
	player.conduce = cerca
	cerca.subir(player)
	player.tool_view.visible = false
	# Al volante solo se ve en tercera persona; al bajar vuelve la vista de antes.
	_vista_antes = player.tercera
	player.set_tercera(true)
	hud.toast("Al volante: avanza para cosechar, vacía junto al granero · G o Bajar", 5.0)


func _do_dump() -> void:
	if not deposit_placed or not deposit.near(player.position):
		return
	var n := player.dump()
	if n <= 0:
		return
	var malas := mini(_malas_carga, n)
	_malas_carga = 0
	# La carga sale de la boquilla y cae en el monton: cuenta y cobra al llegar.
	acarreo.enviar(player.punto_carga(), deposit.punto_pila(), n, 0.9, Callable(self, "_llega_carga").bind(malas))


## Llegada de la carga del jugador: se pesa, se cobra y se almacena.
func _llega_carga(n: int, malas := 0) -> void:
	var pay := _deliver(n, true, malas)
	Sfx.dump(n)
	var buenas := n - malas
	var txt := "%d %s · %.1f kg · +%d monedas · semillero x%.2f" % [buenas, Cfg.plural(), buenas * Cfg.kg(), pay, Seeds.pay_mult()]
	if malas > 0:
		txt += " · %d podridas tiradas" % malas
	hud.toast(txt, 2.4)
	_refresh_all()


## Entrega en el granero, venga del jugador o de una maquina: se cobra a precio
## de entrega y el genero entra en el almacen para las plantas de procesado.
func _deliver(n: int, del_jugador: bool, malas := -1) -> int:
	# Las de las maquinas se miran al llegar; las del jugador ya vienen contadas.
	if malas < 0:
		malas = Cfg.tirar_malas(n)
		if malas > 0 and player.position.distance_to(deposit.global_position) < 25.0:
			hud.toast("%d podridas tiradas al descargar" % malas, 1.6)
	n -= malas
	delivered += n
	if malas > 0 and not del_jugador:
		_abono(malas)
	var pay := int(round(n * Cfg.COIN_PER_CROP * float(Cfg.cultivo()["pago"]) * Seeds.pay_mult() * Metas.mult_pago() * (2.0 if _boost_t > 0.0 else 1.0)))
	money += pay
	if not _probe:
		Metas.sumar("entregar", n, player.tool_level)
		Metas.sumar("ganar", pay, player.tool_level)
		if Metas.sumar_semana(n):
			_semana_cobrada()
	var sobra: int = farm.add_stock(n)
	deposit.receive(n)
	if not del_jugador:
		hud.update_money(money)
		if player.position.distance_to(deposit.global_position) < 25.0:
			Sfx.dump(n)
	if sobra > 0 and del_jugador:
		hud.toast("Granero lleno · %d a granel sin procesar" % sobra, 2.4)
	return pay


func _refresh_farm() -> void:
	var mq: Array[bool] = []
	for m in farm.maquinas:
		mq.append(m != null)
	hud.update_farm(farm.info(), mq, farm.plantas, money)


## Compra de maquina: en orden, una de cada nivel. Sale de la cochera sola.
func _do_machine(i: int) -> void:
	if not farm.can_buy_machine(i):
		return
	var cost := int(Cfg.MAQUINAS[i]["cost"])
	if money < cost:
		return
	money -= cost
	farm.add_machine(i)
	Sfx.coin()
	hud.toast("%s en la cochera · sale sola al sector libre mas cercano" % Cfg.MAQUINAS[i]["name"], 3.0)
	_refresh_all()
	_refresh_farm()
	_save()


## Compra de planta de procesado: en orden. Se levanta en su parcela del patio.
func _do_planta(i: int) -> void:
	if not farm.can_buy_plant(i):
		return
	var cost := int(Cfg.PLANTAS[i]["cost"])
	if money < cost:
		return
	money -= cost
	farm.add_plant(i)
	Sfx.coin()
	hud.toast("%s construida · +%.1f por pieza procesada" % [Cfg.PLANTAS[i]["name"], Cfg.PLANTAS[i]["extra"]], 3.0)
	_refresh_all()
	_refresh_farm()
	_save()


func _toggle_shop() -> void:
	if hud.seeds_visible():
		hud.set_seeds(false)
	if hud.options_visible():
		hud.set_options(false)
	hud.set_shop(not hud.shop_visible(), money, player.tool_level)


func _do_buy(level: int) -> void:
	if level != player.tool_level + 1:
		return
	var cost := int(Cfg.TOOLS[level]["cost"])
	if money < cost:
		return
	money -= cost
	player.set_tool(level)
	_rebuild_cone()
	Sfx.coin()
	hud.update_tool(Cfg.TOOLS[level]["name"])
	hud.toast("%s en mano · carga %d" % [Cfg.TOOLS[level]["name"], player.capacity()], 2.6)
	hud.set_shop(true, money, player.tool_level)
	_refresh_all()
	# Igual que ramas y mangos: la compra se guarda en el acto.
	_save()


# --------------------------------------------------------------------- senales ---

## Rama de mejora: solo sobre la herramienta en uso, una vez por herramienta.
func _do_branch(lv: int, b: int) -> void:
	if lv != player.tool_level or Progreso.branch_of(lv) != 0:
		return
	var cost := Progreso.branch_cost(lv)
	if money < cost:
		return
	money -= cost
	Progreso.set_branch(lv, b)
	_cone_level = -1
	_rebuild_cone()
	Sfx.coin()
	hud.toast("%s en %s" % [Progreso.BRANCHES[b - 1]["name"], Cfg.TOOLS[lv]["name"]], 2.6)
	hud.set_shop(true, money, player.tool_level)
	_refresh_all()
	_save()


## Skin del mango: se compra con monedas o se desbloquea con la coleccion.
func _do_skin(i: int) -> void:
	if Progreso.skin == i:
		return
	if not Progreso.owns(i):
		var cost := int(Progreso.SKINS[i]["cost"])
		if cost <= 0 or money < cost:
			return
		money -= cost
		Progreso.unlock_skin(i)
		Sfx.coin()
	Progreso.use_skin(i)
	player.tool_view.refresh_skin()
	hud.toast("Mango %s" % Progreso.SKINS[i]["name"], 2.0)
	hud.set_shop(true, money, player.tool_level)
	_refresh_all()
	_save()


## Personaje: pelaje, cara y pelo son libres; la ropa y los sombreros se
## compran una vez y luego se ponen y quitan gratis.
func _do_ropa(kind: String, i: int) -> void:
	if not Progreso.owns_ropa(kind, i):
		var cost := Progreso.coste(kind, i)
		if money < cost:
			return
		money -= cost
		Progreso.unlock_ropa(kind, i)
		Sfx.coin()
	else:
		Sfx.click()
	Progreso.set_ropa(kind, i)
	player.tool_view.refresh_skin()
	hud.set_shop(true, money, player.tool_level)
	_refresh_all()
	_save()


func _on_picked(n: int, _where: Vector3) -> void:
	hud.flash_reticle()
	# Un pop por ventana de 75 ms: a 26 zanahorias/s sonaba a ametralladora.
	if _pop_cd <= 0.0:
		Sfx.pop(n, _is_vacuum())
		_pop_cd = 0.075
	Seeds.drop(n)
	# Entre lo recogido, alguna pieza sale mala: se queda en la carga y se tira
	# al vaciar. Avisa con un chapoteo, sin llenar la pantalla de carteles.
	var malas := Cfg.tirar_malas(n)
	if malas > 0:
		_abono(malas)
		_malas_carga += malas
		Sfx.mala()
		if _mala_cd <= 0.0:
			_mala_cd = 2.5
			hud.toast("¡Una %s podrida! Se tira al vaciar" % String(Cfg.cultivo()["nombre"]).to_lower(), 1.8)
	# Combo: cada hito de 25 seguidas paga una propina que crece con el combo.
	var antes := _combo
	_combo += n
	_combo_t = 0.0
	var bono := 0
	if _combo / COMBO_HITO > antes / COMBO_HITO:
		bono = Metas.propina(_combo)
		money += bono
		hud.update_money(money)
		Sfx.coin()
	hud.update_combo(_combo, bono)
	if not _probe:
		_metas_cosecha(n, antes)


## Aspirador de huerta y Recolector LSD-9 aspiran; el resto se usa a mano.
## Cambia todo el caracter del sonido de recogida.
func _is_vacuum() -> bool:
	return player.tool_level >= 4


func _on_load_changed(now: int, cap: int) -> void:
	hud.update_load(now, cap)


func _on_sector_progress(s: int, harvested: int) -> void:
	if s == current_sector:
		hud.update_sector(Cfg.sector_name(s), harvested, Cfg.CROPS_PER_SECTOR)


## Anillo de onda al completar un sector. Solo ocurre una vez por sector, asi
## que crear el nodo aqui no entra en la ruta caliente.
func _spawn_ring(center: Vector3) -> void:
	var m := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.92
	tor.outer_radius = 1.0
	# Un aro plano visto desde arriba: con los valores de serie (64 x 32) eran
	# 4 096 triangulos para una cinta de 8 cm de grosor.
	tor.rings = 24
	tor.ring_segments = 5
	m.mesh = tor
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.96, 0.88, 0.70, 0.55)
	m.material_override = mat
	m.scale = Vector3.ONE * 0.5
	add_child(m)
	m.global_position = center + Vector3(0, 0.05, 0)
	_rings.append({ "node": m, "mat": mat, "t": 0.0 })


func _tick_rings(dt: float) -> void:
	var i := _rings.size() - 1
	while i >= 0:
		var r: Dictionary = _rings[i]
		r["t"] = float(r["t"]) + dt
		var u := float(r["t"]) / 1.0
		var n: MeshInstance3D = r["node"]
		if u >= 1.0:
			n.queue_free()
			_rings.remove_at(i)
		else:
			var ease_out := 1.0 - (1.0 - u) * (1.0 - u)
			n.scale = Vector3.ONE * lerpf(0.5, 11.0, ease_out)
			var mat: StandardMaterial3D = r["mat"]
			mat.albedo_color.a = 0.55 * (1.0 - u) * (1.0 - u)
		i -= 1


func _on_sector_completed(s: int) -> void:
	_spawn_ring(Cfg.sector_center(s))
	field.set_state(s, 2)
	var pay := int(round(Cfg.sector_reward(s) * Seeds.pay_mult()))
	money += pay
	Sfx.fanfare()
	coins.global_position = Cfg.sector_center(s) + Vector3(0, 0.6, 0)
	coins.restart()
	coins.emitting = true

	var opened: Array[String] = []
	for nb in Cfg.neighbours(s):
		if field.sector_state[nb] == 0:
			field.set_state(nb, 1)
			opened.append(Cfg.sector_name(nb))
	if opened.is_empty():
		hud.toast("Sector %s listo · +%d monedas"
			% [Cfg.sector_name(s), pay], 5.0)
	else:
		hud.toast("Sector %s listo · +%d · nuevo: %s"
			% [Cfg.sector_name(s), pay, ", ".join(opened)], 5.5)
	_save()
	_refresh_all()


# -------------------------------------------------------------------- por cuadro ---

func _refresh_all() -> void:
	hud.update_money(money)
	if ruleta:
		hud.set_ruleta(ruleta.disponible())
	hud.update_field(field.field_percent())
	hud.update_tool(Cfg.TOOLS[player.tool_level]["name"])
	hud.update_load(player.load_now, player.capacity())
	_pick_current_sector()


## Sector de trabajo: el que pisas si esta asignado; si no, el asignado mas
## cercano, para que el panel nunca se quede en blanco.
func _pick_current_sector() -> void:
	var here := Cfg.sector_at(player.position)
	if here >= 0 and field.sector_state[here] == 1:
		current_sector = here
	else:
		var best := -1
		var bd := INF
		for s in Cfg.SECTORS:
			if field.sector_state[s] != 1:
				continue
			var d := Cfg.sector_center(s).distance_squared_to(player.position)
			if d < bd:
				bd = d
				best = s
		current_sector = best
	if current_sector >= 0:
		# Siguiente: el primer vecino abierto que aun no esta al 100 %.
		var next := ""
		for nb in Cfg.neighbours(current_sector):
			if field.sector_state[nb] == 1 and field.harvested_in(nb) < Cfg.CROPS_PER_SECTOR:
				next = Cfg.sector_name(nb)
				break
		hud.update_sector(Cfg.sector_name(current_sector),
			field.harvested_in(current_sector), Cfg.CROPS_PER_SECTOR, next)
	else:
		hud.update_sector("Campo completo", Cfg.CROPS_PER_SECTOR, Cfg.CROPS_PER_SECTOR)


## El sol avanza por el cielo. Se vuelca solo cuando la hora ha corrido lo
## bastante como para que se note: aplicar() toca cuatro colores y la rotacion
## de la luz, y hacerlo por fotograma es trabajo tirado -- a 24 min de dia, un
## centesimo de hora son 0,6 s de reloj.
const PASO_HORA := 0.01

func _mover_sol(dt: float) -> void:
	if not hora_corre:
		return
	var largo := (SolScript.HORA_OCASO - SolScript.HORA_ALBA) / (Cfg.MINUTOS_POR_DIA * 60.0)
	hora += dt * largo
	if hora >= SolScript.HORA_OCASO:
		# No anochece: la finca se trabaja de dia y el dia vuelve a empezar.
		hora = SolScript.HORA_ALBA
	if absf(hora - _hora_puesta) >= PASO_HORA:
		_hora_puesta = hora
		SolScript.aplicar(hora, sun, env, cielo_mat, clima)


func _process(dt: float) -> void:
	played += dt
	_mover_sol(dt)
	_pop_cd = maxf(_pop_cd - dt, 0.0)
	_mala_cd = maxf(_mala_cd - dt, 0.0)

	# Entrada tactil -> jugador.
	player.input_move = hud.move_vec
	player.running = hud.move_run
	player.input_look += hud.consume_look()
	player.menu_open = hud.shop_visible() or hud.seeds_visible() or hud.options_visible() or ruleta.visible

	if _combo > 0:
		_combo_t += dt
		if _combo_t > COMBO_VENTANA:
			_combo = 0
			hud.update_combo(0)
	if _boost_t > 0.0:
		_boost_t = maxf(_boost_t - dt, 0.0)
		hud.update_boost(_boost_t)
	if not _probe:
		Metas.tick(dt)
		clima.poner(Metas.evento)
		_presti_t = maxf(_presti_t - dt, 0.0)
		_metas_t -= dt
		if _metas_t <= 0.0:
			_metas_t = 0.4
			_refresh_metas()

	_cull_t -= dt
	if _cull_t <= 0.0:
		_cull_t = 0.3
		field.cull(player.position, Quality.cull_dist(), Quality.lod_dist(),
			Quality.sombra_dist())
	deposit.tick(dt, player.position)
	farm.tick(dt)
	_tick_rings(dt)
	_farm_ui_t -= dt
	if _farm_ui_t <= 0.0:
		_farm_ui_t = 0.25
		if hud.farm_visible():
			_refresh_farm()

	# Huella del cono a los pies, girada con la camara.
	var fwd := -player.cam.global_transform.basis.z
	# Por encima de la cresta del caballon (0.115) y siguiendo el relieve: con
	# profundidad activa, a ras de suelo lo enterraban los surcos y las cuestas.
	cone_mi.global_position = Vector3(player.position.x,
		Terreno.altura(player.position.x, player.position.z) + CONO_ALTO,
		player.position.z)
	cone_mi.rotation.y = atan2(-fwd.x, -fwd.z)
	cone_mi.visible = player.conduce == null and (Settings.zona == 2 or (Settings.zona == 1 and player.harvesting()))

	var using := player.harvesting()
	raid.tick(dt, player.position, using and not player.menu_open)
	var active := using and player.load_now < player.capacity()
	Sfx.suction(1.0 if active else 0.0, _is_vacuum())
	puff.emitting = active
	if active:
		var reach: float = Progreso.stat(player.tool_level, "range") * 0.55
		puff.global_position = player.position + Vector3(fwd.x, 0, fwd.z).normalized() * reach + Vector3(0, 0.06, 0)

	_tick_mouse()
	hud.set_can_dump(deposit.near(player.position), true, player.load_now)
	hud.update_field(field.field_percent())
	_pick_current_sector()

	if Input.is_action_just_pressed("vaciar"): _do_dump()
	if Input.is_action_just_pressed("subir"): _do_subir()
	_actualiza_subir()
	if Input.is_action_just_pressed("plantar_deposito"): _do_plant()
	if Input.is_action_just_pressed("tienda"): _toggle_shop()
	if Input.is_action_just_pressed("calidad"): Quality.cycle()
	if Input.is_action_just_pressed("vista"): _toggle_vista()

	_save_t += dt
	if _save_t >= SAVE_EVERY:
		_save_t = 0.0
		_save()


# --------------------------------------------------------------- raton ---

## Raton capturado = mirar como en cualquier juego de PC. Se suelta al abrir un
## menu (para poder pulsar sus botones) y vuelve solo al cerrarlo si estaba
## capturado antes. Al perder el foco se suelta y no vuelve hasta otro clic.
var _resume_capture := false
var _focused := true


func _mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _tick_mouse() -> void:
	if _shots or _probe or DisplayServer.get_name() == "headless":
		return
	var menu := player.menu_open
	if hud.touch_mode or not _focused:
		if _mouse_captured():
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_resume_capture = false
	elif menu and _mouse_captured():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_resume_capture = true
	elif not menu and _resume_capture:
		_resume_capture = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.set_click_hint(not hud.touch_mode and not menu and not _mouse_captured())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if field != null:
			_save()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _unhandled_input(ev: InputEvent) -> void:
	# Clic sobre el campo con el raton suelto: lo captura. Ese clic no recoge
	# (Player.harvesting mira el boton solo con el raton ya capturado y el
	# boton se sigue manteniendo, asi que en la practica recoge al instante).
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT 			and ev.device != InputEvent.DEVICE_ID_EMULATION and not hud.touch_mode 			and not player.menu_open and not _mouse_captured():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("pausa") or ev.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


## Atras, Escape, B y Start: cierra lo que esta abierto; con todo cerrado abre
## ajustes. Nunca cierra la app de golpe, que perderia el progreso sin aviso.
func _back() -> void:
	if hud.shop_visible():
		_toggle_shop()
	elif hud.seeds_visible():
		_toggle_seeds()
	else:
		_toggle_options()


# ------------------------------------------------------------------- verificacion ---

## Rutina automatica de comprobacion. Es el equivalente de window.cosechaDebug:
## dirige el juego sin dedos y escupe numeros medidos, no estimados.
func _run_probe() -> void:
	var probe: Node = (load("res://src/Probe.gd") as GDScript).new()
	probe.name = "Probe"
	add_child(probe)
	probe.run(self)


# --------------------------------------------------------------------- ruleta ---

func _abrir_ruleta() -> void:
	if hud.shop_visible():
		hud.set_shop(false, money, player.tool_level)
	if hud.seeds_visible():
		hud.set_seeds(false)
	if hud.options_visible():
		hud.set_options(false)
	player.holding = false
	ruleta.abrir()


func _on_premio(i: int) -> void:
	var p: Dictionary = Progreso.PREMIOS[i]
	var n := int(p["n"])
	match String(p["kind"]):
		"coins":
			var got := int(round(n * Progreso.racha_mult()))
			money += got
			Sfx.coin()
		"seeds":
			Seeds.drop(n)
			Sfx.seeds()
		"boost":
			_boost_t += float(n)
			hud.update_boost(_boost_t)
			Sfx.fanfare()
		"ropa":
			var r := Progreso.ropa_sorpresa()
			if r.is_empty():
				money += 300
				hud.toast("Ya lo tienes todo: 300 monedas en su lugar", 2.6)
			else:
				Progreso.unlock_ropa(r[0], r[1])
				Progreso.set_ropa(r[0], r[1])
				player.tool_view.refresh_skin()
				var lista: Array = Progreso.catalogo(r[0])
				hud.toast("%s nuevo: %s · ya lo llevas puesto" % [Progreso.TIPO_NOMBRE[r[0]], lista[r[1]]["name"]], 3.0)
			Sfx.fanfare()
		"respin":
			Progreso.tirada_extra = true
			Sfx.coin()
	_refresh_all()
	_save()


# ------------------------------------------------------------------ metas ---

func _valor_pieza() -> float:
	return Cfg.COIN_PER_CROP * float(Cfg.cultivo()["pago"]) * Seeds.pay_mult() * Metas.mult_pago()


## Las malas tiradas suman abono; con plaga de moscas ademas se pagan.
func _abono(n: int) -> void:
	var b := Metas.tirada_mala(n, _valor_pieza())
	if b > 0:
		money += b
		hud.update_money(money)


## Lo que pasa al recoger: doradas, encargos y racha.
func _metas_cosecha(n: int, combo_antes: int) -> void:
	var nivel := player.tool_level
	Metas.sumar("cosechar", n, nivel)
	Metas.maximo("racha", _combo, nivel)
	var t0 := Metas.tramo(combo_antes)
	var t1 := Metas.tramo(_combo)
	if t1 > t0:
		hud.toast("Racha en tramo %d · las propinas valen %d %% mas" % [t1, int(50 * t1)], 2.0)


## Una dorada de verdad, de las que se ven brillar en el surco.
func _on_dorada(_pos: Vector3) -> void:
	if _probe:
		return
	Metas.dorada_total += 1
	var premio := int(round(40.0 * _valor_pieza()))
	money += premio
	hud.update_money(money)
	Sfx.coin()
	Sfx.seeds()
	hud.toast("¡%s DORADA! +%d monedas" % [String(Cfg.cultivo()["nombre"]).to_upper(), premio], 2.6)


func _on_encargo(txt: String, premio: int) -> void:
	if _probe:
		return
	money += premio
	hud.update_money(money)
	Sfx.coin()
	hud.toast("Encargo cumplido: %s · +%d monedas" % [txt, premio], 3.0)


func _on_evento(txt: String, activo: bool) -> void:
	if _probe:
		return
	hud.toast(txt if activo else "Se acabo: %s" % txt.split(":")[0], 3.5)
	if activo:
		Sfx.seeds()


func _on_album(txt: String, premio: int) -> void:
	if _probe:
		return
	hud.toast("%s%s" % [txt, " · +%d monedas" % premio if premio > 0 else ""], 4.0)


func _revisar_album() -> void:
	if _probe or hud == null:
		return
	var premio := Metas.revisar_album(Seeds.found, Seeds.VARIEDADES)
	if premio > 0:
		money += premio
		hud.update_money(money)
		Sfx.coin()


func _semana_cobrada() -> void:
	var monedas := Metas.sem_meta * 3
	money += monedas
	# Una semilla rara del album: la primera que falte entre las raras.
	var idx := -1
	for i in Seeds.VARIEDADES.size():
		if int(Seeds.VARIEDADES[i]["rarity"]) >= 2 and Seeds.found[i] == 0:
			idx = i
			break
	if idx < 0:
		idx = 4
	Seeds.found[idx] += 1
	Seeds.changed.emit()
	hud.update_money(money)
	Sfx.coin()
	hud.toast("Reto semanal cumplido · +%d monedas y semilla %s" % [monedas, Seeds.nombre(idx)], 5.0)


## Lo que pasa al abrir la partida: premio del dia, reto de la semana y lo
## que cosecharon las maquinas mientras estabas fuera.
func _metas_inicio() -> void:
	var nivel := player.tool_level
	Metas.asegurar_encargos(nivel)
	Metas.preparar_semana(nivel)
	_revisar_album()
	var away := Metas.ausencia()
	if away >= 120.0:
		# Nunca mas de lo que hay en pie: las maquinas son rapidas y sin tope
		# vaciarian el campo entero varias veces en dos horas.
		var en_pie := 0
		for s in Cfg.SECTORS:
			en_pie += field.alive_count[s]
		var coins := int(minf(_ritmo_ausente() * away, float(en_pie) * _valor_pieza()))
		if coins > 0:
			money += coins
			hud.toast("Mientras no estabas (%d min) las maquinas ganaron +%d monedas" % [int(away / 60.0), coins], 6.0)
	var dia: Dictionary = Metas.reclamar_diario(nivel)
	if not dia.is_empty():
		money += int(dia["monedas"])
		hud.toast("Dia %d seguido · +%d monedas" % [dia["racha"], dia["monedas"]], 5.0)
	hud.update_money(money)
	_refresh_metas()


## Monedas por segundo de las maquinas a medias de su trabajo: la mitad del
## ritmo teorico, porque en la realidad hacen viajes y esperas.
func _ritmo_ausente() -> float:
	var piezas := 0.0
	for i in farm.maquinas.size():
		if farm.maquinas[i] != null:
			piezas += Cfg.maq_ritmo(i)
	return piezas * 0.5 * _valor_pieza()


func _refresh_metas() -> void:
	var sig_txt := ""
	var sig_f := 0.0
	var mejor := INF
	var nivel := player.tool_level
	var cands: Array = []
	if nivel + 1 < Cfg.TOOLS.size():
		cands.append([String(Cfg.TOOLS[nivel + 1]["name"]), float(Cfg.TOOLS[nivel + 1]["cost"])])
	for i in Cfg.MAQUINAS.size():
		if farm.can_buy_machine(i):
			cands.append([String(Cfg.MAQUINAS[i]["name"]), float(Cfg.MAQUINAS[i]["cost"])])
	for i in Cfg.PLANTAS.size():
		if farm.can_buy_plant(i):
			cands.append([String(Cfg.PLANTAS[i]["name"]), float(Cfg.PLANTAS[i]["cost"])])
	for c in cands:
		if c[1] < mejor:
			mejor = c[1]
			var falta := maxf(c[1] - money, 0.0)
			sig_txt = "Siguiente: %s · %s" % [c[0], "¡ya puedes!" if falta <= 0.0 else "faltan %s" % Cfg.fmt_num(int(falta))]
			sig_f = clampf(money / c[1], 0.0, 1.0)
	var enc: Array = []
	for e in Metas.encargos:
		enc.append(["%s · %d/%d" % [e["txt"], e["prog"], e["meta"]], float(e["prog"]) / maxf(float(e["meta"]), 1.0)])
	var sem := ["", 0.0]
	if Metas.sem_meta > 0:
		sem = ["Reto semanal: entrega %s · %s" % [Cfg.fmt_num(Metas.sem_meta), "cumplido" if Metas.sem_cobrada else "%s/%s" % [Cfg.fmt_num(Metas.sem_prog), Cfg.fmt_num(Metas.sem_meta)]],
			float(Metas.sem_prog) / float(Metas.sem_meta)]
	var ev := ""
	if Metas.evento != "":
		ev = "%s · %d s" % [Metas.EVENTOS[Metas.evento]["corto"], int(Metas.evento_t)]
	var pre := ["", false]
	if Metas.puede_prestigio(delivered):
		pre = ["Nueva cosecha  x%.2f" % (1.0 + Metas.PRESTIGIO_BONO * (Metas.prestigio + 1)), true]
	elif delivered >= Metas.umbral_prestigio() / 2:
		pre = ["Nueva cosecha: %s/%s" % [Cfg.fmt_num(delivered), Cfg.fmt_num(Metas.umbral_prestigio())], false]
	hud.update_metas({ "sig": [sig_txt, sig_f], "enc": enc, "sem": sem, "ev": ev, "pre": pre })


## Reinicia la granja a cambio de un multiplicador eterno. Pide pulsar dos
## veces: un toque sin querer no puede borrar una partida.
func _do_prestigio() -> void:
	if not Metas.puede_prestigio(delivered):
		return
	if _presti_t <= 0.0:
		_presti_t = 6.0
		hud.toast("Pulsa otra vez para empezar la Nueva cosecha: reinicias la granja y cobras x%.2f para siempre" % (1.0 + Metas.PRESTIGIO_BONO * (Metas.prestigio + 1)), 6.0)
		return
	_presti_t = 0.0
	Metas.hacer_prestigio()
	field.replantar()
	_new_game(true)
	Metas.asegurar_encargos(0)
	Sfx.seeds()
	hud.toast("Nueva cosecha %d · todo se paga x%.2f" % [Metas.prestigio, Metas.mult_pago()], 6.0)
	_refresh_all()
	_refresh_metas()
	_save()


## Primera o tercera persona. Se guarda en Ajustes, no en la partida.
func _toggle_vista() -> void:
	if player.conduce != null:
		# Al volante: cabina o exterior, sin tocar lo que el jugador tiene a pie.
		player.set_tercera(not player.tercera)
		hud.toast("Vista exterior" if player.tercera else "Vista desde la cabina", 1.6)
		return
	player.set_tercera(not player.tercera)
	Settings.tercera = player.tercera
	Settings.apply()
	hud.toast("Vista en tercera persona" if player.tercera else "Vista en primera persona", 1.6)


# ------------------------------------------------------------------ animales ---

## Moscas alrededor de la pila del granero (y del jugador si lleva carga) y
## gallinas en el patio. Cada una con su cerebro (Mosca.gd, Gallina.gd).
func _build_animales() -> void:
	# Huellas de todo lo macizo ya construido: los bichos no tienen navegacion,
	# asi que rodean usando los mismos colisionadores que paran al jugador.
	_estorbos = Build.estorbos(self)
	var estorbos := _estorbos
	var pila := Cfg.GRANERO_POS + Vector3(0, 0, -2.7)
	for i in 5:
		var m: Node3D = MoscaScript.new()
		m.casa = pila
		m.jugador = player
		m.estorbos = estorbos
		m.zumbido = ambiente.zumbido
		add_child(m)
	var colores := [Color(0.96, 0.95, 0.92), Color(0.62, 0.36, 0.18), Color(0.86, 0.62, 0.34),
		Color(0.20, 0.18, 0.18), Color(0.96, 0.95, 0.92)]
	var gallinas: Array = []
	for i in colores.size():
		var g: Node3D = GallinaScript.new()
		g.casa = Cfg.GRANERO_POS + Vector3(7.0, 0, 6.0)
		g.radio = 4.0
		g.jugador = player
		g.estorbos = estorbos
		g.color = colores[i]
		add_child(g)
		gallinas.append(g)
	ambiente.gallinas = gallinas


# --------------------------------------------------------------------- cesped ---

## Cesped entre bancales: una franja de pradera en cada linde entre sectores
## (el pasillo de 2,6 m que deja el margen del primer surco) y matas sueltas
## en el fondo de cada surco. Antes era tierra pelada de lado a lado.
func _build_cesped(rng: RandomNumberGenerator, half: float) -> void:
	var libre := 2.0 * (Field.MARGEN - Field.CABALLON_ANCHO * 0.5) - 0.2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in Cfg.GRID + 1:
		var c := -half + k * Cfg.SECTOR_SIZE
		var a := c - libre * 0.5
		var b := c + libre * 0.5
		# Franja en X (a lo largo de Z) y en Z (a lo largo de X), a alturas
		# distintas para que el cruce no parpadee.
		for q: Array in [[Vector3(a, 0.010, -half), Vector3(b, 0.010, -half), Vector3(b, 0.010, half), Vector3(a, 0.010, half)],
				[Vector3(-half, 0.012, a), Vector3(half, 0.012, a), Vector3(half, 0.012, b), Vector3(-half, 0.012, b)]]:
			for v: Vector3 in [q[0], q[2], q[1], q[0], q[3], q[2]]:
				st.add_vertex(v)
	# Verde entre bancales: una franja de pradera en cada surco, de linde a linde.
	var paso0 := (Cfg.SECTOR_SIZE - Field.MARGEN * 2.0) / float(Field.FILAS - 1)
	for s in Cfg.SECTORS:
		var o0 := Cfg.sector_center(s) - Vector3(Cfg.SECTOR_SIZE, 0, Cfg.SECTOR_SIZE) * 0.5
		for f in Field.FILAS - 1:
			var zc := o0.z + Field.fila_z(f) + paso0 * 0.5
			var hw := (paso0 - Field.CABALLON_ANCHO) * 0.5 - 0.02
			var xa := o0.x + libre * 0.5
			var xb := o0.x + Cfg.SECTOR_SIZE - libre * 0.5
			var qa := Vector3(xa, 0.011, zc - hw)
			var qb := Vector3(xb, 0.011, zc - hw)
			var qc := Vector3(xb, 0.011, zc + hw)
			var qd := Vector3(xa, 0.011, zc + hw)
			for v: Vector3 in [qa, qc, qb, qa, qd, qc]:
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Assets.meadow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Cesped"
	add_child(mi)

	# Matas: en las lindes, mas altas; en el fondo del surco, bajas y ralas.
	var paso := (Cfg.SECTOR_SIZE - Field.MARGEN * 2.0) / float(Field.FILAS - 1)
	var n_lindes := (Cfg.GRID + 1) * 2 * 90
	var gmm := MultiMesh.new()
	gmm.transform_format = MultiMesh.TRANSFORM_3D
	gmm.mesh = _grass_mesh()
	gmm.instance_count = n_lindes
	var i := 0
	for k in Cfg.GRID + 1:
		var c := -half + k * Cfg.SECTOR_SIZE
		for j in 90:
			var t := rng.randf_range(-half, half)
			var off := rng.randf_range(-libre * 0.45, libre * 0.45)
			var sc := rng.randf_range(0.55, 1.0)
			var bs := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.2), sc))
			gmm.set_instance_transform(i, Transform3D(bs, Vector3(c + off, 0, t))); i += 1
			sc = rng.randf_range(0.55, 1.0)
			bs = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.2), sc))
			gmm.set_instance_transform(i, Transform3D(bs, Vector3(t, 0, c + off))); i += 1
	var gi := MultiMeshInstance3D.new()
	gi.multimesh = gmm
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.name = "CespedMatas"
	add_child(gi)

	# Las del fondo del surco, una tanda por sector y colgadas del descarte de
	# `Field`: son relleno de pisada, no se leen desde el otro lado del campo.
	var por_sector := (Field.FILAS - 1) * 24
	var matas := Node3D.new()
	matas.name = "MatasSurco"
	add_child(matas)
	for s in Cfg.SECTORS:
		var o := Cfg.sector_center(s) - Vector3(Cfg.SECTOR_SIZE, 0, Cfg.SECTOR_SIZE) * 0.5
		var sm := MultiMesh.new()
		sm.transform_format = MultiMesh.TRANSFORM_3D
		sm.mesh = gmm.mesh
		sm.instance_count = por_sector
		var k := 0
		for f in Field.FILAS - 1:
			var z := Field.fila_z(f) + paso * 0.5
			for j in 24:
				var x := rng.randf_range(1.0, Cfg.SECTOR_SIZE - 1.0)
				var sc := rng.randf_range(0.34, 0.62)
				var bs := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.15), sc))
				sm.set_instance_transform(k, Transform3D(bs, o + Vector3(x, 0.01, z + rng.randf_range(-0.2, 0.2)))); k += 1
		var si := MultiMeshInstance3D.new()
		si.multimesh = sm
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		si.name = "Matas%02d" % s
		si.custom_aabb = AABB(
			Cfg.sector_center(s) - Vector3(Cfg.SECTOR_SIZE * 0.5, 0.1, Cfg.SECTOR_SIZE * 0.5),
			Vector3(Cfg.SECTOR_SIZE, 1.0, Cfg.SECTOR_SIZE))
		matas.add_child(si)
		_matas_sector.append(si)
