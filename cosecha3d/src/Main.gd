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
const START_SECTOR := 2          ## borde sur, centrado: el primer encargo

var field: Field
var player: Player
var deposit: Deposit
var hud: Hud
var sun: DirectionalLight3D
var env: Environment
var cone_mi: MeshInstance3D
var puff: CPUParticles3D
var coins: CPUParticles3D

var money := 0
const RaidScript := preload("res://src/Raid.gd")
var raid: Node3D
var delivered := 0
var played := 0.0
var deposit_placed := false
var current_sector := -1

var _save_t := 0.0
var _rings: Array = []          ## ondas de sector completo en vuelo: {node, mat, t}
var _pop_cd := 0.0
var _cone_level := -1
var _probe := false
var _shots := false


func _ready() -> void:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	_probe = "--probe" in args
	_shots = "--shots" in args
	_build_environment()
	_build_ground()
	_build_scenery()

	field = Field.new()
	field.name = "Campo"
	add_child(field)
	field.build()
	field.sector_progress.connect(_on_sector_progress)
	field.sector_completed.connect(_on_sector_completed)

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

	_build_cone()
	_build_particles()
	_build_ambient()
	add_child((preload("res://src/Fauna.gd") as GDScript).new())
	# Parcela del vecino, junto al borde este de la finca (dentro del alcance del jugador).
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
			Sfx.pop(1)
			hud.toast("Fundido · 1 %s" % Seeds.VARIEDADES[tgt]["name"], 2.0)
			hud.update_seeds(Seeds.total(), Seeds.distintas(), Seeds.found))
	Seeds.changed.connect(func() -> void: hud.update_seeds(Seeds.total(), Seeds.distintas(), Seeds.found))
	Seeds.rare_drop.connect(func(i: int) -> void:
		var v: Dictionary = Seeds.VARIEDADES[i]
		hud.toast("Semilla %s · variedad %s" % [Seeds.RARITIES[v["rarity"]], v["name"]], 2.8))
	hud.quality_cycled.connect(func() -> void:
		Quality.cycle()
		hud.toast("Calidad: %s" % Quality.tier_name(), 1.8))

	Quality.bind(env, sun)
	Quality.tier_changed.connect(func(_t: int, nm: String) -> void:
		hud.toast("Calidad ajustada a %s" % nm, 1.6))

	# La comprobacion parte siempre de una partida nueva: si no, el campo lo
	# dejo la ejecucion anterior y las cifras de cobertura no cuadran.
	if SaveGame.exists() and not _probe:
		_load()
	else:
		_new_game()

	_refresh_all()
	if _probe:
		_run_probe()
	elif _shots:
		var sh: Node = (load("res://src/Shots.gd") as GDScript).new()
		sh.name = "Shots"
		add_child(sh)
		sh.run(self)


# ------------------------------------------------------------------- el mundo ---

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.30, 0.56, 0.90)
	mat.sky_horizon_color = Color(0.76, 0.87, 0.94)
	mat.ground_bottom_color = Color(0.30, 0.26, 0.15)
	mat.ground_horizon_color = Color(0.52, 0.48, 0.30)
	mat.sun_angle_max = 18.0
	mat.sun_curve = 0.12
	mat.energy_multiplier = 1.08
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.46
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.80, 0.86)
	env.fog_density = 0.0055
	env.fog_sky_affect = 0.6
	env.fog_aerial_perspective = 0.4
	# ACES da una curva mas cinematografica que el filmic plano.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 2.4
	# Brillo suave (lo activa Quality en escalon alto): solo florecen las luces.
	env.glow_intensity = 0.55
	env.glow_bloom = 0.12
	env.glow_strength = 1.1
	env.glow_hdr_threshold = 0.95
	env.glow_hdr_scale = 2.0
	# Colores vivos y comodos (no belico): un empujon de saturacion sobre el
	# filmic, que de por si apaga el color. Las texturas y el relieve se mantienen.
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.34
	env.adjustment_contrast = 1.04
	env.adjustment_brightness = 0.99

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation = Cfg.sun_rotation()
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.97, 0.90)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_blend_splits = false
	sun.shadow_blur = 1.3            # sombras de borde suave, no duras de FPS
	sun.light_specular = 0.6
	add_child(sun)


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
	wood.albedo_color = Color(0.40, 0.25, 0.13)
	wood.roughness = 0.88
	wood.normal_enabled = true
	wood.normal_texture = Assets.metal_mat.normal_texture
	wood.normal_scale = 0.4
	Assets.toon(wood)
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
	tmm.instance_count = 46
	for i in 46:
		var a := TAU * i / 46.0 + rng.randf_range(-0.05, 0.05)
		var r := half + rng.randf_range(9.0, 34.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		# Hueco reservado a la parcela del vecino: ningun arbol dentro.
		if p.distance_to(Vector3(half + 9.0, 0, 0)) < 10.0:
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
	Assets.toon(rmat)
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
			var rail := BoxMesh.new()
			var horiz := side < 2
			rail.size = Vector3(rail_len, 0.07, 0.07) if horiz else Vector3(0.07, 0.07, rail_len)
			rail.material = wood
			var mi := MeshInstance3D.new()
			mi.mesh = rail
			var off := -half - 3.0 if side == 0 or side == 2 else half + 3.0
			mi.position = Vector3(0, yy, off) if horiz else Vector3(off, yy, 0)
			add_child(mi)

	_build_scatter(rng, half)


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
	lmm.instance_count = 150
	var petals := [Color(1.0, 0.95, 0.55), Color(0.98, 0.98, 0.98), Color(0.95, 0.62, 0.80), Color(0.80, 0.70, 0.98)]
	for i in 150:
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
	for lobe in 5:
		var c := Vector3(cos(lobe * 1.26) * 0.72, 3.6 + lobe * 0.46, sin(lobe * 1.26) * 0.72)
		var rad := 1.58 - lobe * 0.17
		var rows := 5
		for r in rows:
			var t0 := float(r) / rows * PI
			var t1 := float(r + 1) / rows * PI
			for s in segs:
				var a0 := TAU * s / segs
				var a1 := TAU * (s + 1) / segs
				var updn := (c.y - 3.3 + cos(t0) * rad) / 3.0
				var col := Color(0.11, 0.33, 0.08).lerp(Color(0.40, 0.70, 0.22), clampf(updn, 0.0, 1.0))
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
	# El sector del cono, con el borde mas brillante.
	for i in steps:
		var a0 := -half_a + 2.0 * half_a * i / steps
		var a1 := -half_a + 2.0 * half_a * (i + 1) / steps
		var p0 := Vector3(sin(a0) * reach, 0, -cos(a0) * reach)
		var p1 := Vector3(sin(a1) * reach, 0, -cos(a1) * reach)
		_tri3(st, Vector3.ZERO, p0, p1, Color(1.0, 0.78, 0.30, 0.12))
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
	mat.no_depth_test = true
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
	puff.gravity = Vector3(0, -7.0, 0)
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
	coins.gravity = Vector3(0, -11.0, 0)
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
	var c := Cfg.sector_center(START_SECTOR)
	return c + Vector3(0, 0, Cfg.SECTOR_SIZE * 0.36 + 7.0)


func _place_granero() -> void:
	deposit.position = _granero_pos()
	deposit.visible = true
	deposit_placed = true


func _new_game() -> void:
	money = 0
	Progreso.reset()
	player.tool_view.refresh_skin()
	delivered = 0
	played = 0.0
	field.set_state(START_SECTOR, 1)
	var c := Cfg.sector_center(START_SECTOR)
	player.position = c + Vector3(0, 0.05, Cfg.SECTOR_SIZE * 0.36)
	player.set_tool(0, false)
	_place_granero()
	hud.toast("Sector %s asignado · cepillo de dientes en mano"
		% Cfg.sector_name(START_SECTOR), 6.0)


func _load() -> void:
	var st := SaveGame.load_state()
	if st.is_empty():
		_new_game()
		return
	field.world_seed = st["seed"]
	money = st["money"]
	delivered = st["delivered"]
	played = st["played"]
	var states: PackedByteArray = st["states"]
	for s in mini(states.size(), Cfg.SECTORS):
		field.sector_state[s] = states[s]
	field.apply_mask(st["mask"])
	player.position = st["pos"]
	player.rotation.y = st["yaw"]
	player._yaw = st["yaw"]
	player.set_tool(st["tool"], false)
	player.load_now = mini(st["load"], player.capacity())
	Seeds.from_bytes(st.get("seeds", PackedByteArray()))
	Progreso.reset()
	Progreso.from_bytes(st.get("prog", PackedByteArray()))
	player.tool_view.refresh_skin()
	_cone_level = -1
	_place_granero()
	hud.toast("Partida recuperada · %s monedas · %.1f %% del campo" % [Cfg.fmt_num(money), field.field_percent()], 3.6)


func _save() -> void:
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
	})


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


func _do_dump() -> void:
	if not deposit_placed or not deposit.near(player.position):
		return
	var n := player.dump()
	if n <= 0:
		return
	delivered += n
	var pay := int(round(n * Cfg.COIN_PER_CROP * Seeds.pay_mult()))
	money += pay
	deposit.receive(n)
	Sfx.coin()
	hud.toast("%d zanahorias · +%d monedas · semillero x%.2f" % [n, pay, Seeds.pay_mult()], 2.0)
	_refresh_all()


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


func _on_picked(n: int, _where: Vector3) -> void:
	hud.flash_reticle()
	# Un pop por ventana de 75 ms: a 26 zanahorias/s sonaba a ametralladora.
	if _pop_cd <= 0.0:
		Sfx.pop(n)
		_pop_cd = 0.075
	Seeds.drop(n)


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


func _process(dt: float) -> void:
	played += dt
	_pop_cd = maxf(_pop_cd - dt, 0.0)

	# Entrada tactil -> jugador.
	player.input_move = hud.move_vec
	player.input_look += hud.consume_look()
	player.menu_open = hud.shop_visible() or hud.seeds_visible() or hud.options_visible()

	deposit.tick(dt, player.position)
	_tick_rings(dt)

	# Huella del cono a los pies, girada con la camara.
	var fwd := -player.cam.global_transform.basis.z
	cone_mi.global_position = Vector3(player.position.x, 0.02, player.position.z)
	cone_mi.rotation.y = atan2(-fwd.x, -fwd.z)

	var using := player.holding or (Input.is_action_pressed("recolectar") and not player.menu_open)
	raid.tick(dt, player.position, using and not player.menu_open)
	var active := using and player.load_now < player.capacity()
	Sfx.suction(1.0 if active else 0.0)
	puff.emitting = active
	if active:
		var reach: float = Progreso.stat(player.tool_level, "range") * 0.55
		puff.global_position = player.position + Vector3(fwd.x, 0, fwd.z).normalized() * reach + Vector3(0, 0.06, 0)

	hud.set_can_dump(deposit.near(player.position), true, player.load_now)
	hud.update_field(field.field_percent())
	_pick_current_sector()

	if Input.is_action_just_pressed("vaciar"): _do_dump()
	if Input.is_action_just_pressed("plantar_deposito"): _do_plant()
	if Input.is_action_just_pressed("tienda"): _toggle_shop()
	if Input.is_action_just_pressed("calidad"): Quality.cycle()

	_save_t += dt
	if _save_t >= SAVE_EVERY:
		_save_t = 0.0
		_save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if field != null:
			_save()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _unhandled_input(ev: InputEvent) -> void:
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
