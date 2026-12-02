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
## El personaje es un conejo granjero: la "piel" es su pelaje.
const PIELES := [
	{ "name": "Nieve",     "color": Color(0.96, 0.95, 0.92) },
	{ "name": "Canela",    "color": Color(0.88, 0.68, 0.46) },
	{ "name": "Gris",      "color": Color(0.64, 0.64, 0.68) },
	{ "name": "Chocolate", "color": Color(0.48, 0.32, 0.21) },
	{ "name": "Carbon",    "color": Color(0.24, 0.23, 0.25) },
]
const CAMISETAS := [
	{ "name": "Cuadros",  "color": Color(0.84, 0.24, 0.22), "cost": 0 },
	{ "name": "Blanca",   "color": Color(0.95, 0.95, 0.93), "cost": 60 },
	{ "name": "Mostaza",  "color": Color(0.94, 0.72, 0.16), "cost": 120 },
	{ "name": "Menta",    "color": Color(0.46, 0.84, 0.66), "cost": 180 },
	{ "name": "Cielo",    "color": Color(0.42, 0.66, 0.96), "cost": 260 },
	{ "name": "Uva",      "color": Color(0.56, 0.32, 0.72), "cost": 380 },
]
const PETOS := [
	{ "name": "Vaquero",  "color": Color(0.28, 0.42, 0.66), "cost": 0 },
	{ "name": "Pana",     "color": Color(0.58, 0.40, 0.22), "cost": 100 },
	{ "name": "Oliva",    "color": Color(0.40, 0.46, 0.24), "cost": 160 },
	{ "name": "Rojo",     "color": Color(0.74, 0.18, 0.16), "cost": 240 },
	{ "name": "Rosa",     "color": Color(0.96, 0.56, 0.70), "cost": 340 },
]
const BOTAS := [
	{ "name": "Barro",    "color": Color(0.36, 0.24, 0.14), "cost": 0 },
	{ "name": "Verdes",   "color": Color(0.22, 0.52, 0.28), "cost": 80 },
	{ "name": "Amarillas","color": Color(0.98, 0.80, 0.16), "cost": 150 },
	{ "name": "Negras",   "color": Color(0.12, 0.12, 0.13), "cost": 220 },
]
## kind: forma que dibuja Personaje.gd.
const SOMBREROS := [
	{ "name": "Ninguno",  "kind": "",        "color": Color(0.80, 0.80, 0.80), "cost": 0 },
	{ "name": "Paja",     "kind": "paja",    "color": Color(0.93, 0.78, 0.36), "cost": 0 },
	{ "name": "Gorra",    "kind": "gorra",   "color": Color(0.90, 0.30, 0.18), "cost": 140 },
	{ "name": "Pañuelo",  "kind": "panuelo", "color": Color(0.30, 0.56, 0.92), "cost": 200 },
	{ "name": "Casco",    "kind": "casco",   "color": Color(0.98, 0.80, 0.12), "cost": 320 },
	{ "name": "Copa",     "kind": "copa",    "color": Color(0.16, 0.15, 0.17), "cost": 600 },
]
const OJOS := [
	{ "name": "Negros",   "color": Color(0.08, 0.07, 0.07) },
	{ "name": "Avellana", "color": Color(0.46, 0.30, 0.14) },
	{ "name": "Azules",   "color": Color(0.22, 0.50, 0.90) },
	{ "name": "Verdes",   "color": Color(0.24, 0.62, 0.34) },
	{ "name": "Rubi",     "color": Color(0.80, 0.16, 0.22) },
]
## Mechon de pelo sobre la frente, entre las orejas.
const PELOS := [
	{ "name": "Liso",     "kind": "",        "color": Color(0.80, 0.80, 0.80) },
	{ "name": "Mechon",   "kind": "mechon",  "color": Color(0.80, 0.80, 0.80) },
	{ "name": "Cresta",   "kind": "cresta",  "color": Color(0.80, 0.80, 0.80) },
	{ "name": "Rizos",    "kind": "rizos",   "color": Color(0.80, 0.80, 0.80) },
]
const BIGOTES := [
	{ "name": "Con bigotes", "color": Color(0.95, 0.95, 0.95) },
	{ "name": "Sin bigotes", "color": Color(0.80, 0.80, 0.80) },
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
var camiseta := 0
var peto := 0
var botas := 0
var sombrero := 1
var ojos := 0
var pelo := 1
var bigote := 0
var ropa2 := 1 | (1 << 8) | (1 << 16) | 3 << 24   ## bits: camisetas 0-7, petos 8-15, botas 16-23, sombreros 24-31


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
	camiseta = 0; peto = 0; botas = 0; sombrero = 1
	ojos = 0; pelo = 1; bigote = 0
	ropa2 = 1 | (1 << 8) | (1 << 16) | 3 << 24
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
	# Desde el conejo: ropa entera, sombrero y cara.
	for v in [camiseta, peto, botas, sombrero, ojos, pelo, bigote]:
		buf.append(v)
	var m := PackedByteArray(); m.resize(4); m.encode_u32(0, ropa2)
	buf.append_array(m)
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
	if buf.size() >= o + 22:
		camiseta = clampi(buf[o + 11], 0, CAMISETAS.size() - 1)
		peto = clampi(buf[o + 12], 0, PETOS.size() - 1)
		botas = clampi(buf[o + 13], 0, BOTAS.size() - 1)
		sombrero = clampi(buf[o + 14], 0, SOMBREROS.size() - 1)
		ojos = clampi(buf[o + 15], 0, OJOS.size() - 1)
		pelo = clampi(buf[o + 16], 0, PELOS.size() - 1)
		bigote = clampi(buf[o + 17], 0, BIGOTES.size() - 1)
		ropa2 = buf.decode_u32(o + 18) | 1 | (1 << 8) | (1 << 16) | 3 << 24
	changed.emit()


# ------------------------------------------------------------------ personaje ---

## kind: "manga" o "guante".
## Todo lo que se elige del personaje, en el orden de la pestaña.
const TIPOS := ["piel", "ojos", "pelo", "bigote", "sombrero", "camiseta", "peto", "botas", "manga", "guante"]
const TIPO_NOMBRE := { "piel": "Pelaje", "ojos": "Ojos", "pelo": "Pelo", "bigote": "Bigotes",
	"sombrero": "Sombrero", "camiseta": "Camiseta", "peto": "Peto", "botas": "Botas",
	"manga": "Manga", "guante": "Guantes" }


func catalogo(kind: String) -> Array:
	match kind:
		"piel": return PIELES
		"ojos": return OJOS
		"pelo": return PELOS
		"bigote": return BIGOTES
		"sombrero": return SOMBREROS
		"camiseta": return CAMISETAS
		"peto": return PETOS
		"botas": return BOTAS
		"manga": return MANGAS
		"guante": return GUANTES
	return []


func actual(kind: String) -> int:
	match kind:
		"piel": return piel
		"ojos": return ojos
		"pelo": return pelo
		"bigote": return bigote
		"sombrero": return sombrero
		"camiseta": return camiseta
		"peto": return peto
		"botas": return botas
		"manga": return manga
		"guante": return guante
	return 0


## Precio en monedas; 0 = de serie o libre (cara, pelaje).
func coste(kind: String, i: int) -> int:
	var item: Dictionary = catalogo(kind)[i]
	return int(item.get("cost", 0))


## Bit de compra de cada prenda; -1 = no se compra (libre).
func _bit(kind: String, i: int) -> Array:
	match kind:
		"manga": return [0, i]
		"guante": return [0, 8 + i]
		"camiseta": return [1, i]
		"peto": return [1, 8 + i]
		"botas": return [1, 16 + i]
		"sombrero": return [1, 24 + i]
	return [-1, 0]


func owns_ropa(kind: String, i: int) -> bool:
	var b := _bit(kind, i)
	match int(b[0]):
		0: return (ropa >> int(b[1])) & 1 == 1
		1: return (ropa2 >> int(b[1])) & 1 == 1
	return true


func unlock_ropa(kind: String, i: int) -> void:
	var b := _bit(kind, i)
	match int(b[0]):
		0: ropa |= 1 << int(b[1])
		1: ropa2 |= 1 << int(b[1])
	changed.emit()


func set_ropa(kind: String, i: int) -> void:
	var n := catalogo(kind).size()
	if n == 0:
		return
	i = clampi(i, 0, n - 1)
	match kind:
		"piel": piel = i
		"ojos": ojos = i
		"pelo": pelo = i
		"bigote": bigote = i
		"sombrero": sombrero = i
		"camiseta": camiseta = i
		"peto": peto = i
		"botas": botas = i
		"manga": manga = i
		"guante": guante = i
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
	for kind in ["sombrero", "camiseta", "peto", "botas", "manga", "guante"]:
		var lista := catalogo(kind)
		for i in lista.size():
			if not owns_ropa(kind, i):
				return [kind, i]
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
