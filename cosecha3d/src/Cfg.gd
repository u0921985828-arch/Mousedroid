extends Node
const SolScript := preload("res://src/Sol.gd")
## Constantes y tablas del juego. Autoload.
##
## La tabla de herramientas es la misma que la version HTML v29: el coste, la
## cadencia, el alcance y la carga definen toda la progresion. No se tocan sin
## volver a medir el tiempo de sector.

# --- Campo ------------------------------------------------------------------
const GRID := 15                      ## sectores por lado -> 225 sectores. Era 9: con las maquinas nuevas el campo de 81 se acababa en minutos.
const SECTORS := GRID * GRID
## Posicion del sol: unica fuente. Luz, sombras y el disco del cielo salen de aqui,
## asi que cada sombra cae en la direccion opuesta al sol.
## El angulo del sol ya no es una constante: sale de la hora, en src/Sol.gd.
## Esta es la hora con la que empieza la partida -- media mañana, con el sol
## bastante alto pero aun con sombra que se lea en el surco.
const HORA_INICIO := 9.5
## Minutos reales que dura el recorrido entero del sol, del alba al ocaso.
const MINUTOS_POR_DIA := 24.0

static func sun_rotation() -> Vector3:
	return SolScript.rotacion(HORA_INICIO)

const SECTOR_SIZE := 20.0             ## metros de lado de un sector
## Distancia a la que se dejan de dibujar las zanahorias de un sector. A 162
## triangulos la pieza, el campo entero son 1,84 M de triangulos por cuadro:
## mas de lo que traga un movil de gama media. Mas alla de esto la pieza mide
## dos pixeles y lo que se ve es el caballon, que si se dibuja siempre.
const CULL_DIST := 72.0
## Hasta aqui la zanahoria buena (162 triangulos); de ahi a CULL_DIST, la
## barata. Son los dos sectores de alrededor, que es lo que se pisa.
const LOD_DIST := 26.0
## Y hasta donde la zanahoria proyecta sombra. Es la mas corta de las tres a
## proposito: una zanahoria mide 11 cm y su sombra a 14 m son dos pixeles, pero
## el coste de meterla en el mapa de sombras es el mismo que el de un arbol.
## Lo que dibuja el relieve del campo es la sombra del caballon y la del
## jugador, no la de cada pieza suelta.
const SOMBRA_DIST := 14.0
const FIELD_SIZE := GRID * SECTOR_SIZE
const CROPS_PER_SECTOR := 140         ## 10 surcos de 14
const CROPS_TOTAL := SECTORS * CROPS_PER_SECTOR   ## 11340

## Celda de la rejilla espacial. Con 2.5 m salen 8x8 celdas por sector, y la
## consulta del cono mas largo (8.4 m) toca como mucho 7x7 celdas.
const CELL := 2.5
const CELLS_PER_SIDE := int(SECTOR_SIZE / CELL)   ## 8
const CELLS_PER_SECTOR := CELLS_PER_SIDE * CELLS_PER_SIDE

# --- Economia ---------------------------------------------------------------
## Medido en v29 con 100 cultivos por sector. Al pasar el sector a 140 surcos
## x pieza, un sector pagaba un 40 % mas sin que subiera ni un precio: todas
## las mejoras se abarataban de golpe. Se baja el pago por pieza para que un
## sector siga valiendo los 180 de diseño (140 x 1.29) en vez de tocar las
## cuatro tablas de precios.
const COIN_PER_CROP := 1.29
const SECTOR_PAGO := 180.0            ## lo que vale un sector entero, de diseño
const GRAVEDAD := 9.81                ## m/s2, la de verdad
const JUMP_SPEED := 4.1               ## m/s al saltar: 0,86 m de altura con g = 9,81 (v2 / 2g)
const CONTROL_AIRE := 0.28            ## en el aire casi no se frena ni se gira: hay inercia
const V_TERMINAL := 30.0              ## una caida larga no acelera para siempre
## --- Cultivos como datos ---------------------------------------------------
## Un cultivo es una fila de esta tabla: como se ve (forma y colores), cuanto
## pesa cada pieza, como se llama y cuanto paga respecto a la base. El resto
## del juego no sabe cual es; lo pregunta con cultivo(), kg() y plural().
## formas: "raiz" (zanahoria, Assets), "tuberculo", "fruto", "alargado".
const CULTIVOS := [
	{ "id": "zanahoria", "nombre": "Zanahoria", "plural": "zanahorias", "kg": 0.11, "pago": 1.00, "mala": 0.04,
		"forma": "raiz", "icono": "carrot",
		"color": Color(0.886, 0.404, 0.102), "color_oscuro": Color(0.541, 0.235, 0.055), "hoja": Color(0.33, 0.60, 0.18) },
	{ "id": "patata", "nombre": "Patata", "plural": "patatas", "kg": 0.20, "pago": 0.85, "mala": 0.05,
		"forma": "tuberculo", "icono": "patata",
		"color": Color(0.84, 0.69, 0.45), "color_oscuro": Color(0.60, 0.44, 0.27), "hoja": Color(0.24, 0.48, 0.17) },
	{ "id": "tomate", "nombre": "Tomate", "plural": "tomates", "kg": 0.15, "pago": 1.30, "mala": 0.06,
		"forma": "fruto", "icono": "tomate",
		"color": Color(0.90, 0.20, 0.14), "color_oscuro": Color(0.62, 0.09, 0.07), "hoja": Color(0.27, 0.52, 0.19) },
	{ "id": "pepino", "nombre": "Pepino", "plural": "pepinos", "kg": 0.35, "pago": 1.10, "mala": 0.04,
		"forma": "alargado", "icono": "pepino",
		"color": Color(0.43, 0.62, 0.22), "color_oscuro": Color(0.15, 0.40, 0.14), "hoja": Color(0.22, 0.46, 0.16) },
]


static func cultivo() -> Dictionary:
	return CULTIVOS[clampi(Settings.cultivo, 0, CULTIVOS.size() - 1)]


## Peso medio de una pieza del cultivo en uso: lo que marca la bascula.
static func kg() -> float:
	return float(cultivo()["kg"])


## Para la sonda: pagos y entregas exactos, sin azar.
static var sin_malas := false
## Lo pone Metas: la plaga de moscas multiplica la probabilidad de mala.
static var mala_mult := 1.0


## Probabilidad de que una pieza salga mala (podrida, golpeada, pasada).
static func prob_mala() -> float:
	if sin_malas:
		return 0.0
	return float(cultivo()["mala"]) * mala_mult


## De n piezas, cuantas salen malas. Binomial por tirada: n llega a unos
## cientos como mucho por entrega, asi que no hace falta aproximar.
static func tirar_malas(n: int, factor := 1.0) -> int:
	var p := prob_mala() * factor
	var k := 0
	for i in n:
		if randf() < p:
			k += 1
	return k


static func plural() -> String:
	return String(cultivo()["plural"])
const SECTOR_REWARD_MIN := 120           ## antes 40: el sector de borde no pagaba casi nada
const SECTOR_REWARD_MAX := 320

# --- Herramientas -----------------------------------------------------------
## nombre, coste, cadencia (zanahorias/s), alcance (m), carga, angulo del cono
const TOOLS := [
	{ "name": "Manos",              "cost": 0,    "rate": 3.5,  "range": 2.7, "load": 8,   "cone": 26.0 },
	{ "name": "Desplantador",       "cost": 45,   "rate": 6.0,  "range": 3.4, "load": 18,  "cone": 28.0 },
	{ "name": "Horca de mano",      "cost": 190,  "rate": 9.0,  "range": 4.3, "load": 40,  "cone": 30.0 },
	{ "name": "Azadilla",          "cost": 520,  "rate": 13.0, "range": 5.4, "load": 85,  "cone": 32.0 },
	{ "name": "Aspirador de huerta","cost": 1300, "rate": 18.0, "range": 6.8, "load": 180, "cone": 35.0 },
	{ "name": "Recolector LSD-9",   "cost": 3000, "rate": 26.0, "range": 8.4, "load": 400, "cone": 38.0 },
]

## De cerca limpia aunque no apuntes justo: dentro de este radio el cono no
## importa. Escala con el alcance para que las herramientas grandes barran.
const CLOSE_CLEAN := 0.42

# --- Jugador ----------------------------------------------------------------
const WALK_SPEED := 4.6
const RUN_SPEED := 7.4
const ACCEL := 11.0
const FRICTION := 14.0
const EYE_HEIGHT := 1.62
const LOOK_SENS_TOUCH := 0.22
const LOOK_SENS_MOUSE := 0.12
const PITCH_LIMIT := 1.35

# --- Deposito ---------------------------------------------------------------
const DUMP_RADIUS := 6.0              ## distancia a la que se vacia en el granero

# --- Patio de la granja -----------------------------------------------------
## El granero, las plantas de procesado y la cochera viven en un patio fuera
## de la valla, al sur. Se entra por una portera en la linde: el campo queda
## para cultivar y el patio para trabajar lo cosechado.
const PORT_Z := 40.0                   ## portillo de la valla oeste: la salida al monte
const PORT_HALF := 2.6
const GATE_X := -10.0                  ## eje de la portera
const GATE_HALF := 4.6                 ## media luz: pasa el tramo central del cabezal (7,2 m); las alas se pliegan
const YARD_X0 := -52.0
const YARD_X1 := 34.0
## El patio sigue pegado a la valla: se desplaza lo que el campo crece sobre 6x6.
const PATIO_DZ := -(GRID - 6) * SECTOR_SIZE * 0.5
const YARD_Z1 := -102.0 + PATIO_DZ      ## fondo del patio
const GRANERO_POS := Vector3(-10.0, 0.0, -76.0 + PATIO_DZ)
const ALMACEN := 1200                  ## zanahorias que caben en el granero

## Maquinas de recoleccion. Se compran en orden, una de cada. Trabajan solas:
## eligen un sector asignado, lo recorren surco a surco y descargan en el
## granero. filas = surcos que cubre de una pasada; vel en m/s; tolva = carga.
##
## Son el SIGUIENTE ESCALON de las herramientas de mano, no una escalera aparte:
## la primera ya supera a la ultima herramienta (Recolector LSD-9) en ancho de
## barrido, ritmo y carga, incluso con su rama de mejora puesta, y cada una
## supera a la anterior en las tres cosas y en precio. Cuatro numeros en la
## misma unidad: ancho (m), ritmo (piezas/s), carga/tolva (piezas) y coste.
## La Probe lo comprueba: no se retoca una tabla sin pasar por ahi.
## Con 10 surcos por sector, 10 filas es el tope: la ultima limpia un sector
## entero de una pasada.
const MAQUINAS := [
	{ "name": "Cosechadora de 7 filas",   "cost": 6500,  "filas": 7,  "vel": 5.0, "tolva": 600 },
	{ "name": "Autopropulsada de 8 filas", "cost": 12000, "filas": 8,  "vel": 5.3, "tolva": 800 },
	{ "name": "Autonoma de 9 filas",      "cost": 22000, "filas": 9,  "vel": 5.6, "tolva": 1000 },
	{ "name": "Autonoma XL de 10 filas",  "cost": 40000, "filas": 10, "vel": 6.0, "tolva": 1200 },
]
## Separacion entre surcos (m): (SECTOR_SIZE - 2 * Field.MARGEN) / (Field.FILAS - 1).
## La Probe comprueba que sigue siendo la de Field.
const PASO_SURCO := 1.8
## Piezas por metro de surco que recoge un cabezal al pasar (14 por 16,2 m).
const PIEZAS_POR_M := 0.9


## Ancho de barrido de una herramienta de mano a su alcance maximo: el cono
## abierto `cone` grados a cada lado. Es lo que se compara con una maquina.
static func tool_ancho(i: int) -> float:
	var t: Dictionary = TOOLS[i]
	return 2.0 * float(t["range"]) * sin(deg_to_rad(float(t["cone"])))


## Ancho del cabezal de una maquina (m).
static func maq_ancho(i: int) -> float:
	return float(MAQUINAS[i]["filas"]) * PASO_SURCO


## Ritmo sostenido de una maquina (piezas/s), en la unidad de la cadencia de mano.
static func maq_ritmo(i: int) -> float:
	var m: Dictionary = MAQUINAS[i]
	return float(m["filas"]) * float(m["vel"]) * PIEZAS_POR_M

## Plantas de procesado. Toman zanahorias del granero a su ritmo (ud/s) y
## pagan `extra` monedas mas por cada una, encima de lo cobrado al entregar.
const PLANTAS := [
	{ "name": "Lavadero",         "cost": 1200,  "extra": 1.0, "ritmo": 2.0, "icon": "gota" },
	{ "name": "Envasadora",       "cost": 3200,  "extra": 2.0, "ritmo": 3.0, "icon": "caja" },
	{ "name": "Planta de zumos",  "cost": 8000,  "extra": 3.5, "ritmo": 4.0, "icon": "vaso" },
	{ "name": "Deshidratadora",   "cost": 18000, "extra": 5.5, "ritmo": 5.0, "icon": "sol" },
]
## Sin plantas, el mayorista se lleva lo almacenado a granel (ya cobrado).
const GRANEL_RITMO := 3.0
## Parcelas de las plantas en el patio (centro de la solera) y su giro.
const PARCELAS := [
	Vector3(-29.0, 0.0, -72.0 + PATIO_DZ),
	Vector3(-29.0, 0.0, -90.0 + PATIO_DZ),
	Vector3(9.0, 0.0, -92.0 + PATIO_DZ),
	Vector3(24.0, 0.0, -92.0 + PATIO_DZ),
]


## Dentro del patio (sin contar la portera).
static func in_yard(p: Vector3) -> bool:
	return p.x >= YARD_X0 and p.x <= YARD_X1 and p.z <= -(FIELD_SIZE * 0.5 + 3.0) and p.z >= YARD_Z1

## Que se esta pisando, para el sonido del paso: 0 hierba, 1 tierra labrada,
## 2 grava del patio. Los numeros son los de Sfx.SUELO_*.
static func suelo_en(p: Vector3) -> int:
	if in_yard(p):
		return 2
	var half := FIELD_SIZE * 0.5
	if absf(p.x) <= half and absf(p.z) <= half:
		return 1
	return 0


# --- Nombres de sector ------------------------------------------------------
## Una entrada por fila y por columna de GRID (15): con seis se salia de rango
## en cuanto el campo paso de 6 a 9 sectores por lado.
const ROW_NAMES := ["Norte", "Alto", "Medio", "Bajo", "Centro", "Vega", "Sur", "Linde", "Raya",
	"Loma", "Umbria", "Solana", "Cañada", "Ribera", "Cabo"]
const COL_NAMES := ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O"]


func sector_name(s: int) -> String:
	return "%s-%s%d" % [ROW_NAMES[s / GRID], COL_NAMES[s % GRID], (s % GRID) + 1]


## Centro en el mundo del sector s. El campo esta centrado en el origen.
func sector_center(s: int) -> Vector3:
	var half := FIELD_SIZE * 0.5 - SECTOR_SIZE * 0.5
	return Vector3((s % GRID) * SECTOR_SIZE - half, 0.0, (s / GRID) * SECTOR_SIZE - half)


## Sector que contiene un punto, o -1 si cae fuera del campo.
func sector_at(p: Vector3) -> int:
	var half := FIELD_SIZE * 0.5
	var cx := int(floor((p.x + half) / SECTOR_SIZE))
	var cz := int(floor((p.z + half) / SECTOR_SIZE))
	if cx < 0 or cx >= GRID or cz < 0 or cz >= GRID:
		return -1
	return cz * GRID + cx


## Recompensa del sector s: crece hacia el centro del campo para que el
## Departamento tenga algo que ofrecer mas alla del primer anillo.
func sector_reward(s: int) -> int:
	var gx := float(s % GRID)
	var gz := float(s / GRID)
	var c := (GRID - 1) * 0.5
	# Anillo de Chebyshev: en 6x6 vale 0,5 (los cuatro del centro), 1,5 y 2,5.
	# Hay que remapear por anillo, no por distancia cruda: dividiendo por c el
	# sector mas central daba 0,8 y la recompensa se quedaba en 219 de 320.
	var ring := maxf(absf(gx - c), absf(gz - c))
	var rings := c                                          # 2,5 en 6x6
	var t := clampf((rings - ring) / (rings - 0.5), 0.0, 1.0)
	return int(round(lerpf(SECTOR_REWARD_MIN, SECTOR_REWARD_MAX, t * t)))


## Los cuatro vecinos ortogonales de un sector.
func neighbours(s: int) -> Array[int]:
	var out: Array[int] = []
	var gx := s % GRID
	var gz := s / GRID
	if gx > 0: out.append(s - 1)
	if gx < GRID - 1: out.append(s + 1)
	if gz > 0: out.append(s - GRID)
	if gz < GRID - 1: out.append(s + GRID)
	return out


var _fuentes := {}

## Peso concreto de Organize (Regular, Medium, Bold, Black). Organize no trae
## cursiva, asi que no hay variante inclinada: no se inventa una.
## Allo Regular: caracteres mas anchos que Organize (unas 1,6 veces), para
## frases largas que tienen que leerse de corrido: avisos, pistas, encargos.
## Cifras compactas para el HUD: 950, 12.4K, 124K, 1.2M. Nunca mas de 4 caracteres
## de digitos en pantalla, que es lo que cabe en la cabecera de un movil.
static func fmt_num(n: int) -> String:
	var a := absi(n)
	if a < 1000:
		return str(n)
	if a < 100000:
		return ("%.1fK" % (n / 1000.0)).replace(".0K", "K")
	if a < 1000000:
		return "%dK" % roundi(n / 1000.0)
	return ("%.1fM" % (n / 1000000.0)).replace(".0M", "M")


func fuente_ancha() -> Font:
	return fuente("Regular")


## Tipografia de la interfaz: la sans del sistema en pesos REALES (Segoe UI
## en Windows, Roboto en Android, SF en Mac). Engrosar una cara por codigo
## emborrona los filos; un peso de verdad sale nitido a cualquier escala.
## Si el sistema no tiene ninguna, cae en la integrada del motor.
const PESOS := {"Regular": 400, "Medium": 500, "Bold": 600, "Black": 700}
const FAMILIAS := ["Inter", "Segoe UI Variable Text", "Segoe UI", "Roboto",
	"SF Pro Text", "Helvetica Neue", "Noto Sans", "Arial"]
var _sans: Font

func fuente(peso: String) -> Font:
	if not _fuentes.has(peso):
		if _sans == null:
			_sans = ThemeDB.get_default_theme().default_font
			if _sans == null:
				_sans = ThemeDB.fallback_font
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(FAMILIAS)
		sf.font_weight = int(PESOS.get(peso, 400))
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sf.hinting = TextServer.HINTING_LIGHT
		sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		sf.allow_system_fallback = true
		sf.fallbacks = [_sans]
		# Cifras de ancho fijo: un contador que cambia no baila.
		var f := FontVariation.new()
		f.base_font = sf
		var ts := TextServerManager.get_primary_interface()
		f.opentype_features = {ts.name_to_tag("tnum"): 1}
		_fuentes[peso] = f
	return _fuentes[peso]


func _ready() -> void:
	_setup_input()
	# Organize como fuente de todo el juego: el fallback del tema la usa en cada
	# control que no declare la suya (etiquetas, botones, campos).
	ThemeDB.fallback_font = fuente("Regular")
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)


## El mapa de entrada se construye en codigo: asi no hay recursos que importar
## y el proyecto sigue siendo solo scripts.
func _setup_input() -> void:
	var m := {
		"adelante": [KEY_W, KEY_UP],
		"atras": [KEY_S, KEY_DOWN],
		"izquierda": [KEY_A, KEY_LEFT],
		"derecha": [KEY_D, KEY_RIGHT],
		"correr": [KEY_SHIFT],
		"recolectar": [KEY_SPACE, KEY_E],
		"vaciar": [KEY_Q],
		"plantar_deposito": [KEY_F],
		"tienda": [KEY_TAB],
		"calidad": [KEY_F5],
		"pausa": [KEY_ESCAPE],
		"vista": [KEY_V],
		"saltar": [KEY_X],
		"subir": [KEY_G],
	}
	for action: String in m:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code: int in m[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
	# El clic izquierdo NO va en el mapa: solo recoge con el raton capturado
	# (lo decide Player.harvesting), o un clic en la interfaz recogeria.
	# Mando: A y gatillo derecho recogen, X vacia, Y mejoras, Start pausa.
	# B (ui_cancel de Godot) cierra lo abierto. Los sticks se leen en Player.
	var pad := {
		"recolectar": [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER],
		"vaciar": [JOY_BUTTON_X],
		"saltar": [JOY_BUTTON_LEFT_SHOULDER],
		"subir": [JOY_BUTTON_DPAD_UP],
		"tienda": [JOY_BUTTON_Y],
		"pausa": [JOY_BUTTON_START, JOY_BUTTON_B],
		"correr": [JOY_BUTTON_LEFT_STICK],
	}
	for action: String in pad:
		for btn: int in pad[action]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = btn
			InputMap.action_add_event(action, jb)
	var trig := InputEventJoypadMotion.new()
	trig.axis = JOY_AXIS_TRIGGER_RIGHT
	trig.axis_value = 1.0
	InputMap.action_add_event("recolectar", trig)
