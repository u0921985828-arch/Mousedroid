extends Node
## Constantes y tablas del juego. Autoload.
##
## La tabla de herramientas es la misma que la version HTML v29: el coste, la
## cadencia, el alcance y la carga definen toda la progresion. No se tocan sin
## volver a medir el tiempo de sector.

# --- Campo ------------------------------------------------------------------
const GRID := 6                       ## sectores por lado -> 36 sectores
const SECTORS := GRID * GRID
## Posicion del sol: unica fuente. Luz, sombras y el disco del cielo salen de aqui,
## asi que cada sombra cae en la direccion opuesta al sol.
const SUN_PITCH := -47.0               ## grados: altura del sol (negativo = mirando abajo)
const SUN_YAW := -38.0                 ## grados: acimut del sol alrededor de la finca
static func sun_rotation() -> Vector3:
	return Vector3(deg_to_rad(SUN_PITCH), deg_to_rad(SUN_YAW), 0.0)

const SECTOR_SIZE := 20.0             ## metros de lado de un sector
const FIELD_SIZE := GRID * SECTOR_SIZE
const CROPS_PER_SECTOR := 100
const CROPS_TOTAL := SECTORS * CROPS_PER_SECTOR   ## 3600

## Celda de la rejilla espacial. Con 2.5 m salen 8x8 celdas por sector, y la
## consulta del cono mas largo (8.4 m) toca como mucho 7x7 celdas.
const CELL := 2.5
const CELLS_PER_SIDE := int(SECTOR_SIZE / CELL)   ## 8
const CELLS_PER_SECTOR := CELLS_PER_SIDE * CELLS_PER_SIDE

# --- Economia ---------------------------------------------------------------
const COIN_PER_CROP := 1.8            ## medido en v29
const SECTOR_REWARD_MIN := 120           ## antes 40: el sector de borde no pagaba casi nada
const SECTOR_REWARD_MAX := 320

# --- Herramientas -----------------------------------------------------------
## nombre, coste, cadencia (zanahorias/s), alcance (m), carga, angulo del cono
const TOOLS := [
	{ "name": "Cepillo de dientes", "cost": 0,    "rate": 3.5,  "range": 2.7, "load": 8,   "cone": 26.0 },
	{ "name": "Cucharilla",         "cost": 45,   "rate": 6.0,  "range": 3.4, "load": 18,  "cone": 28.0 },
	{ "name": "Desplantador",       "cost": 190,  "rate": 9.0,  "range": 4.3, "load": 40,  "cone": 30.0 },
	{ "name": "Horca de mano",      "cost": 520,  "rate": 13.0, "range": 5.4, "load": 85,  "cone": 32.0 },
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

# --- Nombres de sector ------------------------------------------------------
const ROW_NAMES := ["Norte", "Alto", "Medio", "Bajo", "Sur", "Linde"]
const COL_NAMES := ["A", "B", "C", "D", "E", "F"]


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
	if not _fuentes.has("Ancha"):
		var f := FontFile.new()
		f.load_dynamic_font("res://fonts/Allo-Regular.otf")
		_fuentes["Ancha"] = f
	return _fuentes["Ancha"]


## Separacion extra entre letras, en pixeles de fuente.
const LETRA_EXTRA := 1

func fuente(peso: String) -> Font:
	if not _fuentes.has(peso):
		var base := FontFile.new()
		base.load_dynamic_font("res://fonts/Organize-%s.ttf" % peso)
		var f := FontVariation.new()
		f.base_font = base
		f.spacing_glyph = LETRA_EXTRA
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
	}
	for action: String in m:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code: int in m[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
	# Clic izquierdo tambien recolecta.
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("recolectar", mb)
	# Mando: A y gatillo derecho recogen, X vacia, Y mejoras, Start pausa.
	# B (ui_cancel de Godot) cierra lo abierto. Los sticks se leen en Player.
	var pad := {
		"recolectar": [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER],
		"vaciar": [JOY_BUTTON_X],
		"tienda": [JOY_BUTTON_Y],
		"pausa": [JOY_BUTTON_START, JOY_BUTTON_B],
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
