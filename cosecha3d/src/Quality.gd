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
## Hasta donde se dibuja el campo, por escalon. Es lo unico geometrico que
## toca el regulador: antes solo movia resolucion, sombras, niebla y brillo, y
## en un movil flojo lo que sobra son triangulos, no pixeles.
const CULL := [40.0, 48.0, 56.0, 64.0, 72.0]
## Y hasta donde va la zanahoria buena; mas alla, la de 33 triangulos.
const LOD := [10.0, 14.0, 18.0, 22.0, 26.0]
## Y hasta donde la zanahoria entra en el mapa de sombras. En los dos
## escalones de abajo no hay sombra ninguna, asi que la cifra no se usa.
const SOMBRA := [0.0, 0.0, 8.0, 11.0, 14.0]

var tier := 4
## El escalon que elige el jugador es un techo: el regulador puede bajar
## por debajo y solo vuelve a subir hasta el. Antes, tocar el boton apagaba el
## regulador para siempre y un movil a 24 fps se quedaba en Maxima.
var techo := 4
## Lo apaga solo el banco de capturas, que necesita la calidad fija.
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
		tier = 3                       # en tactil arranca en Alta; si no llega, baja solo


## Distancia de descarte del escalon en curso.
func cull_dist() -> float:
	return CULL[clampi(tier, 0, 4)]


## Distancia a la que la zanahoria pasa a la malla barata.
func lod_dist() -> float:
	return LOD[clampi(tier, 0, 4)]


## Distancia a la que la zanahoria deja de proyectar sombra.
func sombra_dist() -> float:
	return SOMBRA[clampi(tier, 0, 4)]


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
	elif p80 < UP_AT and tier < techo:
		set_tier(tier + 1)
		_cooldown = 3.5                # subir con mas calma que bajar


## Tras una carga larga la ventana de medida esta llena de fotogramas lentos que
## no son del juego: se descarta para que el regulador no baje el escalon por ellos.
func reiniciar_ventana() -> void:
	_periods.fill(TARGET)
	_filled = 0
	_cooldown = 2.0


func set_tier(t: int) -> void:
	t = clampi(t, 0, 4)
	if t == tier:
		return
	tier = t
	apply()
	tier_changed.emit(tier, NAMES[tier])


func cycle() -> void:
	techo = (tier + 1) % 5
	set_tier(techo)


## Lo que de verdad cuesta en movil: resolucion interna, sombras y niebla.
## El MSAA en una GPU de movil (de mosaico) es barato: resuelve en la memoria
## del chip. Por eso entra ya en Media y sube a 4x arriba: los filos de los
## surcos y de las hojas de zanahoria eran sierras.
func apply() -> void:
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = [0.60, 0.72, 0.86, 1.0, 1.0][tier]
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X,
			Viewport.MSAA_4X, Viewport.MSAA_4X][tier]
	# Mapa de sombras mas grande y con filtro suave arriba: el filo de la
	# sombra deja de escalonarse sin perder nitidez (blur del sol 0.5).
	RenderingServer.directional_shadow_atlas_set_size([1024, 1024, 2048, 4096, 4096][tier], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		[RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_HARD,
		RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][tier])
	if _sun:
		_sun.shadow_enabled = tier >= 2
		# El alcance de la sombra nunca pasa del descarte: mas alla no hay geometria
		# dibujada que la proyecte, y estirar las cascadas hasta ahi solo reparte los
		# mismos texeles sobre mas metros. Estaba en 100 con el descarte en 72.
		_sun.directional_shadow_max_distance = minf([0.0, 0.0, 40.0, 70.0, 100.0][tier], CULL[tier])
		# Interpolacion: la sombra se desvanece en el ultimo 25 % del alcance en vez de cortarse de golpe.
		_sun.directional_shadow_fade_start = 0.75
		_sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_ORTHOGONAL,
			DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
			DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][tier]
	if _env:
		_env.fog_enabled = tier >= 1
		_env.fog_density = [0.0, 0.0060, 0.0042, 0.0032, 0.0025][tier]
		_env.ssao_enabled = false
		_env.glow_enabled = tier >= 2


func tier_name() -> String:
	return NAMES[tier]
