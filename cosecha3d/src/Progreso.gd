extends Node
## Progresion persistente: ramas de mejora por herramienta y skins del mango.
## Autoload. Lo que aqui vive se guarda junto a la partida (SaveGame v32).
##
## Cada herramienta admite UNA rama, elegida una vez y pagada en monedas. Las
## ramas no se apilan entre herramientas: cada una tiene su propia eleccion.

signal changed()

## Ramas: id 1..3. El id 0 es "sin rama".
const BRANCHES := [
	{ "name": "Velocidad", "icon": "rayo",  "desc": "+18 % cadencia" },
	{ "name": "Capacidad", "icon": "cesta", "desc": "+30 % carga" },
	{ "name": "Alcance",   "icon": "regla", "desc": "+12 % alcance, +4 grados de cono" },
]

## Skins del mango. cost en monedas; seeds_req = variedades distintas en el
## semillero (no se gastan, se desbloquean al tenerlas).
const SKINS := [
	{ "name": "Clasica",   "tint": Color(1.00, 1.00, 1.00), "cost": 0,   "seeds_req": 0 },
	{ "name": "Ambar",     "tint": Color(1.00, 0.78, 0.45), "cost": 150, "seeds_req": 0 },
	{ "name": "Menta",     "tint": Color(0.62, 1.00, 0.82), "cost": 300, "seeds_req": 0 },
	{ "name": "Violeta",   "tint": Color(0.82, 0.66, 1.00), "cost": 600, "seeds_req": 0 },
	{ "name": "Semillero", "tint": Color(1.00, 0.55, 0.55), "cost": 0,   "seeds_req": 5 },
]

## Personaje: lo que se ve de el en primera persona (mano y antebrazo).
## La piel es libre; manga y guante se compran con monedas o salen en la ruleta.
const PIELES := [
	{ "name": "Clara",    "color": Color(0.96, 0.80, 0.66) },
	{ "name": "Dorada",   "color": Color(0.92, 0.72, 0.56) },
	{ "name": "Canela",   "color": Color(0.76, 0.54, 0.38) },
	{ "name": "Morena",   "color": Color(0.56, 0.38, 0.26) },
	{ "name": "Oscura",   "color": Color(0.36, 0.24, 0.17) },
]
const MANGAS := [
	{ "name": "Vaquera",  "color": Color(0.30, 0.42, 0.60), "cost": 0 },
	{ "name": "Cuadros",  "color": Color(0.82, 0.22, 0.20), "cost": 80 },
	{ "name": "Huerta",   "color": Color(0.26, 0.60, 0.32), "cost": 120 },
	{ "name": "Girasol",  "color": Color(0.98, 0.78, 0.18), "cost": 200 },
	{ "name": "Lavanda",  "color": Color(0.58, 0.40, 0.80), "cost": 300 },
	{ "name": "Chicle",   "color": Color(0.98, 0.50, 0.72), "cost": 400 },
]
const GUANTES := [
	{ "name": "Sin guante", "color": Color(0, 0, 0, 0),           "cost": 0 },
	{ "name": "Cuero",      "color": Color(0.58, 0.38, 0.20),     "cost": 150 },
	{ "name": "Jardin",     "color": Color(0.36, 0.74, 0.36),     "cost": 250 },
	{ "name": "Naranja",    "color": Color(0.98, 0.52, 0.12),     "cost": 350 },
	{ "name": "Cielo",      "color": Color(0.26, 0.58, 0.95),     "cost": 500 },
]

## Ruleta diaria. peso = probabilidad relativa. Los colores son los gajos.
const PREMIOS := [
	{ "name": "50",       "kind": "coins",  "n": 50,   "peso": 22, "color": Color(0.98, 0.76, 0.18) },
	{ "name": "Semillas", "kind": "seeds",  "n": 5,    "peso": 14, "color": Color(0.42, 0.78, 0.30) },
	{ "name": "120",      "kind": "coins",  "n": 120,  "peso": 16, "color": Color(0.96, 0.46, 0.16) },
	{ "name": "x2 3 min", "kind": "boost",  "n": 180,  "peso": 12, "color": Color(0.30, 0.62, 0.95) },
	{ "name": "250",      "kind": "coins",  "n": 250,  "peso": 9,  "color": Color(0.90, 0.28, 0.36) },
	{ "name": "Ropa",     "kind": "ropa",   "n": 1,    "peso": 10, "color": Color(0.66, 0.42, 0.88) },
	{ "name": "Otra",     "kind": "respin", "n": 1,    "peso": 8,  "color": Color(0.20, 0.74, 0.70) },
	{ "name": "1000",     "kind": "coins",  "n": 1000, "peso": 3,  "color": Color(0.99, 0.88, 0.40) },
]

var branch := PackedByteArray()     ## rama elegida por indice de herramienta
var skin := 0
var owned := 1                      ## mascara de skins compradas (bit i)
var piel := 1
var manga := 0
var guante := 0
var ropa := 1 | (1 << 8)            ## bits 0..7 mangas, 8..15 guantes compradas
var spin_day := -1                  ## dia local de la ultima tirada
var racha := 0                      ## dias seguidos tirando
var tirada_extra := false           ## "Otra" concede una tirada mas hoy


func _ready() -> void:
	_fit()


func _fit() -> void:
	if branch.size() != Cfg.TOOLS.size():
		var b := PackedByteArray()
		b.resize(Cfg.TOOLS.size())
		for i in mini(branch.size(), b.size()):
			b[i] = branch[i]
		branch = b


## Coste de la rama de la herramienta lv: crece con la herramienta.
func branch_cost(lv: int) -> int:
	return 120 + 80 * lv


func branch_of(lv: int) -> int:
	_fit()
	return branch[lv]


func set_branch(lv: int, b: int) -> void:
	_fit()
	branch[lv] = clampi(b, 0, BRANCHES.size())
	changed.emit()


## Valor efectivo de una estadistica de la herramienta lv con su rama puesta.
## Claves: "rate", "range", "cone", "load".
func stat(lv: int, key: String) -> float:
	var t: Dictionary = Cfg.TOOLS[lv]
	var v := float(t[key])
	var b := branch_of(lv)
	if b == 1 and key == "rate":
		v *= 1.18
	elif b == 2 and key == "load":
		v *= 1.30
	elif b == 3 and key == "range":
		v *= 1.12
	elif b == 3 and key == "cone":
		v += 4.0
	return v


func owns(i: int) -> bool:
	if (owned >> i) & 1 == 1:
		return true
	var req: int = SKINS[i]["seeds_req"]
	return req > 0 and Seeds.distintas() >= req


func is_selected(i: int) -> bool:
	return skin == i


## Marca la skin i como comprada. El coste lo cobra quien llama (Main), que es
## quien tiene las monedas.
func unlock_skin(i: int) -> void:
	owned |= 1 << i
	changed.emit()


func use_skin(i: int) -> void:
	skin = i
	changed.emit()


func skin_tint() -> Color:
	return SKINS[skin]["tint"]


func reset() -> void:
	branch = PackedByteArray()
	_fit()
	skin = 0
	owned = 1
	piel = 1
	manga = 0
	guante = 0
	ropa = 1 | (1 << 8)
	spin_day = -1
	racha = 0
	tirada_extra = false
	changed.emit()


func to_bytes() -> PackedByteArray:
	_fit()
	var buf := PackedByteArray()
	buf.append_array(branch)
	buf.append(skin)
	buf.append(owned & 0xFF)
	# Desde el 2 dic: personaje y ruleta. Una partida vieja no los trae y se
	# queda con los valores de serie (from_bytes mira el tamaño).
	buf.append(piel)
	buf.append(manga)
	buf.append(guante)
	buf.append(ropa & 0xFF)
	buf.append((ropa >> 8) & 0xFF)
	var d := PackedByteArray(); d.resize(4); d.encode_s32(0, spin_day)
	buf.append_array(d)
	buf.append(mini(racha, 255))
	buf.append(1 if tirada_extra else 0)
	return buf


func from_bytes(buf: PackedByteArray) -> void:
	_fit()
	if buf.size() < Cfg.TOOLS.size() + 2:
		return
	for i in Cfg.TOOLS.size():
		branch[i] = clampi(buf[i], 0, BRANCHES.size())
	skin = clampi(buf[Cfg.TOOLS.size()], 0, SKINS.size() - 1)
	owned = buf[Cfg.TOOLS.size() + 1] | 1
	var o := Cfg.TOOLS.size() + 2
	if buf.size() >= o + 11:
		piel = clampi(buf[o], 0, PIELES.size() - 1)
		manga = clampi(buf[o + 1], 0, MANGAS.size() - 1)
		guante = clampi(buf[o + 2], 0, GUANTES.size() - 1)
		ropa = (buf[o + 3] | (buf[o + 4] << 8)) | 1 | (1 << 8)
		spin_day = buf.decode_s32(o + 5)
		racha = buf[o + 9]
		tirada_extra = buf[o + 10] == 1
	changed.emit()


# ------------------------------------------------------------------ personaje ---

## kind: "manga" o "guante".
func owns_ropa(kind: String, i: int) -> bool:
	var bit := i if kind == "manga" else 8 + i
	return (ropa >> bit) & 1 == 1


func unlock_ropa(kind: String, i: int) -> void:
	ropa |= 1 << (i if kind == "manga" else 8 + i)
	changed.emit()


func set_ropa(kind: String, i: int) -> void:
	match kind:
		"piel": piel = clampi(i, 0, PIELES.size() - 1)
		"manga": manga = clampi(i, 0, MANGAS.size() - 1)
		"guante": guante = clampi(i, 0, GUANTES.size() - 1)
	changed.emit()


func piel_color() -> Color:
	return PIELES[piel]["color"]


func manga_color() -> Color:
	return MANGAS[manga]["color"]


## Color de la mano: el guante si lo hay, si no la piel.
func mano_color() -> Color:
	return piel_color() if guante == 0 else GUANTES[guante]["color"]


## Primera prenda que aun no tienes (mangas y luego guantes), o "" si las
## tienes todas. Es el premio "Ropa" de la ruleta.
func ropa_sorpresa() -> Array:
	for i in MANGAS.size():
		if not owns_ropa("manga", i):
			return ["manga", i]
	for i in GUANTES.size():
		if not owns_ropa("guante", i):
			return ["guante", i]
	return []


# --------------------------------------------------------------------- ruleta ---

## Dia local (no UTC): la tirada se renueva a medianoche de quien juega.
static func hoy() -> int:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	return int(floor((Time.get_unix_time_from_system() + bias * 60.0) / 86400.0))


func puede_tirar(dia: int) -> bool:
	return spin_day != dia or tirada_extra


## Elige gajo segun los pesos.
func sortear(rng: RandomNumberGenerator) -> int:
	var total := 0
	for p in PREMIOS:
		total += int(p["peso"])
	var r := rng.randi_range(0, total - 1)
	for i in PREMIOS.size():
		r -= int(PREMIOS[i]["peso"])
		if r < 0:
			return i
	return 0


## Anota la tirada. La racha sube si ayer tambien se tiro; la tirada extra no
## cuenta como dia nuevo.
func anotar_tirada(dia: int) -> void:
	if spin_day == dia and tirada_extra:
		tirada_extra = false
	else:
		racha = racha + 1 if spin_day == dia - 1 else 1
		spin_day = dia
	changed.emit()


## Bono de racha sobre las monedas de la ruleta: +10 % por dia seguido, tope +60 %.
func racha_mult() -> float:
	return 1.0 + 0.1 * clampi(racha - 1, 0, 6)
