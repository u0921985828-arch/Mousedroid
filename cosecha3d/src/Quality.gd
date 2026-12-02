extends Node
## Regulador de calidad de cinco escalones. Autoload.
##
## Mide el periodo real entre fotogramas, no los fps que declara el motor:
## con vsync a 60 Hz, Engine.get_frames_per_second se queda clavado en 60
## aunque el fotograma tarde 30 ms, y entonces el regulador no baja nunca.
##
## Sube despacio y baja deprisa, con histeresis: un escalon que oscila se ve
## peor que un escalon bajo estable.

signal tier_changed(tier: int, name_: String)

const NAMES := ["Minima", "Baja", "Media", "Alta", "Maxima"]
const TARGET := 1.0 / 60.0
const DOWN_AT := 1.0 / 46.0            ## por encima de 21.7 ms, baja
const UP_AT := 1.0 / 57.5              ## por debajo de 17.4 ms, puede subir
const WINDOW := 28

var tier := 4
var auto := true
var fps_smooth := 60.0

var _periods := PackedFloat32Array()
var _at := 0
var _filled := 0
var _cooldown := 0.0
var _env: Environment
var _sun: DirectionalLight3D


func _ready() -> void:
	_periods.resize(WINDOW)
	_periods.fill(TARGET)
	Engine.max_fps = 60
	if OS.has_feature("mobile"):
		tier = 2                       # en tactil arranca en Media


func bind(env: Environment, sun: DirectionalLight3D) -> void:
	_env = env
	_sun = sun
	apply()


func _process(dt: float) -> void:
	_periods[_at] = dt
	_at = (_at + 1) % WINDOW
	_filled = mini(_filled + 1, WINDOW)
	fps_smooth = lerpf(fps_smooth, 1.0 / maxf(dt, 0.0005), 0.08)

	_cooldown = maxf(_cooldown - dt, 0.0)
	if not auto or _filled < WINDOW or _cooldown > 0.0:
		return

	# Percentil 80 en vez de media: lo que estropea la sensacion son los
	# fotogramas lentos, y la media se los come.
	var sorted := Array(_periods)
	sorted.sort()
	var p80: float = sorted[int(WINDOW * 0.8)]

	if p80 > DOWN_AT and tier > 0:
		set_tier(tier - 1)
		_cooldown = 1.2
	elif p80 < UP_AT and tier < 4:
		set_tier(tier + 1)
		_cooldown = 3.5                # subir con mas calma que bajar


func set_tier(t: int) -> void:
	t = clampi(t, 0, 4)
	if t == tier:
		return
	tier = t
	apply()
	tier_changed.emit(tier, NAMES[tier])


func cycle() -> void:
	auto = false
	set_tier((tier + 1) % 5)


## Lo que de verdad cuesta en movil: resolucion interna, sombras y niebla.
func apply() -> void:
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = [0.58, 0.70, 0.82, 0.92, 1.0][tier]
		vp.msaa_3d = Viewport.MSAA_2X if tier >= 4 else Viewport.MSAA_DISABLED
	if _sun:
		_sun.shadow_enabled = tier >= 2
		_sun.directional_shadow_max_distance = [0.0, 0.0, 34.0, 58.0, 86.0][tier]
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if tier < 4 \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if _env:
		_env.fog_enabled = tier >= 1
		_env.fog_density = [0.0, 0.0060, 0.0042, 0.0032, 0.0025][tier]
		_env.ssao_enabled = false
		_env.glow_enabled = tier >= 3


func tier_name() -> String:
	return NAMES[tier]
