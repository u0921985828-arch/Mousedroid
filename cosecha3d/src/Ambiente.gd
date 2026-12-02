extends Node
## Musica y sonido ambiente, todo sintetizado en codigo como Sfx.gd: ni un
## archivo de audio. Sin class_name (ver Build.gd): Main lo carga con preload.
##
## Musica: tres canciones (manana, siesta, feria). Cada una se compone con
## una semilla fija -- progresion de acordes, bajo, colchon y melodia en
## pentatonica -- y se renderiza UNA vez en un hilo aparte, porque sintetizar
## veinte segundos muestra a muestra en GDScript cuesta y no debe parar el
## juego. Suena cada cancion dos vueltas y pasa a la siguiente con fundido.
##
## Ambiente: viento en bucle, pios de los pajaros desde donde estan, zumbido
## de cada mosca (lo pone Mosca.gd con su propio reproductor 3D) y cacareo de
## las gallinas.

const RATE := 22050

## Cancion: nombre, tempo, tonica (Hz), grados de los acordes (semitonos
## sobre la tonica) y caracter de la melodia.
const CANCIONES := [
	{ "name": "Mañana en la huerta", "bpm": 92.0,  "root": 261.63, "acordes": [0, 7, 9, 5],  "semilla": 11, "densidad": 0.62, "brillo": 1.0 },
	{ "name": "Siesta bajo el olmo", "bpm": 70.0,  "root": 174.61, "acordes": [0, 4, 5, 7],  "semilla": 23, "densidad": 0.42, "brillo": 0.7 },
	{ "name": "Feria del pueblo",    "bpm": 112.0, "root": 196.00, "acordes": [0, 5, 7, 0],  "semilla": 37, "densidad": 0.78, "brillo": 1.2 },
]
const PENTA := [0, 2, 4, 7, 9, 12, 14, 16]

var musica_vol := 0.55
var _musica: AudioStreamPlayer
var _musica_b: AudioStreamPlayer       ## el segundo, para el fundido
var _viento: AudioStreamPlayer
var _hechas: Array[AudioStreamWAV] = []
var _tarea := -1
var _render_i := 0
var _render_buf: PackedByteArray
var _actual := -1
var _vueltas := 0.0
var _fundido := 0.0

var _pio: Array[AudioStreamWAV] = []
var _cacareo: AudioStreamWAV
var _pio_t := 3.0
var _pool3d: Array[AudioStreamPlayer3D] = []
var _next3d := 0
var fauna: Node                        ## para sacar la posicion de los pajaros
var zumbido: AudioStreamWAV            ## bucle de la mosca (lo usa Mosca.gd)
var gallinas: Array = []
var pasto: Array = []                  ## vacas y caballos de fuera de la valla
var _muu: AudioStreamWAV
var _relincho: AudioStreamWAV


func _ready() -> void:
	_musica = AudioStreamPlayer.new()
	_musica_b = AudioStreamPlayer.new()
	for p in [_musica, _musica_b]:
		p.volume_db = -80.0
		add_child(p)
	_viento = AudioStreamPlayer.new()
	_viento.stream = _hacer(4.0, _voz_viento, true)
	_viento.volume_db = -24.0
	add_child(_viento)
	_viento.play()
	for k in 3:
		var f0 := 2600.0 + k * 700.0
		_pio.append(_hacer(0.32, func(t: float, d: float) -> float: return _voz_pio(t, d, f0, k), false))
	_cacareo = _hacer(0.45, _voz_cacareo, false)
	_muu = _hacer(1.3, _voz_muu, false)
	_relincho = _hacer(1.0, _voz_relincho, false)
	zumbido = _hacer(1.0, _voz_zumbido, true)
	for i in 6:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_distance = 60.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_pool3d.append(p)
	_lanzar_render()


# --------------------------------------------------------------- sintesis ---

func _hacer(secs: float, voz: Callable, bucle: bool) -> AudioStreamWAV:
	var n := int(secs * RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in n:
		var v: float = clampf(voz.call(float(i) / RATE, secs), -1.0, 1.0)
		buf.encode_s16(i * 2, int(v * 30000.0))
	return _wav(buf, bucle)


func _wav(buf: PackedByteArray, bucle: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = buf
	if bucle:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size() / 2 - 1
	return w


## Viento: rumor de frecuencias enteras con soplos lentos (cierra en 4 s).
func _voz_viento(t: float, _d: float) -> float:
	var sopla := 0.55 + 0.45 * sin(TAU * 0.25 * t) * sin(TAU * 0.5 * t + 1.0)
	var r := sin(TAU * 97.0 * t + sin(TAU * 3.0 * t) * 2.0) * 0.30 \
		+ sin(TAU * 151.0 * t + sin(TAU * 5.0 * t) * 3.0) * 0.22 \
		+ sin(TAU * 233.0 * t - sin(TAU * 2.0 * t) * 4.0) * 0.16 \
		+ sin(TAU * 389.0 * t + sin(TAU * 7.0 * t) * 5.0) * 0.10
	return r * sopla * 0.5


## Pio: dos o tres silbidos que suben y bajan, como un gorrion.
func _voz_pio(t: float, d: float, f0: float, k: int) -> float:
	var notas := 2 + k % 2
	var paso := d / notas
	var i := mini(int(t / paso), notas - 1)
	var lt := t - i * paso
	var u := lt / paso
	var env := sin(PI * clampf(u * 1.2, 0.0, 1.0)) * exp(-u * 2.0)
	var f := f0 * (1.0 + 0.35 * sin(PI * u) * (1.0 if i % 2 == 0 else -0.6))
	return sin(TAU * f * lt) * env * 0.5


## Zumbido de mosca: diente de sierra a 190 Hz (frecuencias enteras: el bucle
## de 1 s cierra sin chasquido) con el batido de las alas encima.
func _voz_zumbido(t: float, _d: float) -> float:
	var v := 0.0
	for h in range(1, 7):
		v += sin(TAU * 190.0 * h * t + sin(TAU * 11.0 * t) * 0.4) / h
	var bate := 0.75 + 0.25 * sin(TAU * 23.0 * t)
	return v * bate * 0.28


## Cacareo: tres golpes nasales que bajan de tono.
## Mugido: tono grave con vibrato lento y caida al final.
func _voz_muu(t: float, d: float) -> float:
	var f := 118.0 - 16.0 * (t / d) + sin(t * 31.0) * 3.0
	var e := sin(clampf(t / d, 0.0, 1.0) * PI) * 0.9
	return (sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.0 * t) * 0.3 + sin(TAU * f * 3.0 * t) * 0.12) * e * 0.5


## Relincho: barrido agudo que cae, con temblor.
func _voz_relincho(t: float, d: float) -> float:
	var u := t / d
	var f := (1100.0 - 650.0 * u) * (1.0 + sin(t * 46.0) * 0.04)
	var e := sin(clampf(u, 0.0, 1.0) * PI) * 0.8
	return (sin(TAU * f * t) * 0.5 + sin(TAU * f * 2.0 * t) * 0.25) * e * 0.42


func _voz_cacareo(t: float, _d: float) -> float:
	var paso := 0.13
	var i := int(t / paso)
	var lt := t - i * paso
	var env := exp(-lt * 22.0) * (1.0 - 0.2 * i)
	var f := 620.0 - 90.0 * i + 80.0 * exp(-lt * 40.0)
	var v := sin(TAU * f * lt) + 0.5 * sin(TAU * f * 2.0 * lt) + 0.35 * sin(TAU * f * 3.0 * lt)
	return clampf(v, -1.4, 1.4) * env * 0.35


# ----------------------------------------------------------------- musica ---

func _lanzar_render() -> void:
	if _render_i >= CANCIONES.size():
		return
	_tarea = WorkerThreadPool.add_task(_render.bind(_render_i), false, "Musica")


## Compone y sintetiza una cancion en un hilo. Solo toca datos propios y
## deja el resultado en _render_buf; el hilo principal hace el AudioStreamWAV.
func _render(ci: int) -> void:
	var c: Dictionary = CANCIONES[ci]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["semilla"])
	var bpm: float = c["bpm"]
	var negra := 60.0 / bpm
	var compas := negra * 4.0
	var acordes: Array = c["acordes"]
	var root: float = c["root"]
	var compases := 8
	var total := compas * compases
	var n := int(total * RATE)
	var mix := PackedFloat32Array()
	mix.resize(n)
	var brillo: float = c["brillo"]
	for b in compases:
		var grado: int = acordes[b % acordes.size()]
		var t0 := b * compas
		var f_acorde := root * pow(2.0, grado / 12.0)
		# Colchon: triada mayor/menor suave con ataque lento.
		var tercera := 4 if grado in [0, 5, 7] else 3
		for semi in [0, tercera, 7]:
			_nota(mix, t0, compas, f_acorde * pow(2.0, semi / 12.0) * 0.5, 0.055, 0.35, 0.0, 0.3)
		# Bajo: tonica en el 1 y quinta en el 3.
		_nota(mix, t0, negra * 1.8, f_acorde * 0.25, 0.20, 0.01, 1.0, 0.0)
		_nota(mix, t0 + negra * 2.0, negra * 1.8, f_acorde * 0.25 * 1.4983, 0.16, 0.01, 1.0, 0.0)
		# Melodia: corcheas en pentatonica, con silencios.
		for s in 8:
			if rng.randf() > float(c["densidad"]):
				continue
			var semi: int = PENTA[rng.randi() % PENTA.size()]
			var f := root * 2.0 * pow(2.0, semi / 12.0)
			var dur := negra * 0.5 * (2.0 if rng.randf() < 0.25 else 1.0)
			_nota(mix, t0 + s * negra * 0.5, dur, f, 0.13 * brillo, 0.005, 2.2, 0.15 * brillo)
		# Sonajero en los contratiempos de la feria.
		if bpm > 100.0:
			for s in 4:
				_ruido(mix, t0 + (s + 0.5) * negra, 0.05, 0.05)
	# A 16 bits, con un limitador suave.
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in n:
		var v := mix[i]
		v = v / (1.0 + absf(v))
		buf.encode_s16(i * 2, int(clampf(v * 1.6, -1.0, 1.0) * 28000.0))
	_render_buf = buf


## Una nota: seno con armonicos y envolvente (ataque, caida exponencial).
func _nota(mix: PackedFloat32Array, t0: float, dur: float, f: float, amp: float, ataque: float, caida: float, armon: float) -> void:
	var i0 := int(t0 * RATE)
	var n := int((dur + 0.25) * RATE)
	var tot := mix.size()
	for i in n:
		var idx := i0 + i
		if idx >= tot:
			break
		var t := float(i) / RATE
		var env := minf(t / maxf(ataque, 0.001), 1.0)
		if caida > 0.0:
			env *= exp(-t * caida)
		if t > dur:
			env *= maxf(0.0, 1.0 - (t - dur) / 0.25)
		var ph := TAU * f * t
		mix[idx] += (sin(ph) + armon * sin(ph * 2.0) + armon * 0.5 * sin(ph * 3.0)) * env * amp


func _ruido(mix: PackedFloat32Array, t0: float, dur: float, amp: float) -> void:
	var i0 := int(t0 * RATE)
	var n := int(dur * RATE)
	var x := 12345
	for i in n:
		if i0 + i >= mix.size():
			break
		x = (x * 1103515245 + 12345) & 0x7fffffff
		var r := float(x) / 0x7fffffff * 2.0 - 1.0
		mix[i0 + i] += r * amp * exp(-float(i) / RATE * 60.0)


## Al salir (o en la sonda, que cierra enseguida) se espera al hilo: si no,
## acabaria escribiendo en un nodo ya liberado.
func _exit_tree() -> void:
	if _tarea >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarea)
		_tarea = -1


func _process(dt: float) -> void:
	# Recoge la cancion recien renderizada y lanza la siguiente.
	if _tarea >= 0 and WorkerThreadPool.is_task_completed(_tarea):
		WorkerThreadPool.wait_for_task_completion(_tarea)
		_tarea = -1
		_hechas.append(_wav(_render_buf, true))
		_render_buf = PackedByteArray()
		_render_i += 1
		if _actual < 0:
			_poner(0)
		_lanzar_render()
	_avanzar_musica(dt)
	_ambiente(dt)


func _poner(i: int) -> void:
	_actual = i
	_vueltas = 0.0
	var tmp := _musica
	_musica = _musica_b
	_musica_b = tmp
	_musica.stream = _hechas[i]
	_musica.volume_db = -80.0
	_musica.play()
	_fundido = 0.0


func _avanzar_musica(dt: float) -> void:
	if _actual < 0:
		return
	_fundido = minf(_fundido + dt / 3.0, 1.0)
	var objetivo := linear_to_db(maxf(Settings.musica_vol() * 0.32, 0.0001))
	_musica.volume_db = lerpf(-50.0, objetivo, _fundido)
	_musica_b.volume_db = lerpf(objetivo, -80.0, _fundido)
	if _fundido >= 1.0 and _musica_b.playing:
		_musica_b.stop()
	var largo := (_hechas[_actual] as AudioStreamWAV).data.size() / 2.0 / RATE
	_vueltas += dt / largo
	if _vueltas >= 2.0 and _hechas.size() > 1:
		_poner((_actual + 1) % _hechas.size())


func nombre_cancion() -> String:
	return "" if _actual < 0 else String(CANCIONES[_actual]["name"])


# --------------------------------------------------------------- ambiente ---

func _ambiente(dt: float) -> void:
	_pio_t -= dt
	if _pio_t > 0.0:
		return
	_pio_t = randf_range(2.5, 7.0)
	# Pio desde un pajaro de verdad si los hay; si no, desde los arboles.
	var donde := Vector3.ZERO
	var aves: Array = fauna.get("_birds") if fauna else []
	if not aves.is_empty():
		var b: Dictionary = aves[randi() % aves.size()]
		donde = (b["node"] as Node3D).global_position if b.has("node") else donde
	_sonar3d(_pio[randi() % _pio.size()], donde, randf_range(0.9, 1.15), -8.0)
	if not pasto.is_empty() and randf() < 0.30:
		var a: Node3D = pasto[randi() % pasto.size()]
		var vaca: bool = a.get("tipo") == "vaca"
		_sonar3d(_muu if vaca else _relincho, a.global_position + Vector3(0, 1.2, 0), randf_range(0.9, 1.1), -4.0)
	if not gallinas.is_empty() and randf() < 0.45:
		var g: Node3D = gallinas[randi() % gallinas.size()]
		_sonar3d(_cacareo, g.global_position, randf_range(0.92, 1.1), -6.0)


func _sonar3d(st: AudioStream, pos: Vector3, pitch: float, db: float) -> void:
	var p := _pool3d[_next3d]
	_next3d = (_next3d + 1) % _pool3d.size()
	p.stream = st
	p.global_position = pos
	p.pitch_scale = pitch
	p.volume_db = db
	p.play()
