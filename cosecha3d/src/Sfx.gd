extends Node
## Sonido generado en codigo. Autoload. Ni un .wav en el proyecto.
##
## Cuatro voces y un bucle. El bucle de succion es lo que hace que la
## recoleccion se sienta continua en vez de una ratafila de clics; estaba en
## la lista de ideas sin empezar de la version HTML.

const RATE := 22050

var _loop_player: AudioStreamPlayer
var _pop: AudioStreamWAV
var _coin: AudioStreamWAV
var _thud: AudioStreamWAV
var _fanfare: AudioStreamWAV
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _loop_want := 0.0
var _loop_level := 0.0
var _click: AudioStreamWAV
var _seeds_snd: AudioStreamWAV
var _paso_hierba: AudioStreamWAV
var _paso_grava: AudioStreamWAV
var _paso_tierra: AudioStreamWAV
var _salto: AudioStreamWAV
var _mala: AudioStreamWAV


func _ready() -> void:
	_pop = _make(0.085, _voice_pop)
	_coin = _make(0.230, _voice_coin)
	_thud = _make(0.180, _voice_thud)
	_fanfare = _make(0.900, _voice_fanfare)

	_click = _make(0.050, _voice_click)
	_seeds_snd = _make(0.420, _voice_seeds)
	_paso_hierba = _make(0.110, _voice_paso_hierba)
	_paso_grava = _make(0.090, _voice_paso_grava)
	_paso_tierra = _make(0.130, _voice_paso_tierra)
	_salto = _make(0.200, _voice_salto)
	_mala = _make(0.240, _voice_mala)

	_loop_player = AudioStreamPlayer.new()
	_loop_player.stream = _make(1.000, _voice_suction, true)
	_loop_player.volume_db = -60.0
	_loop_player.bus = "Master"
	add_child(_loop_player)
	_loop_player.play()

	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func _make(secs: float, voice: Callable, looping := false) -> AudioStreamWAV:
	var n := int(secs * RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var v: float = clampf(voice.call(t, secs), -1.0, 1.0)
		var s := int(v * 32000.0)
		buf.encode_s16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = buf
	if looping:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n - 1
	return w


# --------------------------------------------------------------------- voces ---

## Succion: ruido rosa aproximado mas dos rumores bajos batiendo. El bucle
## cierra en si mismo porque las frecuencias son multiplos enteros de 1 Hz.
func _voice_suction(t: float, _d: float) -> float:
	# Frecuencias enteras y modulacion periodica en 1 s: el bucle cierra sin
	# salto. Antes eran frecuencias no enteras y chasqueaba cada segundo.
	var fm := sin(TAU * 7.0 * t) * 1.6
	var noise := sin(TAU * 1766.0 * t + fm) * 0.5 \
		+ sin(TAU * 3762.0 * t - fm) * 0.3 \
		+ sin(TAU * 7517.0 * t + 2.0 * fm) * 0.2
	var rumble := sin(TAU * 62.0 * t) * 0.35 + sin(TAU * 87.0 * t) * 0.22
	var wobble := 0.80 + 0.20 * sin(TAU * 7.0 * t)
	return (noise * 0.34 + rumble) * wobble * 0.55


## Pop: barrido de tono hacia arriba con caida rapida. Es el "tap" de la
## zanahoria saliendo de la tierra.
func _voice_pop(t: float, d: float) -> float:
	var e := exp(-t / (d * 0.22))
	var f := 420.0 + 1500.0 * (t / d)
	var body := sin(TAU * f * t)
	var grit := sin(t * 9371.0) * 0.30
	return (body + grit) * e * 0.55


func _voice_coin(t: float, d: float) -> float:
	var e := exp(-t / (d * 0.30))
	var f := 880.0 if t < d * 0.28 else 1320.0
	return (sin(TAU * f * t) * 0.7 + sin(TAU * f * 2.0 * t) * 0.3) * e * 0.5


func _voice_thud(t: float, d: float) -> float:
	var e := exp(-t / (d * 0.20))
	var f := 150.0 * exp(-t * 6.0)
	return (sin(TAU * f * t) + sin(t * 3100.0) * 0.18) * e * 0.75


## Fanfarria de sector completo: arpegio mayor de cuatro notas.
func _voice_fanfare(t: float, d: float) -> float:
	var notes := [523.25, 659.25, 783.99, 1046.50]
	var step := d / notes.size()
	var i := mini(int(t / step), notes.size() - 1)
	var lt := t - i * step
	var e := exp(-lt / (step * 0.42)) * (1.0 - 0.25 * i)
	var f: float = notes[i]
	return (sin(TAU * f * lt) * 0.7 + sin(TAU * f * 2.0 * lt) * 0.22) * e * 0.48


## Clic de boton: un tick corto y agudo.
func _voice_click(t: float, d: float) -> float:
	return sin(TAU * 1900.0 * t) * exp(-t / (d * 0.25)) * 0.40


## Semillero: dos notas ascendentes, suaves.
func _voice_seeds(t: float, d: float) -> float:
	var f := 1568.0 if t < d * 0.5 else 2093.0
	return (sin(TAU * f * t) * 0.6 + sin(TAU * f * 1.5 * t) * 0.2) * exp(-t / (d * 0.35)) * 0.40


## Ruido determinista en -1..1: sin semilla de reloj, el sonido sale igual siempre.
func _ruido(t: float, k: float) -> float:
	return fposmod(sin(t * 9871.3 * k + k * 3.1) * 43758.5453, 1.0) * 2.0 - 1.0


## Paso sobre hierba: roce suave, ruido tapado por un golpe sordo.
func _voice_paso_hierba(t: float, d: float) -> float:
	var e := exp(-t / (d * 0.30))
	return (_ruido(t, 1.0) * 0.30 + sin(TAU * 95.0 * t) * 0.35) * e


## Paso sobre grava del patio: crujido mas seco y agudo.
func _voice_paso_grava(t: float, d: float) -> float:
	var e := exp(-t / (d * 0.22))
	return (_ruido(t, 2.0) * 0.55 + _ruido(t * 1.7, 3.0) * 0.25) * e


## Paso sobre la tierra labrada del campo: mate y sin brillo. El pie se hunde
## un poco en el surco, asi que no hay crujido agudo como en la grava ni roce
## de hojas como en la hierba: solo un golpe sordo y grave con algo de arena.
func _voice_paso_tierra(t: float, d: float) -> float:
	var e := exp(-t / (d * 0.26))
	# Cuerpo grave que cae: el terron cediendo bajo la bota.
	var f := 78.0 * exp(-t * 5.0) + 42.0
	var cuerpo := sin(TAU * f * t) * 0.52
	# Arena suelta, corta y apagada: se va mucho antes que el cuerpo.
	var arena := _ruido(t, 1.6) * 0.22 * exp(-t * 34.0)
	return (cuerpo + arena) * e


## Pieza podrida: un chapoteo blando, tono que cae con ruido humedo.
func _voice_mala(t: float, d: float) -> float:
	var f := 210.0 * exp(-t * 7.0) + 55.0
	var e := exp(-t / (d * 0.32))
	return (sin(TAU * f * t) * 0.55 + _ruido(t, 4.0) * 0.30 * exp(-t * 18.0)) * e


## Salto: un barrido ascendente corto.
func _voice_salto(t: float, d: float) -> float:
	var f := 220.0 + 520.0 * (t / d)
	return sin(TAU * f * t) * exp(-t / (d * 0.5)) * 0.35


# ------------------------------------------------------------------- control ---

func _process(dt: float) -> void:
	_loop_level = move_toward(_loop_level, _loop_want, dt * 4.0)
	_loop_player.volume_db = -60.0 if _loop_level < 0.02 else linear_to_db(_loop_level * 0.5)
	_loop_player.pitch_scale = 0.82 + _loop_level * 0.45


## El bucle no se para y se arranca: se abre y se cierra en volumen. Arrancar
## un AudioStreamPlayer por pulsacion daba un chasquido en cada toque.
func suction(level: float, vacio := false) -> void:
	_loop_want = clampf(level, 0.0, 1.0) * (1.0 if not vacio else 1.0)


func _shoot(st: AudioStreamWAV, pitch := 1.0, vol_db := 0.0) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = st
	p.pitch_scale = pitch
	p.volume_db = vol_db + Settings.efectos_db()
	p.play()


## vacio: variante de aspiradora (tono algo mas grave). Provisional: firma que pide el codigo nuevo.
func pop(n := 1, vacio := false) -> void:
	_shoot(_pop, randf_range(0.88, 1.18) * (0.85 if vacio else 1.0), -8.0 - maxf(0.0, (n - 1) * 1.5))


func coin() -> void:
	_shoot(_coin, randf_range(0.97, 1.05), -6.0)


func thud() -> void:
	_shoot(_thud, randf_range(0.95, 1.08), -4.0)


func fanfare() -> void:
	_shoot(_fanfare, 1.0, -3.0)


func click() -> void:
	_shoot(_click, randf_range(0.98, 1.04), -6.0)


## Entrega en el granero: un golpe grave con clic encima; mas zanahorias, mas fuerte.
func dump(n := 1) -> void:
	_shoot(_thud, randf_range(0.9, 1.0), -3.0 + minf(float(n) * 0.2, 4.0))
	_shoot(_click, randf_range(0.85, 0.95), -8.0)


func seeds() -> void:
	_shoot(_seeds_snd, 1.0, -5.0)

## Paso segun lo que se pisa. SUELO_HIERBA fuera, SUELO_TIERRA en el campo
## labrado, SUELO_GRAVA en el patio: pisar el surco sonaba a hierba, que es
## justo lo que no hay ahi.
const SUELO_HIERBA := 0
const SUELO_TIERRA := 1
const SUELO_GRAVA := 2

func paso(suelo := SUELO_HIERBA, corriendo := false) -> void:
	var pitch := randf_range(0.88, 1.12) * (1.12 if corriendo else 1.0)
	var st: AudioStreamWAV = [_paso_hierba, _paso_tierra, _paso_grava][suelo]
	# La tierra es mas sorda: pide algo mas de cuerpo para oirse igual de cerca.
	var vol := (-14.0 if not corriendo else -11.0) + (1.5 if suelo == SUELO_TIERRA else 0.0)
	_shoot(st, pitch, vol)


func salto() -> void:
	_shoot(_salto, randf_range(0.96, 1.05), -9.0)


## Aterrizaje: el golpe grave de siempre, mas flojo cuanto menos cae.
func aterriza(fuerza := 1.0) -> void:
	_shoot(_thud, randf_range(1.15, 1.3), -14.0 + clampf(fuerza, 0.0, 1.0) * 8.0)

## Una pieza mala entre las recogidas.
func mala() -> void:
	_shoot(_mala, randf_range(0.9, 1.1), -5.0)
