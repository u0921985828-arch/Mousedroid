extends Node
## Semillero: cada zanahoria recogida suelta una semilla de una variedad con
## su rareza. Las probabilidades estan estudiadas y suman 100. El jugador
## colecciona genetica mientras vacia el campo. Autoload.

signal changed()
signal rare_drop(variety: int)

const SELL_PRICE := [2, 6, 20, 70, 250]   ## monedas por semilla, segun rareza
const FUSE_NEED := 5                       ## duplicadas para subir una rareza

const RARITIES := ["Comun", "Poco comun", "Rara", "Epica", "Legendaria"]
const RARITY_COL := [
	Color(0.62, 0.66, 0.56), Color(0.47, 0.82, 0.36), Color(0.36, 0.66, 0.95),
	Color(0.72, 0.46, 0.96), Color(1.00, 0.80, 0.28)]
## Paleta apta para daltonicos (azul-naranja-amarillo, tonos distinguibles).
const RARITY_CB := [
	Color(0.60, 0.62, 0.66), Color(0.30, 0.55, 0.85), Color(0.95, 0.60, 0.15),
	Color(0.55, 0.30, 0.75), Color(0.95, 0.90, 0.25)]

func rarity_color(r: int) -> Color:
	return RARITY_CB[r] if Settings.colorblind else RARITY_COL[r]

## nombre, rareza (indice), probabilidad en % (suman 100)
const VARIEDADES := [
	{ "name": "Nantesa",      "rarity": 0, "prob": 34.0 },
	{ "name": "Chantenay",    "rarity": 0, "prob": 26.0 },
	{ "name": "Danvers",      "rarity": 1, "prob": 18.0 },
	{ "name": "Morada",       "rarity": 1, "prob": 10.0 },
	{ "name": "Blanca Lunar", "rarity": 2, "prob": 7.0 },
	{ "name": "Arcoiris",     "rarity": 2, "prob": 3.2 },
	{ "name": "Dorada Real",  "rarity": 3, "prob": 1.5 },
	{ "name": "Cristal",      "rarity": 4, "prob": 0.3 },
]

## Nombre de cada variedad segun el cultivo en juego (mismo orden que VARIEDADES).
const NOMBRES := {
	"zanahoria": ["Nantesa", "Chantenay", "Danvers", "Morada", "Blanca Lunar", "Arcoiris", "Dorada Real", "Cristal"],
	"patata": ["Monalisa", "Kennebec", "Red Pontiac", "Vitelotte", "Rosa de Gorbea", "Violeta Andina", "Dorada Real", "Cristal"],
	"tomate": ["Raf", "Pera", "Corazon de buey", "Kumato", "Cherry amarillo", "Cebra verde", "Dorado Real", "Cristal"],
	"pepino": ["Marketmore", "Holandes", "Armenio", "Limon", "Blanco", "Mini Persa", "Dorado Real", "Cristal"],
}

func nombre(i: int) -> String:
	var l: Array = NOMBRES.get(Cfg.cultivo()["id"], NOMBRES["zanahoria"])
	return String(l[i])


var found := PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _cum: Array[float] = []


func _ready() -> void:
	found.resize(VARIEDADES.size())
	_rng.randomize()
	var acc := 0.0
	for v in VARIEDADES:
		acc += float(v["prob"])
		_cum.append(acc)


## Tira n semillas y las suma a la coleccion.
func drop(n: int) -> void:
	var any_rare := -1
	for i in n:
		var r := _rng.randf() * _cum[_cum.size() - 1]
		var idx := 0
		while idx < _cum.size() - 1 and r > _cum[idx]:
			idx += 1
		found[idx] += 1
		if VARIEDADES[idx]["rarity"] >= 2 and found[idx] == 1:
			any_rare = idx                # primer hallazgo de algo raro
	changed.emit()
	if any_rare >= 0:
		rare_drop.emit(any_rare)


## Vende las duplicadas de la variedad i (deja 1 para la coleccion).
func sell(i: int) -> int:
	if found[i] <= 1:
		return 0
	var k := found[i] - 1
	found[i] = 1
	changed.emit()
	return k * int(SELL_PRICE[VARIEDADES[i]["rarity"]])


func can_fuse(i: int) -> bool:
	return found[i] >= FUSE_NEED and int(VARIEDADES[i]["rarity"]) < 4


## Funde FUSE_NEED duplicadas en 1 semilla de la rareza siguiente.
func fuse(i: int) -> int:
	if not can_fuse(i):
		return -1
	found[i] -= FUSE_NEED
	var target := _first_of_rarity(int(VARIEDADES[i]["rarity"]) + 1)
	if target >= 0:
		found[target] += 1
	changed.emit()
	return target


func _first_of_rarity(rar: int) -> int:
	for j in VARIEDADES.size():
		if int(VARIEDADES[j]["rarity"]) == rar:
			return j
	return -1


func total() -> int:
	var t := 0
	for c in found:
		t += c
	return t


## Bonus de cobro del semillero: cada variedad distinta suma un 2 %, hasta 8
## variedades (+16 %). Es el uso real de la coleccion: se aplica a toda paga.
const BONUS_PER_VARIETY := 0.02

func pay_mult() -> float:
	return 1.0 + BONUS_PER_VARIETY * mini(distintas(), 8)


func distintas() -> int:
	var d := 0
	for c in found:
		if c > 0:
			d += 1
	return d


func to_bytes() -> PackedByteArray:
	var buf := PackedByteArray()
	buf.resize(found.size() * 4)
	for i in found.size():
		buf.encode_u32(i * 4, found[i])
	return buf


func from_bytes(buf: PackedByteArray) -> void:
	found.resize(VARIEDADES.size())
	for i in found.size():
		found[i] = buf.decode_u32(i * 4) if (i + 1) * 4 <= buf.size() else 0
	changed.emit()
