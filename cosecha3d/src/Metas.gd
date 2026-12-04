extends Node
## Metas: lo que mantiene al jugador con ganas de "una mas" sin cansarlo.
## Autoload. Guarda aparte (user://metas.dat) para no tocar el formato de la partida.
##
##   - Encargos: tres objetivos cortos a la vez, con premio fijo.
##   - Eventos del campo: lluvia, feria y plaga; cambian que conviene hacer.
##   - Racha: tramos 10/25/50/100 que multiplican la propina del combo.
##   - Dorada: una pieza rara al recoger, con premio gordo.
##   - Abono: las piezas malas tiradas suman una mejora permanente pequena.
##   - Prestigio ("Nueva cosecha"): reinicia a cambio de un multiplicador eterno.
##   - Album: completar cada rareza paga una vez; completo da un extra eterno.
##   - Diario: racha de dias con premio; si faltas, solo se rebaja, no se pierde.
##   - Semanal: un reto largo con semilla rara de premio.
##   - Ausencia: las maquinas siguen cosechando hasta dos horas.
## Nada de esto castiga: no hay temporizadores que se pierdan por no mirar.

signal encargo_hecho(texto: String, premio: int)
signal evento_cambio(texto: String, activo: bool)
signal album_premio(texto: String, premio: int)
signal cambio()

const PATH := "user://metas.dat"
const MAX_AUSENCIA := 7200.0           ## segundos que cuentan estando fuera
const N_ENCARGOS := 3
const TRAMOS := [10, 25, 50, 100]      ## combos que cambian de tramo
const PRESTIGIO_BASE := 22000          ## entregadas para poder reiniciar: el 70 % de los 31 500 cultivos del campo (era 8000 sobre 11 340)
const PRESTIGIO_BONO := 0.25           ## +25 % por nivel
const PROB_DORADA := 1.0 / 260.0
const ALBUM_PREMIO := [100, 300, 1000, 4000, 20000]   ## por rareza completada

## tipo, texto, cantidad base y premio por unidad (en monedas)
const PLANTILLAS := [
	{ "tipo": "cosechar", "txt": "Cosecha %d", "base": 120, "valor": 0.8 },
	{ "tipo": "entregar", "txt": "Entrega %d al granero", "base": 150, "valor": 0.8 },
	{ "tipo": "ganar", "txt": "Gana %d monedas", "base": 200, "valor": 0.25 },
	{ "tipo": "racha", "txt": "Haz una racha de %d", "base": 30, "valor": 3.0 },
]

const EVENTOS := {
	"lluvia": { "txt": "Llueve: todo se paga un 25 % mas", "corto": "Lluvia +25 %", "dur": 90.0, "pago": 1.25, "mala": 1.0, "col": Color(0.30, 0.62, 0.95) },
	"feria": { "txt": "Dia de feria: el granero paga un 50 % mas", "corto": "Feria +50 %", "dur": 60.0, "pago": 1.5, "mala": 1.0, "col": Color(0.95, 0.62, 0.14) },
	"plaga": { "txt": "Plaga de moscas: salen mas malas, se pagan al tirarlas", "corto": "Plaga: malas pagadas", "dur": 60.0, "pago": 1.0, "mala": 3.0, "col": Color(0.78, 0.22, 0.20) },
}

var azar := true                       ## false en la sonda: nada sale solo
var encargos: Array = []               ## { tipo, txt, meta, prog, premio }
var evento := ""
var evento_t := 0.0
var _proximo := 200.0
var abono := 0                         ## piezas malas tiradas, para siempre
var prestigio := 0
var album := 0                         ## bits: rarezas ya cobradas (0..4), bit 5 = completo
var dia := 0                           ## ultimo dia reclamado
var racha_dias := 0
var semana := 0
var sem_meta := 0
var sem_prog := 0
var sem_cobrada := false
var ultimo := 0.0                      ## cuando se guardo por ultima vez (unix)
var dorada_total := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	cargar()


# ---------------------------------------------------------------- cobros ---

## Todo lo que multiplica lo que se cobra al entregar. Con los extras en reposo es 1.
func mult_pago() -> float:
	var m := 1.0 + PRESTIGIO_BONO * prestigio
	m *= 1.0 + mini(abono / 10, 10) * 0.01
	if album & 32:
		m *= 1.10
	if evento != "":
		m *= float(EVENTOS[evento]["pago"])
	return m


## Cuanto cambia la probabilidad de pieza mala (la plaga la triplica).
func mala_factor() -> float:
	return float(EVENTOS[evento]["mala"]) if evento != "" else 1.0


## Cada pieza mala tirada suma abono; con la plaga ademas se paga.
func tirada_mala(n: int, valor_pieza: float) -> int:
	abono += n
	cambio.emit()
	if evento == "plaga":
		return int(round(n * valor_pieza * 2.0))
	return 0


func abono_pct() -> int:
	return mini(abono / 10, 10)


# ----------------------------------------------------------------- racha ---

func tramo(combo: int) -> int:
	var t := 0
	for i in TRAMOS.size():
		if combo >= int(TRAMOS[i]):
			t = i + 1
	return t


## Propina del hito del combo: crece con el tramo.
func propina(combo: int) -> int:
	return int(round((5 + combo / 5) * (1.0 + 0.5 * tramo(combo))))


## Cuantas de las n piezas recien cogidas son doradas.
func tirar_doradas(n: int) -> int:
	if not azar:
		return 0
	var k := 0
	for i in n:
		if _rng.randf() < PROB_DORADA:
			k += 1
	dorada_total += k
	return k


# -------------------------------------------------------------- encargos ---

func _nuevo_encargo(nivel: int, evitar: Array) -> Dictionary:
	var pool: Array = []
	for p in PLANTILLAS:
		if not evitar.has(p["tipo"]):
			pool.append(p)
	var p: Dictionary = pool[_rng.randi() % pool.size()]
	var meta := int(round(float(p["base"]) * (1.0 + 0.7 * nivel) / 10.0)) * 10
	if p["tipo"] == "racha":
		meta = 20 + 15 * mini(nivel, 6)
	var premio := maxi(20, int(round(meta * float(p["valor"]) * Cfg.COIN_PER_CROP)))
	if p["tipo"] == "ganar":
		premio = maxi(20, int(round(meta * float(p["valor"]))))
	return { "tipo": p["tipo"], "txt": String(p["txt"]) % meta, "meta": meta, "prog": 0, "premio": premio }


func asegurar_encargos(nivel: int) -> void:
	while encargos.size() < N_ENCARGOS:
		var usados: Array = []
		for e in encargos:
			usados.append(e["tipo"])
		encargos.append(_nuevo_encargo(nivel, usados))


## Suma n al progreso de los encargos de ese tipo. Devuelve el premio cobrado.
func sumar(tipo: String, n: int, nivel: int) -> int:
	var cobrado := 0
	for i in encargos.size():
		var e: Dictionary = encargos[i]
		if e["tipo"] != tipo:
			continue
		e["prog"] = mini(int(e["prog"]) + n, int(e["meta"]))
		if int(e["prog"]) >= int(e["meta"]):
			cobrado += int(e["premio"])
			encargo_hecho.emit(String(e["txt"]), int(e["premio"]))
			var usados: Array = []
			for o in encargos:
				if o != e:
					usados.append(o["tipo"])
			encargos[i] = _nuevo_encargo(nivel, usados)
	cambio.emit()
	return cobrado


## Para las metas de "llega a X" (la racha): solo cuenta el maximo.
func maximo(tipo: String, v: int, nivel: int) -> int:
	for e in encargos:
		if e["tipo"] == tipo and v > int(e["prog"]):
			return sumar(tipo, v - int(e["prog"]), nivel)
	return 0


# ---------------------------------------------------------------- eventos ---

func tick(dt: float) -> void:
	if evento != "":
		evento_t -= dt
		if evento_t <= 0.0:
			var viejo := evento
			evento = ""
			Cfg.mala_mult = 1.0
			evento_cambio.emit(String(EVENTOS[viejo]["txt"]), false)
			_proximo = _rng.randf_range(150.0, 300.0)
		return
	if not azar:
		return
	_proximo -= dt
	if _proximo <= 0.0:
		lanzar(["lluvia", "feria", "plaga"][_rng.randi() % 3])


func lanzar(nombre: String) -> void:
	evento = nombre
	evento_t = float(EVENTOS[nombre]["dur"])
	Cfg.mala_mult = float(EVENTOS[nombre]["mala"])
	evento_cambio.emit(String(EVENTOS[nombre]["txt"]), true)


# --------------------------------------------------------------- prestigio ---

func umbral_prestigio() -> int:
	return PRESTIGIO_BASE * (1 + prestigio)


func puede_prestigio(entregadas: int) -> bool:
	return entregadas >= umbral_prestigio()


func hacer_prestigio() -> void:
	prestigio += 1
	encargos.clear()
	cambio.emit()
	guardar()


# ------------------------------------------------------------------- album ---

## Revisa la coleccion: cada rareza completa paga una vez. Devuelve monedas.
func revisar_album(found: PackedInt32Array, variedades: Array) -> int:
	var total := 0
	var todas := true
	for r in 5:
		var completa := true
		var hay := false
		for i in variedades.size():
			if int(variedades[i]["rarity"]) == r:
				hay = true
				if found[i] <= 0:
					completa = false
		if hay and not completa:
			todas = false
		if hay and completa and not (album & (1 << r)):
			album |= 1 << r
			total += int(ALBUM_PREMIO[r])
			album_premio.emit("Album: rareza %s completa" % Seeds.RARITIES[r], int(ALBUM_PREMIO[r]))
	if todas and not (album & 32):
		album |= 32
		album_premio.emit("Album completo: +10 % para siempre", 0)
	return total


func album_completas(found: PackedInt32Array, variedades: Array) -> int:
	var n := 0
	for i in variedades.size():
		if found[i] > 0:
			n += 1
	return n


# ------------------------------------------------------------------- diario ---

static func dia_actual() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


## Reclama el premio del dia. Devuelve { racha, monedas } o vacio si ya estaba.
func reclamar_diario(nivel: int, hoy := -1) -> Dictionary:
	if hoy < 0:
		hoy = dia_actual()
	if hoy == dia:
		return {}
	if dia > 0 and hoy - dia == 1:
		racha_dias += 1
	elif dia > 0:
		racha_dias = maxi(1, racha_dias - 2)     # faltar rebaja, no borra
	else:
		racha_dias = 1
	dia = hoy
	var monedas := int(round(100.0 * minf(racha_dias, 7.0) * (1.0 + nivel)))
	cambio.emit()
	return { "racha": racha_dias, "monedas": monedas }


# ------------------------------------------------------------------ semanal ---

static func semana_actual() -> int:
	return int(Time.get_unix_time_from_system() / 604800.0)


## Prepara el reto de la semana. Devuelve true si es uno nuevo.
func preparar_semana(nivel: int, hoy := -1) -> bool:
	if hoy < 0:
		hoy = semana_actual()
	if hoy == semana and sem_meta > 0:
		return false
	semana = hoy
	sem_meta = 1500 + 900 * nivel
	sem_prog = 0
	sem_cobrada = false
	cambio.emit()
	return true


## Suma entregas al reto. Devuelve true la vez que lo completa.
func sumar_semana(n: int) -> bool:
	if sem_cobrada or sem_meta <= 0:
		return false
	sem_prog = mini(sem_prog + n, sem_meta)
	if sem_prog >= sem_meta:
		sem_cobrada = true
		cambio.emit()
		return true
	return false


# ---------------------------------------------------------------- ausencia ---

## Segundos que cuentan desde el ultimo guardado, con tope.
func ausencia(ahora := -1.0) -> float:
	if ultimo <= 0.0:
		return 0.0
	if ahora < 0.0:
		ahora = Time.get_unix_time_from_system()
	return clampf(ahora - ultimo, 0.0, MAX_AUSENCIA)


# ------------------------------------------------------------- persistencia ---

func reset_total() -> void:
	encargos.clear()
	evento = ""
	evento_t = 0.0
	Cfg.mala_mult = 1.0
	abono = 0
	prestigio = 0
	album = 0
	dia = 0
	racha_dias = 0
	semana = 0
	sem_meta = 0
	sem_prog = 0
	sem_cobrada = false
	dorada_total = 0
	ultimo = 0.0
	cambio.emit()


func guardar() -> void:
	ultimo = Time.get_unix_time_from_system()
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_var({
		"v": 1, "encargos": encargos, "abono": abono, "prestigio": prestigio,
		"album": album, "dia": dia, "racha_dias": racha_dias, "semana": semana,
		"sem_meta": sem_meta, "sem_prog": sem_prog, "sem_cobrada": sem_cobrada,
		"ultimo": ultimo, "dorada": dorada_total,
	})
	f.close()


func cargar() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d: Variant = f.get_var()
	f.close()
	if not (d is Dictionary):
		return
	encargos = d.get("encargos", [])
	abono = int(d.get("abono", 0))
	prestigio = int(d.get("prestigio", 0))
	album = int(d.get("album", 0))
	dia = int(d.get("dia", 0))
	racha_dias = int(d.get("racha_dias", 0))
	semana = int(d.get("semana", 0))
	sem_meta = int(d.get("sem_meta", 0))
	sem_prog = int(d.get("sem_prog", 0))
	sem_cobrada = bool(d.get("sem_cobrada", false))
	ultimo = float(d.get("ultimo", 0.0))
	dorada_total = int(d.get("dorada", 0))
