extends Node
## Ajustes del jugador: persisten en user://, aparte de la partida.
signal changed()

var sens := 1.0            ## multiplicador de sensibilidad de mirada
var colorblind := false    ## paleta de rarezas apta para daltonicos
var lefty := false         ## controles para zurdos (mano de movimiento a la derecha)
var text_scale := 1.0      ## 1.0, 1.25 o 1.5: escala de toda la interfaz, en vivo
var reduce_motion := false ## sin bob de camara ni balanceo de la herramienta
var invert_y := false      ## mirada vertical invertida (raton, dedo y mando)
var tercera := false       ## vista en tercera persona
var cultivo := 0            ## indice en Cfg.CULTIVOS: el que se cultiva
var musica := 2             ## 0 silencio, 1 baja, 2 normal, 3 alta
var efectos := 2            ## igual para los efectos de sonido
var zona := 1               ## triangulo de recogida: 0 nunca, 1 solo al recoger, 2 siempre
const PATH := "user://ajustes.dat"

func _ready() -> void:
	load_s()

func load_s() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	sens = clampf(f.get_float(), 0.3, 3.0)
	colorblind = f.get_8() == 1
	lefty = f.get_8() == 1
	# Campos añadidos despues: un fichero antiguo no los trae.
	if f.get_position() < f.get_length():
		text_scale = clampf(f.get_float(), 1.0, 1.5)
	if f.get_position() < f.get_length():
		reduce_motion = f.get_8() == 1
	if f.get_position() < f.get_length():
		invert_y = f.get_8() == 1
	if f.get_position() < f.get_length():
		tercera = f.get_8() == 1
	if f.get_position() < f.get_length():
		zona = clampi(f.get_8(), 0, 2)
	if f.get_position() < f.get_length():
		musica = clampi(f.get_8(), 0, 3)
	if f.get_position() < f.get_length():
		efectos = clampi(f.get_8(), 0, 3)
	if f.get_position() < f.get_length():
		cultivo = clampi(f.get_8(), 0, Cfg.CULTIVOS.size() - 1)
	cultivo = 0           # el juego es de zanahorias: los otros cultivos quedan como datos
	Assets.aplicar_cultivo(cultivo)
	f.close()

func save_s() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_float(sens); f.store_8(int(colorblind)); f.store_8(int(lefty))
	f.store_float(text_scale); f.store_8(int(reduce_motion)); f.store_8(int(invert_y))
	f.store_8(int(tercera))
	f.store_8(zona)
	f.store_8(musica)
	f.store_8(efectos)
	f.store_8(cultivo)
	f.close()

func musica_vol() -> float:
	return [0.0, 0.3, 0.55, 0.9][musica]


## Ajuste en decibelios de los efectos; -80 es silencio.
func efectos_db() -> float:
	return [-80.0, -9.0, 0.0, 4.0][efectos]

func apply() -> void:
	Assets.aplicar_cultivo(cultivo)
	changed.emit()
	save_s()
