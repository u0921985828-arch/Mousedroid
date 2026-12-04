extends Node
const SolScript := preload("res://src/Sol.gd")
const RaidScript := preload("res://src/Raid.gd")
## Comprobacion automatica. Se arranca con --probe.
##
## Equivale a window.cosechaDebug de la version HTML: dirige el juego sin
## dedos y mide. Nada de este informe es estimado; todo sale de ejecutar el
## mismo codigo que corre en el movil.

var m: Node3D
var fails := 0
var checks := 0


func run(main: Node3D) -> void:
	m = main
	# Hora congelada: el rendimiento se mide siempre con la misma luz.
	m.hora_corre = false
	Cfg.sin_malas = true
	_go()


func _ok(name_: String, cond: bool, detail := "") -> void:
	checks += 1
	if not cond:
		fails += 1
	print("  %s %s%s" % ["[ok]  " if cond else "[FALLO]", name_, ("   " + detail) if detail != "" else ""])


func _num(name_: String, value: String) -> void:
	print("  [dato] %-42s %s" % [name_, value])


func _go() -> void:
	# Deja correr unos cuadros antes de medir: las cifras de render son
	# "del ultimo cuadro dibujado", y en _ready no se ha dibujado ninguno.
	for i in 12:
		await get_tree().process_frame
	print("\n================ COSECHA 3D · comprobacion ================")
	_estructura()
	_determinismo()
	_rejilla()
	_coste_consulta()
	await _recoleccion()
	_guardado()
	_progreso()
	_granja()
	_render()
	await _controles()
	await _rendimiento()
	print("----------------------------------------------------------")
	print("  %d comprobaciones, %d fallos" % [checks, fails])
	print("==========================================================\n")
	await get_tree().process_frame
	m.get_tree().quit(1 if fails > 0 else 0)


# ----------------------------------------------------------------- estructura ---

func _estructura() -> void:
	print("\n-- estructura del campo")
	var f: Field = m.field
	_ok("sectores = GRID^2", Cfg.SECTORS == Cfg.GRID * Cfg.GRID, "%d" % Cfg.SECTORS)
	_ok("cultivos = sectores x 10 surcos x 14", Cfg.CROPS_TOTAL == Cfg.SECTORS * 140, "%d" % Cfg.CROPS_TOTAL)
	_ok("un MultiMesh por sector", f.mm.size() == Cfg.SECTORS, "%d" % f.mm.size())
	var alive := 0
	for s in Cfg.SECTORS:
		alive += f.alive_count[s]
	_ok("todos en pie al empezar", alive == Cfg.CROPS_TOTAL, "%d" % alive)
	# Cada cultivo dentro de su sector: si esto falla, la rejilla miente.
	var mal := 0
	for id in Cfg.CROPS_TOTAL:
		if Cfg.sector_at(f.crop_pos[id]) != id / Cfg.CROPS_PER_SECTOR:
			mal += 1
	_ok("cada cultivo en su sector", mal == 0, "%d fuera" % mal)
	# Recompensas dentro del rango declarado.
	var lo := 9999; var hi := 0
	for s in Cfg.SECTORS:
		var r := Cfg.sector_reward(s)
		lo = mini(lo, r); hi = maxi(hi, r)
	_ok("recompensa dentro del rango", lo >= Cfg.SECTOR_REWARD_MIN and hi <= Cfg.SECTOR_REWARD_MAX, "%d..%d" % [lo, hi])
	_num("dibujados del campo (MultiMesh)", "%d sectores + 1 marcos + 36 huecos" % f.mm.size())


func _determinismo() -> void:
	print("\n-- determinismo por semilla (es lo que permite el guardado corto)")
	var f: Field = m.field
	var a := f.crop_pos.duplicate()
	var g := Field.new()
	g.world_seed = f.world_seed
	m.add_child(g)
	g.build()
	var diff := 0.0
	for id in Cfg.CROPS_TOTAL:
		diff = maxf(diff, a[id].distance_to(g.crop_pos[id]))
	_ok("misma semilla, mismo campo", diff == 0.0, "desvio max %.9f m" % diff)
	g.queue_free()


# -------------------------------------------------------------------- rejilla ---

## La rejilla espacial tiene que dar exactamente lo mismo que recorrer los
## 3600 cultivos. Si difiere, el jugador vera zanahorias que no se recogen.
func _rejilla() -> void:
	print("\n-- rejilla espacial frente a fuerza bruta")
	var f: Field = m.field
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var peor := 0
	var pruebas := 240
	for i in pruebas:
		var t: Dictionary = Cfg.TOOLS[rng.randi_range(0, 5)]
		var reach := float(t["range"])
		var cone := float(t["cone"])
		var origin := Vector3(rng.randf_range(-60, 60), Cfg.EYE_HEIGHT, rng.randf_range(-60, 60))
		var ang := rng.randf() * TAU
		var fwd := Vector3(sin(ang), 0, -cos(ang))
		var fast := f.query_cone(origin, fwd, reach, cone, 99999)
		var slow := _fuerza_bruta(f, origin, fwd, reach, cone)
		if fast.size() != slow.size():
			peor += 1
			continue
		var sa := Array(fast); sa.sort()
		var sb := Array(slow); sb.sort()
		if sa != sb:
			peor += 1
	_ok("240 conos al azar coinciden", peor == 0, "%d discrepancias" % peor)


func _fuerza_bruta(f: Field, origin: Vector3, fwd: Vector3, reach: float, cone_deg: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var cos_lim := cos(deg_to_rad(cone_deg))
	var close := reach * Cfg.CLOSE_CLEAN
	var ff := Vector3(fwd.x, 0, fwd.z).normalized()
	for id in Cfg.CROPS_TOTAL:
		if f.crop_alive[id] == 0:
			continue
		var d := f.crop_pos[id] - origin
		d.y = 0.0
		var l := d.length()
		if l > reach:
			continue
		if l > close and (l < 0.0001 or ff.dot(d / l) < cos_lim):
			continue
		out.append(id)
	return out


## Coste de la consulta. El punto 3 de la auditoria decia 16 recorridos de
## 3600 cultivos por fotograma; aqui se mide lo que cuesta de verdad una.
func _coste_consulta() -> void:
	print("\n-- coste de la consulta del cono")
	var f: Field = m.field
	var t: Dictionary = Cfg.TOOLS[5]              # el alcance mayor, el peor caso
	var centre := Cfg.sector_center(m.current_sector)
	var fwd := Vector3(0, 0, -1)
	var n := 4000

	var t0 := Time.get_ticks_usec()
	for i in n:
		f.query_cone(centre, fwd, float(t["range"]), float(t["cone"]), 99999)
	var t1 := Time.get_ticks_usec()
	var per_fast := float(t1 - t0) / n

	var t2 := Time.get_ticks_usec()
	for i in 40:
		_fuerza_bruta(f, centre, fwd, float(t["range"]), float(t["cone"]))
	var t3 := Time.get_ticks_usec()
	var per_slow := float(t3 - t2) / 40.0

	_num("rejilla espacial", "%.1f us por consulta" % per_fast)
	_num("recorrer los 3600", "%.1f us por consulta" % per_slow)
	_num("mejora", "x%.1f" % (per_slow / maxf(per_fast, 0.001)))
	_ok("la rejilla gana a la fuerza bruta", per_fast < per_slow)


# ----------------------------------------------------------------- recoleccion ---

## Barre el sector asignado con cada herramienta y mide los segundos de
## simulacion que tarda en dejarlo al 100 %. Usa el mismo _harvest que el
## movil, con dt fijo, asi que el numero no depende de los fps de aqui.
func _recoleccion() -> void:
	print("\n-- recoleccion: segundos de juego por sector completo")
	var f: Field = m.field
	var p: Player = m.player
	var s: int = m.current_sector
	var base_mask := f.alive_mask()
	var base_states := f.sector_state.duplicate()
	print("  %-24s %7s %7s %7s %7s" % ["herramienta", "seg", "pasos", "vaciados", "metros"])

	for lv in Cfg.TOOLS.size():
		# Restaurar la mascara no basta: al dejar el sector a cero salta
		# sector_completed y el sector queda en estado 2, que query_cone
		# descarta. Hay que devolver tambien los estados.
		f.apply_mask(base_mask)
		for k in Cfg.SECTORS:
			f.sector_state[k] = base_states[k]
		f.set_state(s, 1)
		p.set_tool(lv, false)
		p.load_now = 0
		p.holding = true
		p.position = Cfg.sector_center(s)
		p.cam.rotation.x = -0.42

		var t: Dictionary = Cfg.TOOLS[lv]
		var reach := float(t["range"])
		var dt := 1.0 / 60.0
		var speed: float = Cfg.WALK_SPEED * 0.72
		var secs := 0.0
		var dumps := 0
		var metros := 0.0
		var pasos := 0
		var target := -1

		# Jugador modelo: apunta a la zanahoria mas cercana que quede, anda
		# hacia ella y recoge por el camino. Converge siempre, al contrario
		# que un barrido por pasadas, que deja tiras sin cubrir cuando el
		# ancho de la pasada no cuadra con la apertura del cono.
		while f.alive_count[s] > 0 and pasos < 1_500_000:
			if target < 0 or f.crop_alive[target] == 0:
				target = _mas_cercana(f, s, p.position)
				if target < 0:
					break
			var to: Vector3 = f.crop_pos[target] - p.position
			to.y = 0.0
			var d := to.length()
			if d > 0.001:
				# Encararla: en Godot el frente es -Z.
				p.rotation.y = atan2(-to.x, -to.z)
				p._yaw = p.rotation.y
			# Se acerca solo si no la alcanza; si la alcanza, aspira quieto.
			if d > reach * 0.55:
				var step := speed * dt
				p.position += to.normalized() * step
				metros += step
			p._harvest(dt)
			secs += dt
			pasos += 1
			if p.load_now >= p.capacity():
				# Vaciar cuesta tiempo: ir al deposito plantado en el sector
				# y volver, unos 14 m de ida y vuelta.
				secs += 14.0 / Cfg.WALK_SPEED
				p.load_now = 0
				dumps += 1

		p.holding = false
		print("  %-24s %7.0f %7d %7d %7.0f" % [t["name"], secs, pasos, dumps, metros])
		_ok("%s deja el sector al 100 %%" % t["name"], f.alive_count[s] == 0,
			"%d en pie" % f.alive_count[s])

	# --- restaurar para las pruebas siguientes
	f.apply_mask(base_mask)
	for k in Cfg.SECTORS:
		f.sector_state[k] = base_states[k]
	f.set_state(s, 1)
	p.set_tool(0, false)
	p.load_now = 0

	# --- tope de carga, vaciado y economia
	print("\n-- carga, vaciado y economia")
	p.set_tool(2, false)
	p.load_now = 0
	p.holding = true
	p.position = Cfg.sector_center(s)
	p.cam.rotation.x = -0.42
	var guard2 := 0
	while p.load_now < p.capacity() and guard2 < 400000:
		# Reapunta a lo mas cercano para no quedarse mirando tierra limpia.
		var tg := _mas_cercana(f, s, p.position)
		if tg < 0:
			break
		var to2: Vector3 = f.crop_pos[tg] - p.position
		to2.y = 0.0
		if to2.length() > 0.001:
			p.rotation.y = atan2(-to2.x, -to2.z)
			p._yaw = p.rotation.y
		if to2.length() > float(Cfg.TOOLS[2]["range"]) * 0.55:
			p.position += to2.normalized() * Cfg.WALK_SPEED * 0.72 / 60.0
		p._harvest(1.0 / 60.0)
		guard2 += 1
	p.holding = false
	_ok("la carga se detiene en el tope", p.load_now == p.capacity(),
		"%d / %d" % [p.load_now, p.capacity()])

	# Tercera persona: la camara se va detras, pero se apunta desde la cabeza.
	var carga_tope := p.load_now
	p.load_now = 0
	p.set_tercera(true)
	for k in 40:
		p._camera_bob(1.0 / 30.0, 0.0)
	_ok("tercera: la camara va detras del conejo",
		(p.cam.global_position - (p.global_transform * p._cam_base)).length() > 1.5)
	p.holding = true
	var g3 := 0
	while p.load_now < 5 and g3 < 20000:
		var tg3 := _mas_cercana(f, s, p.position)
		if tg3 < 0:
			break
		var to3: Vector3 = f.crop_pos[tg3] - p.position
		to3.y = 0.0
		if to3.length() > 0.001:
			p.rotation.y = atan2(-to3.x, -to3.z)
			p._yaw = p.rotation.y
		if to3.length() > float(Cfg.TOOLS[2]["range"]) * 0.55:
			p.position += to3.normalized() * Cfg.WALK_SPEED * 0.72 / 60.0
		p._harvest(1.0 / 60.0)
		g3 += 1
	p.holding = false
	_ok("tercera: se sigue recogiendo", p.load_now >= 5, str(p.load_now))
	_ok("tercera: el conejo lleva la herramienta en la mano", p.personaje.get("_herr") != null)
	p.set_tercera(false)
	for k in 40:
		p._camera_bob(1.0 / 30.0, 0.0)
	_ok("primera: la camara vuelve a la cabeza",
		(p.cam.global_position - (p.global_transform * p._cam_base)).length() < 0.2)
	p.load_now = carga_tope

	var before := p.load_now
	var money_before: int = m.money
	m.deposit_placed = true
	m.deposit.position = p.position
	m._do_dump()
	m.acarreo.completar_todo()
	m._place_granero()
	_ok("vaciar deja la carga a cero", p.load_now == 0)
	var pay: int = m.money - money_before
	_ok("pago por zanahoria con el bonus del semillero", before > 0 and absf(pay - before * Cfg.COIN_PER_CROP * Seeds.pay_mult()) <= 1.0,
		"%d entregadas -> %d monedas (%.2f/ud)" % [before, pay, float(pay) / maxf(before, 1)])

	# --- mejoras: hay que volver al nivel 0, que el bloque de arriba lo movio
	print("\n-- mejoras")
	p.set_tool(0, false)
	m.money = 10000
	m._do_buy(1)
	_ok("comprar la siguiente herramienta", p.tool_level == 1, Cfg.TOOLS[1]["name"])
	m._do_buy(5)
	_ok("no se pueden saltar niveles", p.tool_level == 1, "sigue en %d" % p.tool_level)
	var m0: int = m.money
	m.money = 0
	m._do_buy(2)
	_ok("sin dinero no se compra", p.tool_level == 1)
	m.money = m0
	_ok("cada herramienta tiene su carga",
		p.capacity() == int(Cfg.TOOLS[1]["load"]), "%d" % p.capacity())

	# --- cierre de sector
	print("\n-- cierre de sector")
	var nbs := Cfg.neighbours(s)
	for i in Cfg.CROPS_PER_SECTOR:
		f.reap(s * Cfg.CROPS_PER_SECTOR + i)
	_ok("sector a 0 en pie", f.alive_count[s] == 0)
	_ok("marcado como completado", f.sector_state[s] == 2)
	var abiertos := 0
	for nb in nbs:
		if f.sector_state[nb] == 1:
			abiertos += 1
	_ok("vecinos asignados", abiertos == nbs.size(), "%d de %d" % [abiertos, nbs.size()])
	_ok("el campo marca 2,8 %", absf(f.field_percent() - 100.0 / Cfg.SECTORS) < 0.01,
		"%.2f %%" % f.field_percent())
	var sum_cells := 0
	for cell: PackedInt32Array in f.cells[s]:
		sum_cells += cell.size()
	_ok("rejilla vacia tras limpiar el sector", sum_cells == 0, "%d" % sum_cells)
	_ok("visible_instance_count a 0", f.mm[s].visible_instance_count == 0)
	# Partida de 100 por sector: el sector 0 limpio y el 1 a medias.
	var vieja := PackedByteArray(); vieja.resize((Cfg.SECTORS * 100 + 7) / 8); vieja.fill(255)
	for k in 100:
		vieja[k >> 3] &= ~(1 << (k & 7))
	for k in 50:
		var oid := 100 + k
		vieja[oid >> 3] &= ~(1 << (oid & 7))
	var vivo_antes := f.crop_alive.duplicate()
	f.apply_mask(vieja)
	_ok("partida de 100 por sector: se conserva lo recogido", f.alive_count[0] == 0
		and f.alive_count[1] == Cfg.CROPS_PER_SECTOR / 2 and f.alive_count[2] == Cfg.CROPS_PER_SECTOR,
		"%d %d %d" % [f.alive_count[0], f.alive_count[1], f.alive_count[2]])
	f.crop_alive = vivo_antes
	f._refill_from_alive()
	_ok("huecos dibujados = recogidas", f.holes_mm[s].visible_instance_count == Cfg.CROPS_PER_SECTOR,
		"%d" % f.holes_mm[s].visible_instance_count)
	# Recoger dos veces la misma no cuenta dos veces.
	_ok("recoger una muerta no hace nada", not f.reap(s * Cfg.CROPS_PER_SECTOR))


## La mas cercana que quede en pie dentro del sector. Solo para el banco de
## pruebas: el juego no necesita esto.
func _mas_cercana(f: Field, s: int, from: Vector3) -> int:
	var best := -1
	var bd := INF
	for i in Cfg.CROPS_PER_SECTOR:
		var id := s * Cfg.CROPS_PER_SECTOR + i
		if f.crop_alive[id] == 0:
			continue
		var d: float = f.crop_pos[id].distance_squared_to(from)
		if d < bd:
			bd = d
			best = id
	return best


# ----------------------------------------------------------------- progresion ---

func _progreso() -> void:
	print("\n-- progresion")
	Progreso.reset()
	var r0 := Progreso.stat(1, "rate")
	var l0 := Progreso.stat(1, "load")
	var g0 := Progreso.stat(1, "range")
	var c0 := Progreso.stat(1, "cone")
	Progreso.set_branch(1, 1)
	_ok("rama velocidad sube la cadencia", Progreso.stat(1, "rate") > r0)
	Progreso.set_branch(1, 2)
	_ok("rama capacidad sube la carga", Progreso.stat(1, "load") > l0)
	Progreso.set_branch(1, 3)
	_ok("rama alcance sube alcance y cono",
		Progreso.stat(1, "range") > g0 and Progreso.stat(1, "cone") > c0)
	_ok("una herramienta sin rama no cambia", Progreso.stat(0, "rate") == float(Cfg.TOOLS[0]["rate"]))
	_ok("el coste de la rama crece con la herramienta", Progreso.branch_cost(2) > Progreso.branch_cost(0))

	Progreso.set_branch(1, 0)
	Progreso.unlock_skin(2)
	Progreso.use_skin(2)
	Progreso.set_branch(0, 3)
	var buf := Progreso.to_bytes()
	Progreso.reset()
	Progreso.from_bytes(buf)
	_ok("la progresion se relee", Progreso.to_bytes() == buf and Progreso.skin == 2 and Progreso.branch_of(0) == 3)
	_ok("una skin no comprada no cuenta", not Progreso.owns(3))

	m._save()
	var st := SaveGame.load_state()
	_ok("la progresion entra en el guardado", st["prog"] == buf)
	_ok("el semillero sube el cobro hasta +16 %", absf(Seeds.pay_mult() - (1.0 + 0.02 * mini(Seeds.distintas(), 8))) < 0.0001)

	# Ruleta diaria: una tirada por dia, racha por dias seguidos, extra sin racha.
	Progreso.reset()
	var d0 := 20000
	_ok("ruleta: hay tirada el primer dia", Progreso.puede_tirar(d0))
	Progreso.anotar_tirada(d0)
	_ok("ruleta: una sola tirada al dia", not Progreso.puede_tirar(d0) and Progreso.racha == 1)
	Progreso.anotar_tirada(d0 + 1)
	_ok("ruleta: dia seguido sube la racha", Progreso.racha == 2 and Progreso.racha_mult() > 1.0)
	Progreso.tirada_extra = true
	_ok("ruleta: 'Otra' concede tirada el mismo dia", Progreso.puede_tirar(d0 + 1))
	Progreso.anotar_tirada(d0 + 1)
	_ok("ruleta: la extra no cuenta como dia", Progreso.racha == 2 and not Progreso.puede_tirar(d0 + 1))
	Progreso.anotar_tirada(d0 + 4)
	_ok("ruleta: saltarse dias corta la racha", Progreso.racha == 1)
	var rr := RandomNumberGenerator.new(); rr.seed = 99
	var cuenta := PackedInt32Array(); cuenta.resize(Progreso.PREMIOS.size())
	for k in 4000:
		cuenta[Progreso.sortear(rr)] += 1
	_ok("ruleta: el sorteo respeta los pesos", cuenta[0] > cuenta[7] * 4 and cuenta.size() == 8 and cuenta[7] > 0,
		str(cuenta))

	# Personaje: se guarda y se relee; una partida vieja carga con lo de serie.
	Progreso.set_ropa("piel", 3)
	Progreso.unlock_ropa("manga", 2); Progreso.set_ropa("manga", 2)
	Progreso.unlock_ropa("guante", 1); Progreso.set_ropa("guante", 1)
	var pb := Progreso.to_bytes()
	Progreso.reset()
	Progreso.from_bytes(pb)
	_ok("personaje: ropa y ruleta se releen", Progreso.piel == 3 and Progreso.manga == 2 and Progreso.guante == 1
		and Progreso.owns_ropa("manga", 2) and not Progreso.owns_ropa("manga", 3) and Progreso.spin_day == d0 + 4)
	_ok("personaje: el guante tiñe la mano", Progreso.mano_color() == Progreso.GUANTES[1]["color"])
	Progreso.reset()
	Progreso.from_bytes(pb.slice(0, Cfg.TOOLS.size() + 2))
	_ok("personaje: partida antigua carga con lo de serie", Progreso.manga == 0 and Progreso.spin_day == -1)

	# Conejo: ropa entera, sombrero y cara se guardan; una partida del dia de
	# la ruleta (sin estos bytes) carga con lo de serie.
	Progreso.reset()
	Progreso.unlock_ropa("sombrero", 4); Progreso.set_ropa("sombrero", 4)
	Progreso.unlock_ropa("peto", 2); Progreso.set_ropa("peto", 2)
	Progreso.set_ropa("ojos", 3); Progreso.set_ropa("pelo", 2); Progreso.set_ropa("bigote", 1)
	var cb := Progreso.to_bytes()
	Progreso.reset()
	Progreso.from_bytes(cb)
	_ok("conejo: ropa, sombrero y cara se releen", Progreso.sombrero == 4 and Progreso.peto == 2
		and Progreso.ojos == 3 and Progreso.pelo == 2 and Progreso.bigote == 1
		and Progreso.owns_ropa("sombrero", 4) and not Progreso.owns_ropa("sombrero", 5))
	Progreso.reset()
	Progreso.from_bytes(cb.slice(0, Cfg.TOOLS.size() + 2 + 11))
	_ok("conejo: partida anterior carga con lo de serie", Progreso.sombrero == 1 and Progreso.camiseta == 0
		and Progreso.owns_ropa("sombrero", 1) and Progreso.owns_ropa("camiseta", 0))
	_ok("conejo: la ruleta regala ropa del conejo", Progreso.ropa_sorpresa()[0] == "sombrero")
	Progreso.reset()


# --------------------------------------------------------------------- granja ---

## Una partida del campo de 9x9 se coloca en el de 15x15 pegada al patio, con
## lo recogido en su sitio y lo nuevo en pie y cerrado.
func _migracion() -> void:
	var gv := 9
	var por := Cfg.CROPS_PER_SECTOR
	var st := PackedByteArray()
	st.resize(gv * gv)
	st[4] = 2                                   # el sector de partida, acabado
	st[5] = 1
	var mk := PackedByteArray()
	mk.resize((gv * gv * por + 7) / 8)
	mk.fill(0xFF)
	for k in por:
		var oid := 4 * por + k                  # sector 4 entero recogido
		mk[oid >> 3] &= ~(1 << (oid & 7))
	var r := Field.migrar_cuadricula(st, mk, gv)
	_ok("migracion: el campo viejo se coloca en el nuevo", not r.is_empty())
	if r.is_empty():
		return
	var ns: PackedByteArray = r["states"]
	var nm: PackedByteArray = r["mask"]
	var t4 := 0 * Cfg.GRID + 4 + (Cfg.GRID - gv) / 2
	var vivas_t4 := 0
	for k in por:
		var nid := t4 * por + k
		if (nm[nid >> 3] & (1 << (nid & 7))) != 0:
			vivas_t4 += 1
	_ok("migracion: cada sector cae en su sitio, pegado al sur", ns[t4] == 2 and ns[t4 + 1] == 1 and ns.size() == Cfg.SECTORS,
		"sector %d" % t4)
	_ok("migracion: lo recogido sigue recogido y lo nuevo en pie", vivas_t4 == 0 and (nm[0] & 1) == 1)
	_ok("migracion: la X del mundo no cambia", is_equal_approx(Cfg.sector_center(t4).x, (4 - (gv - 1) * 0.5) * Cfg.SECTOR_SIZE))
	_ok("migracion: Z se desplaza lo que el patio", is_equal_approx(float(r["dz"]), -(Cfg.GRID - gv) * Cfg.SECTOR_SIZE * 0.5))
	_ok("migracion: una mascara de otro tamano no se acepta", Field.migrar_cuadricula(st, PackedByteArray(), gv).is_empty())


## Las maquinas son el siguiente escalon de las herramientas de mano: misma
## unidad, mismo orden. Compara la mejor herramienta, con su rama mas fuerte
## puesta, contra la primera maquina, y cada maquina contra la anterior.
func _escalera() -> void:
	var u := Cfg.TOOLS.size() - 1
	_ok("separacion entre surcos = la de Field",
		is_equal_approx(Cfg.PASO_SURCO, (Cfg.SECTOR_SIZE - Field.MARGEN * 2.0) / float(Field.FILAS - 1)))
	# La mejor herramienta de mano con la rama que mas la estira en cada cifra.
	var t: Dictionary = Cfg.TOOLS[u]
	var ancho_max := 2.0 * float(t["range"]) * 1.12 * sin(deg_to_rad(float(t["cone"]) + 4.0))
	var ritmo_max := float(t["rate"]) * 1.18
	var carga_max := float(t["load"]) * 1.30
	var m0: Dictionary = Cfg.MAQUINAS[0]
	_ok("maquina 1 barre mas que la mejor herramienta, rama incluida",
		Cfg.maq_ancho(0) > ancho_max, "%.1f m contra %.1f m" % [Cfg.maq_ancho(0), ancho_max])
	_ok("maquina 1 rinde mas que la mejor herramienta, rama incluida",
		Cfg.maq_ritmo(0) > ritmo_max, "%.1f/s contra %.1f/s" % [Cfg.maq_ritmo(0), ritmo_max])
	_ok("maquina 1 carga mas que la mejor herramienta, rama incluida",
		float(m0["tolva"]) > carga_max, "%d contra %.0f" % [m0["tolva"], carga_max])
	_ok("maquina 1 cuesta mas que la mejor herramienta", float(m0["cost"]) > float(t["cost"]))
	var sube := true
	for i in range(1, Cfg.MAQUINAS.size()):
		var a: Dictionary = Cfg.MAQUINAS[i - 1]
		var b: Dictionary = Cfg.MAQUINAS[i]
		if not (Cfg.maq_ancho(i) > Cfg.maq_ancho(i - 1) and Cfg.maq_ritmo(i) > Cfg.maq_ritmo(i - 1)
				and int(b["tolva"]) > int(a["tolva"]) and int(b["cost"]) > int(a["cost"])):
			sube = false
	_ok("cada maquina supera a la anterior en ancho, ritmo, tolva y precio", sube)
	var topada: Dictionary = Cfg.MAQUINAS[Cfg.MAQUINAS.size() - 1]
	_ok("el cabezal mayor cabe en un sector entero", int(topada["filas"]) <= Field.FILAS)
	_ok("la tolva mayor cabe en el granero", int(topada["tolva"]) <= Cfg.ALMACEN)
	# Y entre las herramientas de mano: cada escalon sube las cuatro cifras.
	var manual := true
	for i in range(1, Cfg.TOOLS.size()):
		var a2: Dictionary = Cfg.TOOLS[i - 1]
		var b2: Dictionary = Cfg.TOOLS[i]
		if not (Cfg.tool_ancho(i) > Cfg.tool_ancho(i - 1) and float(b2["rate"]) > float(a2["rate"])
				and int(b2["load"]) > int(a2["load"]) and int(b2["cost"]) > int(a2["cost"])):
			manual = false
	_ok("cada herramienta supera a la anterior en ancho, ritmo, carga y precio", manual)

func _granja() -> void:
	print("\n-- surcos, patio, maquinas y procesado")
	var f: Field = m.field
	var fuera := 0
	for id in Cfg.CROPS_TOTAL:
		var s := id / Cfg.CROPS_PER_SECTOR
		var fila := (id % Cfg.CROPS_PER_SECTOR) / Field.POR_FILA
		var z0 := Cfg.sector_center(s).z - Cfg.SECTOR_SIZE * 0.5
		if absf(f.crop_pos[id].z - (z0 + Field.fila_z(fila))) > Field.JITTER_ANCHO + 0.001:
			fuera += 1
	_ok("cada zanahoria sobre la cresta de su surco", fuera == 0, "%d fuera" % fuera)
	_ok("un caballon por surco, una tanda por sector",
		f.ridges_mmi.size() == Cfg.SECTORS and f.ridges_mm.instance_count == Field.FILAS)
	_ok("la valla frena fuera de la portera", Player.confine(Vector3(30, 0, -(Cfg.FIELD_SIZE * 0.5 + 2.6))).z >= -(Cfg.FIELD_SIZE * 0.5 + 2.5))
	_ok("por la portera se pasa al patio", Player.confine(Vector3(Cfg.GATE_X, 0, -80.0 + Cfg.PATIO_DZ)).z == -80.0 + Cfg.PATIO_DZ)
	_ok("el granero esta en el patio", Cfg.in_yard(m.deposit.global_position + Vector3(0, 0, -1)))

	_escalera()
	_migracion()

	var farm: Node = m.farm
	var money0: int = m.money
	farm.reset()
	# Sectores con cultivo asignados: los vecinos del que cerro la prueba anterior.
	var libres := 0
	for s in Cfg.SECTORS:
		if f.sector_state[s] == 1 and f.alive_count[s] > 0:
			libres += 1
	_ok("hay sectores para las maquinas", libres > 0, "%d" % libres)
	var entregas := [0]
	var on_del := func(n: int) -> void: entregas[0] += n
	farm.delivered.connect(on_del)
	farm.add_machine(0)
	_ok("la primera maquina sale de la cochera", farm.machine_owned(0))
	var en_pie0 := 0
	for s in Cfg.SECTORS:
		en_pie0 += f.alive_count[s]
	var dt := 1.0 / 30.0
	var secs := 0.0
	while secs < 900.0 and entregas[0] == 0:
		farm.tick(dt)
		m.acarreo._process(dt)
		secs += dt
	var en_pie1 := 0
	for s in Cfg.SECTORS:
		en_pie1 += f.alive_count[s]
	_num("maquina 1: primera descarga", "%.0f s de juego, %d zanahorias" % [secs, entregas[0]])
	_ok("la maquina arranca del campo", en_pie1 < en_pie0, "%d arrancadas" % (en_pie0 - en_pie1))
	_ok("la maquina descarga en el granero", entregas[0] > 0 and entregas[0] <= int(Cfg.MAQUINAS[0]["tolva"]))
	var mq: Node3D = farm.maquinas[0]
	_ok("la maquina vuelve por la portera (dentro de los limites)", Player.confine(mq.position).distance_to(mq.position) < 0.6)
	for i in range(1, Cfg.MAQUINAS.size()):
		farm.add_machine(i)
	for k in 60:
		farm.tick(dt)
	_ok("los cuatro modelos se construyen y trabajan", farm.maquinas.all(func(x: Variant) -> bool: return x != null))
	farm.delivered.disconnect(on_del)

	# Conducir: al volante, avanzar por el campo cosecha bajo el cabezal,
	# sea del sector que sea, y bajar devuelve la maquina a su trabajo.
	var vol: Node3D = farm.maquinas[1]
	var centro := Cfg.sector_center(Cfg.GRID * Cfg.GRID / 2)
	vol.position = centro + Vector3(-8.0, 0, 0)
	vol._yaw = -PI * 0.5
	vol.carga = 0
	var antes_pct: float = m.field.field_percent()
	vol.subir(m.player)
	_ok("al volante: estado manual", vol.estado == "manual")
	for k in 360:
		vol.conducir(Vector2(0, 1))
		vol.tick(dt)
	_ok("al volante: avanzar cosecha", vol.carga > 0 and m.field.field_percent() > antes_pct, "%d en tolva" % vol.carga)
	var x_fin: float = vol.position.x
	_ok("al volante: la maquina avanza", x_fin > centro.x - 7.0, "x=%.1f" % x_fin)
	vol.bajar()
	_ok("bajar: la maquina vuelve a trabajar sola", vol.estado != "manual")

	# Procesado: con el lavadero, el almacen baja y se cobra el extra.
	farm.reset()
	farm.add_plant(0, false)
	farm.add_stock(200)
	var pagado := [0]
	var on_pay := func(c: int) -> void: pagado[0] += c
	farm.paid.connect(on_pay)
	for k in 300:
		farm.tick(dt)
	var hecho: int = 200 - farm.stock
	_ok("el lavadero procesa a su ritmo", absi(hecho - 20) <= 2, "%d en 10 s" % hecho)
	_ok("procesar paga el extra", pagado[0] >= int(hecho * float(Cfg.PLANTAS[0]["extra"])) - 2, "+%d" % pagado[0])
	farm.paid.disconnect(on_pay)
	_ok("el almacen tiene tope", farm.add_stock(5000) > 0 and farm.stock == Cfg.ALMACEN)
	farm.add_machine(1)
	var bytes: PackedByteArray = farm.to_bytes()
	m._save()
	var st := SaveGame.load_state()
	_ok("la granja entra en el guardado", st.get("farm", PackedByteArray()) == bytes)
	_ok("el guardado sigue por debajo de 2 KB", SaveGame.size_bytes() < 2048, "%d" % SaveGame.size_bytes())
	farm.reset()
	farm.from_bytes(bytes)
	_ok("la granja se relee", farm.machine_owned(1) and farm.plant_owned(0) and farm.stock == Cfg.ALMACEN)
	farm.reset()
	m.money = money0


# ------------------------------------------------------------------- guardado ---

func _guardado() -> void:
	print("\n-- guardado")
	var f: Field = m.field
	m._save()
	var bytes := SaveGame.size_bytes()
	_num("tamano del guardado", "%d bytes" % bytes)
	_num("la version HTML guardaba", "183 000 bytes")
	_num("reduccion", "%.2f %%" % (100.0 - float(bytes) / 183000.0 * 100.0))
	_ok("por debajo de 2 KB", bytes < 2048, "%d" % bytes)

	var mask_before := f.alive_mask()
	var money_before: int = m.money
	var st := SaveGame.load_state()
	_ok("se relee", not st.is_empty())
	_ok("la mascara sobrevive", st["mask"] == mask_before)
	_ok("el dinero sobrevive", st["money"] == money_before)
	_ok("la semilla sobrevive", st["seed"] == f.world_seed)

	# Cargar la mascara reconstruye el campo exactamente.
	var alive_before := PackedInt32Array()
	for s in Cfg.SECTORS:
		alive_before.append(f.alive_count[s])
	f.apply_mask(st["mask"])
	var igual := true
	for s in Cfg.SECTORS:
		if f.alive_count[s] != alive_before[s]:
			igual = false
	_ok("recargar deja el campo igual", igual)
	var total_slots := 0
	for s in Cfg.SECTORS:
		total_slots += f.mm[s].visible_instance_count
	var total_alive := 0
	for s in Cfg.SECTORS:
		total_alive += f.alive_count[s]
	_ok("MultiMesh coherente tras recargar", total_slots == total_alive,
		"%d vs %d" % [total_slots, total_alive])


func _render() -> void:
	print("\n-- render")
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objs := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	_num("llamadas de dibujo", "%d" % dc)
	_num("objetos en el cuadro", "%d" % objs)
	_num("primitivas", "%d" % prims)
	_num("memoria de video", "%.1f MB" % (vram / 1048576.0))
	_num("escalon de calidad", "%s (%.2fx resolucion)" % [Quality.tier_name(), get_viewport().scaling_3d_scale])
	_num("triangulos de una zanahoria", "%d" % _tris(Assets.carrot_mesh))
	# Cultivos como datos: cada uno rehace las mallas en sitio y cambia kg y pago.
	var prev := Settings.cultivo
	var ok_cult := true
	var ids := PackedStringArray()
	for i in Cfg.CULTIVOS.size():
		Settings.cultivo = i
		Assets.aplicar_cultivo(i)
		var t1 := _tris(Assets.carrot_mesh)
		var t2 := _tris(Assets.carrot_loose_mesh)
		ids.append("%s %d/%d" % [Cfg.CULTIVOS[i]["id"], t1, t2])
		if t1 <= 0 or t2 <= 0 or Cfg.kg() <= 0.0 or Cfg.plural() == "" or float(Cfg.cultivo()["pago"]) <= 0.0:
			ok_cult = false
	_ok("cultivos: cada uno da mallas, peso, plural y pago", ok_cult, ", ".join(ids))
	_ok("cultivos: el tomate pesa menos que el pepino", float(Cfg.CULTIVOS[2]["kg"]) < float(Cfg.CULTIVOS[3]["kg"]))
	Settings.cultivo = prev
	Assets.aplicar_cultivo(prev)
	# Piezas malas: la tirada sigue la tabla y las descartadas no cobran.
	Cfg.sin_malas = false
	var tot := 0
	for r in 40:
		tot += Cfg.tirar_malas(500)
	var frac := float(tot) / 20000.0
	_ok("malas: la tirada sale cerca de la probabilidad", absf(frac - Cfg.prob_mala()) < 0.012, "%.3f de %.3f" % [frac, Cfg.prob_mala()])
	Cfg.sin_malas = true
	_relieve()
	_estorbos()
	_metas()
	_ok("malas: sin azar no sale ninguna", Cfg.tirar_malas(1000) == 0)
	var dinero0: int = m.money
	m._deliver(100, true, 0)
	var pago_buenas: int = m.money - dinero0
	dinero0 = m.money
	m._deliver(100, true, 20)
	var pago_con_malas: int = m.money - dinero0
	_ok("malas: las descartadas no cobran", pago_con_malas < pago_buenas and pago_con_malas == int(round(pago_buenas * 0.8)), "%d frente a %d" % [pago_con_malas, pago_buenas])
	_ok("cultivos: se vuelve a la zanahoria", Cfg.cultivo()["id"] == "zanahoria" and _tris(Assets.carrot_mesh) > 0)
	_num("relieve: normal del suelo", "%s" % ("mapa de ruido real" if Assets.ground_mat.normal_texture != null else "PLANO"))
	_ok("el suelo tiene relieve fino (normal map)", Assets.ground_mat.normal_enabled and Assets.ground_mat.normal_texture != null)
	# Filo del caballon: normal analitica, no plana por cara (sol rasante).
	const BB := preload("res://src/Build.gd")
	_ok("caballon: la cresta mira arriba", BB.lomo_normal(0.5, 0.0).dot(Vector3.UP) > 0.99)
	var flanco := BB.lomo_normal(0.5, 0.42)
	_ok("caballon: el flanco se tumba hacia fuera", flanco.z > 0.5 and flanco.dot(Vector3.UP) < 0.8, "%.2f arriba" % flanco.dot(Vector3.UP))
	var arr: Array = Assets.ridge_mesh.surface_get_arrays(0)
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	# Sombreado plano = las tres normales de un triangulo iguales. Aqui cada
	# vertice lleva la de su punto, asi que dentro de cada cara difieren.
	var suaves := 0
	var caras := nor.size() / 3
	for k in caras:
		if not nor[k * 3].is_equal_approx(nor[k * 3 + 1]) and not nor[k * 3 + 1].is_equal_approx(nor[k * 3 + 2]):
			suaves += 1
	_ok("caballon: la luz lo recorre seguido (sin facetas)", suaves == caras, "%d de %d caras" % [suaves, caras])
	_ok("acabado limpio: sin sombreado en escalones", Assets.ground_mat.diffuse_mode != BaseMaterial3D.DIFFUSE_TOON and Assets.metal_mat.diffuse_mode != BaseMaterial3D.DIFFUSE_TOON)
	_ok("acabado limpio: sin contorno de tinta", Assets.metal_mat.next_pass == null and Assets.plastic_mat.next_pass == null)
	_ok("sombras nitidas del sol", m.sun.shadow_blur <= 0.5)
	# La sombra no se dibuja mas lejos de donde se descarta la geometria.
	_ok("sombra: el alcance no pasa del descarte",
		m.sun.directional_shadow_max_distance <= Quality.cull_dist() + 0.01,
		"%.0f m de sombra, %.0f m de descarte" % [m.sun.directional_shadow_max_distance, Quality.cull_dist()])
	# El corte duro del borde se interpola en el ultimo tramo.
	_ok("sombra: el borde se desvanece, no se corta", m.sun.directional_shadow_fade_start < 1.0)
	# La zanahoria sale del mapa de sombras antes que de la malla buena: si la
	# sombra llegara mas lejos que el detalle, se estaria pagando el mapa por
	# piezas que ya se dibujan con la malla de 33 triangulos.
	var sombra_corta := true
	for t in 5:
		if Quality.SOMBRA[t] > Quality.LOD[t]:
			sombra_corta = false
	_ok("sombra de cultivo: no llega mas lejos que el detalle", sombra_corta,
		"%.0f m de sombra, %.0f m de detalle en Maxima" % [Quality.SOMBRA[4], Quality.LOD[4]])
	# Y en marcha: contados los sectores que de verdad entran en el mapa.
	m.field.cull(m.player.position, Cfg.CULL_DIST, Cfg.LOD_DIST, Cfg.SOMBRA_DIST)
	var con_sombra := 0
	var finos := 0
	for s in m.field.mmi.size():
		if m.field.mmi[s].visible:
			finos += 1
			if m.field.mmi[s].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				con_sombra += 1
	_ok("sombra de cultivo: solo los sectores de al lado la proyectan",
		con_sombra >= 1 and con_sombra <= finos,
		"%d sectores con sombra de %d dibujados con detalle" % [con_sombra, finos])
	# El sol ya no es un angulo fijo: la hora manda. Lo que se comprueba es que
	# el recorrido sea coherente, no que coincida con una constante.
	_ok("el sol sale de la hora (una sola fuente)",
		m.sun.rotation.is_equal_approx(SolScript.rotacion(m.hora)))
	_ok("recorrido del sol: rasante al alba y al ocaso, alto al mediodia",
		SolScript.elevacion(SolScript.HORA_ALBA) <= SolScript.ELEV_MIN + 0.01
		and SolScript.elevacion(SolScript.HORA_OCASO) <= SolScript.ELEV_MIN + 0.01
		and SolScript.elevacion(SolScript.HORA_MEDIA) >= SolScript.ELEV_MAX - 0.01,
		"%.0f / %.0f / %.0f grados" % [SolScript.elevacion(SolScript.HORA_ALBA),
			SolScript.elevacion(SolScript.HORA_MEDIA), SolScript.elevacion(SolScript.HORA_OCASO)])
	_ok("el sol cruza de levante a poniente",
		SolScript.azimut(SolScript.HORA_ALBA) < SolScript.azimut(SolScript.HORA_OCASO))
	# Al ras la luz es ambar y floja; arriba, casi blanca y plena.
	_ok("la luz se encalma y se entibia con el sol bajo",
		SolScript.energia(SolScript.HORA_ALBA) < SolScript.energia(SolScript.HORA_MEDIA)
		and SolScript.color_luz(SolScript.HORA_ALBA).b < SolScript.color_luz(SolScript.HORA_MEDIA).b)

	# El campo paso de 6 a 9 sectores por lado y los nombres se quedaron en seis:
	# cualquier sector de la fila 7 en adelante salia de rango.
	var nombres_ok := true
	for s in Cfg.SECTORS:
		if Cfg.sector_name(s) == "":
			nombres_ok = false
	_ok("todos los sectores tienen nombre (GRID=%d)" % Cfg.GRID,
		nombres_ok and Cfg.ROW_NAMES.size() >= Cfg.GRID and Cfg.COL_NAMES.size() >= Cfg.GRID,
		"%d filas, %d columnas" % [Cfg.ROW_NAMES.size(), Cfg.COL_NAMES.size()])
	# Pisar el surco sonaba a hierba: el campo labrado es tierra, no pradera.
	_ok("paso: el campo suena a tierra, el patio a grava, fuera a hierba",
		Cfg.suelo_en(Vector3.ZERO) == Sfx.SUELO_TIERRA
		and Cfg.suelo_en(Vector3(0, 0, Cfg.YARD_Z1 + 2.0)) == Sfx.SUELO_GRAVA
		and Cfg.suelo_en(Vector3(Cfg.FIELD_SIZE, 0, 0)) == Sfx.SUELO_HIERBA)
	_ok("robo: botin 60 sin vigilancia, 24 con 5, minimo 10", RaidScript.payout(0) == 60 and RaidScript.payout(5) == 24 and RaidScript.payout(99) == 24)
	_ok("robo: la parcela esta al alcance del borde de la finca", RaidScript.near(Vector3(Cfg.FIELD_SIZE * 0.5 + 2.0, 0, 0), m.raid.global_position))
	_ok("robo: la parcela del vecino existe en la escena", m.raid != null and m.raid.is_inside_tree())
	_ok("economia: un sector paga lo de diseño (180)",
		absf(Cfg.CROPS_PER_SECTOR * Cfg.COIN_PER_CROP - Cfg.SECTOR_PAGO) < 5.0,
		"%.0f" % (Cfg.CROPS_PER_SECTOR * Cfg.COIN_PER_CROP))
	_ok("cifras compactas: 950 / 12.4K / 124K / 1.2M", Cfg.fmt_num(950) == "950" and Cfg.fmt_num(12400) == "12.4K" and Cfg.fmt_num(124000) == "124K" and Cfg.fmt_num(1200000) == "1.2M" and Cfg.fmt_num(10000) == "10K")


## Coste real de un cuadro. Con --headless el render es de pega y no mide nada,
## asi que esto solo vale lanzado con pantalla (xvfb). Mide el cuadro medio y
## el peor de 120, que es donde se ven los tirones.
func _rendimiento() -> void:
	print("\n-- rendimiento")
	var falso := str(DisplayServer.get_name()) == "headless"
	m.player.position = Cfg.sector_center(0) + Vector3(0, 0, 6.0)
	for i in 20:
		await get_tree().process_frame
	var peor := 0.0
	var suma := 0.0
	for i in 120:
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		suma += ms
		peor = maxf(peor, ms)
	var medio := suma / 120.0
	_num("servidor de pantalla", DisplayServer.get_name())
	_num("cuadro medio / peor", "%.2f ms / %.2f ms" % [medio, peor])
	_num("fps de ese cuadro medio", "%.0f" % (1000.0 / maxf(medio, 0.01)))
	_num("objetos en la escena", "%d" % Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_num("dibujados del cuadro", "%d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_num("primitivas del cuadro", "%d" % Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_num("memoria de video", "%.1f MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
	# El reparto: de donde salen los triangulos del cuadro. Lo que se mide es
	# el coste estatico de cada grupo (malla x instancias visibles), que no
	# depende de la tarjeta y por tanto si dice algo de un movil.
	# El reparto se mide SIEMPRE con las distancias del escalon mas alto: con
	# las del escalon en curso, la cifra dependia de lo rapido que fuera la
	# maquina que corre la sonda, que es justo lo que no debe decidir un
	# presupuesto. El escalon de verdad se deja como dato.
	_num("escalon de calidad al medir", "%s" % Quality.NAMES[clampi(Quality.tier, 0, 4)])
	var vivos: int = m.field.cull(m.player.position, Cfg.CULL_DIST, Cfg.LOD_DIST)
	_ok("rendimiento: los sectores lejanos no se dibujan", vivos < Cfg.SECTORS and vivos >= 4,
		"%d sectores de %d" % [vivos, Cfg.SECTORS])
	# Dos repartos: lo que hay montado y lo que de verdad queda puesto despues
	# del descarte. El segundo es el que manda, y es el unico que baja cuando
	# se apaga un sector.
	var reparto := {}
	_pesar(m, reparto, "", false)
	var puesto := {}
	_pesar(m, puesto, "", true)
	var orden := puesto.keys()
	orden.sort_custom(func(a, b): return puesto[a] > puesto[b])
	var total := 0
	for k: String in reparto.keys():
		total += int(reparto[k])
	var vista := 0
	for k: String in orden:
		vista += int(puesto[k])
	for i in mini(6, orden.size()):
		var k: String = orden[i]
		_num("   %s puesto" % k, "%d triangulos" % int(puesto[k]))
	# Y dentro del grupo mas gordo, quien lo llena: sin esto el reparto se
	# queda en «Paisaje» y hay que adivinar cual de sus doce piezas es.
	if orden.size() > 0:
		var gordo: Node = m.get_node_or_null(NodePath(String(orden[0])))
		if gordo != null:
			var dentro := {}
			for h in gordo.get_children():
				var d := {}
				_pesar(h, d, h.name, true)
				var t := 0
				for k: String in d.keys():
					t += int(d[k])
				if t > 0:
					dentro[h.name] = t
			var od := dentro.keys()
			od.sort_custom(func(a, b): return dentro[a] > dentro[b])
			for i in mini(5, od.size()):
				_num("      %s/%s" % [orden[0], od[i]], "%d triangulos" % int(dentro[od[i]]))
	_num("triangulos puestos", "%d" % vista)
	_num("triangulos de la escena", "%d" % total)
	# 700 000 con el campo de 9x9 (680 651 medidos). Con el de 15x15 salen 714 497:
	# el jugador cae en otro sitio de la rejilla de sectores y entran mas sectores
	# en el radio de la malla buena. El presupuesto sube a 750 000.
	_ok("rendimiento: menos de 750 000 triangulos puestos en Maxima", vista < 750000, "%d" % vista)
	# La malla de lejos tiene que ser barata de verdad: si alguna vez se iguala
	# a la buena, el descarte por nivel de detalle deja de servir para nada.
	var t_cerca := _tris(Assets.carrot_mesh)
	var t_lejos := _tris(Assets.carrot_far_mesh)
	_ok("nivel de detalle: la zanahoria de lejos cuesta menos de un tercio",
		t_lejos > 0 and t_lejos * 3 < t_cerca, "%d contra %d" % [t_lejos, t_cerca])
	# Y nunca las dos a la vez en el mismo sector: seria pintar dos veces.
	var dobles := 0
	var finas := 0
	for sx in Cfg.SECTORS:
		if m.field.mmi[sx].visible and m.field.mmi_far[sx].visible:
			dobles += 1
		if m.field.mmi[sx].visible:
			finas += 1
	_ok("nivel de detalle: ningun sector lleva las dos mallas", dobles == 0, "%d" % dobles)
	_ok("nivel de detalle: la malla buena solo en los sectores de al lado",
		finas >= 1 and finas < vivos, "%d finos de %d cerca" % [finas, vivos])
	# Y el regulador tiene que acortar las dos distancias al bajar de escalon.
	var escalonado := true
	for t in 4:
		if Quality.CULL[t] >= Quality.CULL[t + 1] or Quality.LOD[t] >= Quality.LOD[t + 1]:
			escalonado = false
	_ok("calidad: cada escalon ve mas lejos que el anterior", escalonado,
		"%.0f..%.0f m" % [Quality.CULL[0], Quality.CULL[4]])
	await _frames(3)
	# Cifras que NO dependen de la tarjeta: estas si valen para juzgar un movil.
	# El tiempo por cuadro de aqui sale de llvmpipe (render por software) y no
	# dice nada de un telefono; se deja como dato y no como comprobacion.
	_ok("rendimiento: primitivas por cuadro por debajo de 2,5 M",
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) < 2500000.0,
		"%.0f" % Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_ok("rendimiento: menos de 700 dibujados por cuadro",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) < 700.0,
		"%.0f" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	# Y el montaje: cuanto tarda cada fase en construirse. Es lo que se paga al
	# abrir la app, una sola vez, y no lo ve ningun contador de fotogramas.
	var tb := 0.0
	var fases: Array = m.tiempos.keys()
	fases.sort_custom(func(a, b): return m.tiempos[a] > m.tiempos[b])
	for k: String in fases:
		tb += float(m.tiempos[k])
	for i in mini(6, fases.size()):
		_num("   fase %s" % fases[i], "%.0f ms" % float(m.tiempos[fases[i]]))
	var pai: Node = m.get_node_or_null("Paisaje")
	if pai != null:
		var pf: Array = pai.tiempos.keys()
		pf.sort_custom(func(a, b): return pai.tiempos[a] > pai.tiempos[b])
		for i in mini(4, pf.size()):
			_num("      paisaje/%s" % pf[i], "%.0f ms" % float(pai.tiempos[pf[i]]))
	_num("montaje completo", "%.0f ms" % tb)
	# Tiempo de guion por cuadro: esto SI dice algo de un movil, porque lo
	# gasta la CPU y no la tarjeta. El cuadro medio de arriba sale de llvmpipe
	# y no vale; este no depende del render.
	var tp := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var tf := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_num("guion por cuadro (proceso / fisica)", "%.2f ms / %.2f ms" % [tp, tf])
	# Sin comprobacion: TIME_PROCESS mide la vuelta entera del bucle principal,
	# y con llvmpipe eso es esperar a la tarjeta. Queda como dato.
	_ok("montaje: por debajo de 4 s", tb < 4000.0, "%.0f ms" % tb)
	if falso:
		_num("aviso", "con --headless estas cifras no valen; repetir con xvfb")


## Triangulos por grupo, subiendo cada malla al hijo directo de la raiz al que
## pertenece: asi se ve de un vistazo quien se come el cuadro.
func _pesar(n: Node, fuera: Dictionary, grupo := "", solo_visible := false) -> void:
	if solo_visible and n is Node3D and not (n as Node3D).visible:
		return
	var g := grupo
	if g == "" and n != m:
		g = n.name
	if n is MultiMeshInstance3D:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			var veces: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			fuera[g] = int(fuera.get(g, 0)) + _tris(mm.mesh) * veces
	elif n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		fuera[g] = int(fuera.get(g, 0)) + _tris((n as MeshInstance3D).mesh)
	for h in n.get_children():
		_pesar(h, fuera, g, solo_visible)


## Triangulos de cualquier malla. `surface_get_array_len` solo existe en
## ArrayMesh: las primitivas de Godot (BoxMesh, SphereMesh...) petardeaban.
func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(s)
		if a.is_empty():
			continue
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.size() > 0:
			n += idx.size() / 3
		else:
			n += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


# ----------------------------------------------------------------- controles ---

func _frames(n := 2) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


## En headless Input.parse_input_event no llega a la ventana, asi que los
## dedos entran por push_input y el eco de raton del dedo 0 se fabrica igual
## que lo hace Godot (device = DEVICE_ID_EMULATION). Es justo ese eco el que
## antes movia y giraba dos veces.
func _push(e: InputEvent) -> void:
	get_viewport().push_input(e, true)


func _touch(idx: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx; e.position = pos; e.pressed = down
	_push(e)
	if idx == 0:
		var mb := InputEventMouseButton.new()
		mb.device = InputEvent.DEVICE_ID_EMULATION
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.position = pos; mb.global_position = pos
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		_push(mb)


func _drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx; e.position = pos; e.relative = rel
	_push(e)
	if idx == 0:
		var mm := InputEventMouseMotion.new()
		mm.device = InputEvent.DEVICE_ID_EMULATION
		mm.position = pos; mm.global_position = pos; mm.relative = rel
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		_push(mm)


## Dedos simulados por el mismo camino que los de verdad (viewport y GUI).
func _controles() -> void:
	print("\n-- controles")
	var h: Hud = m.hud
	var p: Player = m.player
	h._close_panel()
	h.touch_mode = false
	h._apply_input_mode()
	await _frames()
	var off := h.global_position
	var joy := off + Vector2(h.size.x * 0.20, h.size.y * 0.55)
	var harv := h._btn_harvest.get_global_rect().get_center()

	# Pulgar izquierdo en el joystick (dedo 0, el que Godot copia como raton).
	# Empieza en modo raton: el MISMO primer toque tiene que despertar el modo
	# dedo y ademas llegar al joystick (no hace falta tocar dos veces).
	_touch(0, joy, true)
	await _frames()
	_ok("el primer toque pasa a modo dedo y ya agarra el joystick", h.touch_mode and h._joy_touch == 0)
	_drag(0, joy + Vector2(60, 0), Vector2(60, 0))
	await _frames()
	_ok("joystick: 60 px a la derecha anda a la derecha", h.move_vec.x > 0.6 and absf(h.move_vec.y) < 0.05, "%s" % h.move_vec)
	_ok("joystick dentro del aro: anda, no corre", not h.move_run)
	# Pulgar derecho en Recoger con el izquierdo ya puesto (dedo 1: sin eco de raton).
	_touch(1, harv, true)
	await _frames()
	_ok("multitactil: recoger con el segundo dedo mientras se anda", h.harvesting and p.harvesting())
	_drag(0, joy + Vector2(125, 0), Vector2(65, 0))
	await _frames()
	_ok("joystick mas alla del aro: corre", h.move_run and p.running)
	_touch(1, harv, false)
	await _frames()
	_ok("soltar el segundo dedo deja de recoger", not h.harvesting and not p.harvesting())
	_touch(0, joy + Vector2(125, 0), false)
	await _frames()
	_ok("soltar el joystick para y deja de correr", h.move_vec == Vector2.ZERO and not h.move_run)

	# Mirada: 20 px de arrastre tienen que girar UNA vez (antes el eco sumaba otra).
	var look := off + Vector2(h.size.x * 0.75, h.size.y * 0.35)
	_touch(0, look, true)
	await _frames()
	var y0 := p._yaw
	_drag(0, look + Vector2(20, 0), Vector2(20, 0))
	await _frames(3)
	var want := -20.0 * Cfg.LOOK_SENS_TOUCH * Settings.sens * 0.0105
	_ok("mirar con el dedo gira una sola vez", absf((p._yaw - y0) - want) < 1e-4, "giro %.5f, esperado %.5f" % [p._yaw - y0, want])
	_touch(0, look + Vector2(20, 0), false)
	await _frames()

	# Una tecla devuelve el modo raton: las zonas de dedo dejan pasar el clic.
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W; k.keycode = KEY_W; k.pressed = true
	_push(k)
	await _frames()
	_ok("una tecla vuelve a teclado y raton", not h.touch_mode and h._look_zone.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	k = k.duplicate(); k.pressed = false
	_push(k)
	await _frames()
	_ok("el clic izquierdo ya no es una accion (solo con raton capturado)",
		not InputMap.action_get_events("recolectar").any(func(e: InputEvent) -> bool: return e is InputEventMouseButton))


## Metas: encargos, racha, prestigio, album, diario, semanal y ausencia.
func _metas() -> void:
	Metas.reset_total()
	Metas.azar = false
	_ok("metas: sin extras se cobra tal cual", absf(Metas.mult_pago() - 1.0) < 0.0001)
	Metas.asegurar_encargos(0)
	var tipos := {}
	for e in Metas.encargos:
		tipos[e["tipo"]] = true
	_ok("metas: tres encargos de tipos distintos", Metas.encargos.size() == 3 and tipos.size() == 3)
	var hechos := [0]
	var cb := func(_t: String, _p: int) -> void: hechos[0] += 1
	Metas.encargo_hecho.connect(cb)
	var e0: Dictionary = Metas.encargos[0]
	var tipo0: String = e0["tipo"]
	Metas.sumar(tipo0, int(e0["meta"]) - 1, 0)
	_ok("metas: un encargo a medias no se cumple", hechos[0] == 0)
	Metas.sumar(tipo0, 5, 0)
	_ok("metas: al cumplirse se avisa y se repone", hechos[0] == 1 and Metas.encargos.size() == 3 and int(Metas.encargos[0]["prog"]) == 0)
	Metas.encargo_hecho.disconnect(cb)
	_ok("metas: racha por tramos", Metas.tramo(9) == 0 and Metas.tramo(10) == 1 and Metas.tramo(100) == 4)
	_ok("metas: la propina crece con el tramo", Metas.propina(100) > Metas.propina(25) and Metas.propina(25) > Metas.propina(10))
	Metas.prestigio = 2
	_ok("metas: prestigio multiplica la paga", absf(Metas.mult_pago() - 1.5) < 0.0001)
	_ok("metas: umbral de prestigio crece", Metas.umbral_prestigio() == Metas.PRESTIGIO_BASE * 3 and not Metas.puede_prestigio(100))
	Metas.prestigio = 0
	Metas.lanzar("feria")
	_ok("metas: la feria sube la paga", absf(Metas.mult_pago() - 1.5) < 0.0001)
	Metas.lanzar("plaga")
	_ok("metas: la plaga triplica las malas", absf(Metas.mala_factor() - 3.0) < 0.0001 and Metas.tirada_mala(4, 2.0) > 0)
	Metas.tick(1000.0)
	_ok("metas: el evento termina solo", Metas.evento == "" and absf(Cfg.mala_mult - 1.0) < 0.0001)
	var antes := Metas.abono
	Metas.tirada_mala(10, 1.0)
	_ok("metas: el abono suma +1 % por 10 malas", Metas.abono == antes + 10 and absf(Metas.mult_pago() - 1.0) < 0.0001 + 0.01 * Metas.abono_pct())
	Metas.reset_total()
	var fnd := PackedInt32Array()
	fnd.resize(Seeds.VARIEDADES.size())
	_ok("metas: album vacio no paga", Metas.revisar_album(fnd, Seeds.VARIEDADES) == 0)
	fnd[0] = 1
	fnd[1] = 1
	_ok("metas: rareza completa paga una vez", Metas.revisar_album(fnd, Seeds.VARIEDADES) == int(Metas.ALBUM_PREMIO[0]) and Metas.revisar_album(fnd, Seeds.VARIEDADES) == 0)
	fnd.fill(1)
	Metas.revisar_album(fnd, Seeds.VARIEDADES)
	_ok("metas: album completo suma 10 %", absf(Metas.mult_pago() - 1.10) < 0.0001)
	Metas.reset_total()
	var d1: Dictionary = Metas.reclamar_diario(0, 1000)
	var d2: Dictionary = Metas.reclamar_diario(0, 1000)
	var d3: Dictionary = Metas.reclamar_diario(0, 1001)
	_ok("metas: premio diario una vez al dia y racha", d1["racha"] == 1 and d2.is_empty() and d3["racha"] == 2 and d3["monedas"] > d1["monedas"])
	var d4: Dictionary = Metas.reclamar_diario(0, 1010)
	_ok("metas: faltar rebaja la racha sin borrarla", d4["racha"] >= 1 and d4["racha"] < 2 + 1)
	Metas.preparar_semana(0, 77)
	var otra := Metas.preparar_semana(0, 77)
	var cumple := Metas.sumar_semana(Metas.sem_meta)
	_ok("metas: reto semanal se cumple una vez", not otra and cumple and not Metas.sumar_semana(10))
	_ok("metas: la semana siguiente trae reto nuevo", Metas.preparar_semana(0, 78) and Metas.sem_prog == 0 and not Metas.sem_cobrada)
	Metas.ultimo = 1000.0
	_ok("metas: ausencia con tope de dos horas", Metas.ausencia(1000.0 + 600.0) == 600.0 and Metas.ausencia(1000.0 + 99999.0) == Metas.MAX_AUSENCIA)
	_ok("doradas: hay unas pocas y siempre las mismas (entre 0,09 y 1,1 % del campo)",
		m.field.dorada_ids.size() * 1100 > Cfg.CROPS_TOTAL and m.field.dorada_ids.size() * 95 < Cfg.CROPS_TOTAL, "%d" % m.field.dorada_ids.size())
	var did: int = m.field.dorada_ids[0]
	var avisos := [0]
	var cbd := func(_p: Vector3) -> void: avisos[0] += 1
	m.field.dorada_cogida.connect(cbd)
	m.field.reap(did)
	_ok("doradas: al recoger una dorada avisa una vez", avisos[0] == 1)
	m.field.reap(did)
	_ok("doradas: no avisa dos veces", avisos[0] == 1)
	m.field.dorada_cogida.disconnect(cbd)
	Metas.reset_total()


## Relieve y portillo del oeste.
## Los bichos no tienen navegacion: rodean leyendo los colisionadores.
func _estorbos() -> void:
	const B := preload("res://src/Build.gd")
	var e: Array = m._estorbos
	_ok("estorbos: hay huellas de edificios", e.size() >= 8, "%d" % e.size())
	var mundo := false
	for r: Array in e:
		if (r[0] as Rect2).get_area() > 20000.0:
			mundo = true
	_ok("estorbos: la losa del suelo no cuenta", not mundo)
	# Un muro del granero: el paso que lo cruza se corta, el que va por fuera no.
	var g := Cfg.GRANERO_POS
	var pared := g + Vector3(4.5, 0, -6.0)
	var dentro := B._dentro(pared, e, 0.0, 0.0)
	_ok("estorbos: el muro del granero estorba", dentro)
	var paso := B.paso_libre(pared + Vector3(-1.2, 0, 0), pared, e, 0.18)
	_ok("estorbos: no se atraviesa una pared", not paso.is_equal_approx(pared))
	var libre := g + Vector3(26.0, 0, 26.0)
	_ok("estorbos: a campo abierto se pasa", B.paso_libre(libre, libre + Vector3(0.5, 0, 0), e, 0.18).is_equal_approx(libre + Vector3(0.5, 0, 0)))
	# Volando por encima de la cumbre del granero si se pasa.
	_ok("estorbos: por encima del tejado se vuela", not B._dentro(Vector3(pared.x, 40.0, pared.z), e, 0.0, 40.0))
	var gal: Node = null
	for h in m.get_children():
		if h.get_script() != null and str(h.get_script().resource_path).ends_with("Gallina.gd"):
			gal = h
			break
	_ok("estorbos: las gallinas los llevan puestos", gal != null and (gal.get("estorbos") as Array).size() == e.size())


func _relieve() -> void:
	const T := preload("res://src/Terreno.gd")
	var half := Cfg.FIELD_SIZE * 0.5
	_ok("relieve: el campo y el patio son llanos", T.altura(0, 0) == 0.0 and T.altura(Cfg.GATE_X, -half - 20.0) == 0.0 and T.altura(-half, half) == 0.0)
	_ok("relieve: hay un cerro alto", T.altura(T.CERRO.x, T.CERRO.y) > 40.0)
	_ok("relieve: el valle del rio sigue llano", T.altura(half + 90.0, -60.0) < 0.5)
	var pendiente := 0.0
	for k in 80:
		var x := T.CERRO.x + 4.0 * k - 160.0
		pendiente = maxf(pendiente, 0.0)
		pendiente = maxf(pendiente, absf(T.altura(x + 1.0, T.CERRO.y) - T.altura(x - 1.0, T.CERRO.y)) / 2.0)
	_ok("relieve: el cerro se sube andando (menos de 45 grados)", pendiente < 0.9, "%.2f" % pendiente)
	var lim := half + 2.5
	var fuera := Player.confine(Vector3(-lim - 30.0, 0, Cfg.PORT_Z))
	_ok("portillo: por el portillo se llega al monte", fuera.x < -lim - 25.0)
	var cerrada := Player.confine(Vector3(-lim - 3.0, 0, Cfg.PORT_Z + 30.0))
	_ok("portillo: fuera del portillo la valla cierra", cerrada.x >= -lim - 0.01)
	var dentro := Player.confine(Vector3(-lim - 1.0, 0, 0.0))
	_ok("portillo: desde dentro la valla del oeste cierra", dentro.x >= -lim - 0.01 and absf(dentro.z) < 1.0)
	var afuera := Player.confine(Vector3(-lim - 7.0, 0, 0.0))
	_ok("portillo: desde fuera la valla tambien cierra", afuera.x <= -lim - 7.9)
