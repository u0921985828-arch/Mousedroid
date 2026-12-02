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

var branch := PackedByteArray()     ## rama elegida por indice de herramienta
var skin := 0
var owned := 1                      ## mascara de skins compradas (bit i)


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
	changed.emit()


func to_bytes() -> PackedByteArray:
	_fit()
	var buf := PackedByteArray()
	buf.append_array(branch)
	buf.append(skin)
	buf.append(owned & 0xFF)
	return buf


func from_bytes(buf: PackedByteArray) -> void:
	_fit()
	if buf.size() < Cfg.TOOLS.size() + 2:
		return
	for i in Cfg.TOOLS.size():
		branch[i] = clampi(buf[i], 0, BRANCHES.size())
	skin = clampi(buf[Cfg.TOOLS.size()], 0, SKINS.size() - 1)
	owned = buf[Cfg.TOOLS.size() + 1] | 1
	changed.emit()
