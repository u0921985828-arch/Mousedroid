extends RefCounted
## El sol y su recorrido por el cielo.
##
## Antes el sol era un angulo fijo en `Cfg` y la luz, el cielo y la niebla eran
## constantes sueltas repartidas por `Main._build_environment`. Eso dejaba dos
## agujeros: la hora no se podia mover, y cada vez que se tocaba un color habia
## que acordarse de los otros tres que iban con el. Aqui la hora es el unico
## mando: de ella salen el angulo, el color y la fuerza de la luz, los dos
## colores del cielo, el ambiente y la niebla, y todos a la vez.
##
## Criterio de diseño: el sol no se pone en el juego. La finca se trabaja de dia,
## asi que el recorrido va de la salida al ocaso y se queda ahi; lo que cambia es
## la altura, el color y el largo de las sombras, que es lo que se lee.

## Horas del recorrido. Fuera de este tramo no se juega.
const HORA_ALBA := 6.0
const HORA_OCASO := 20.0
const HORA_MEDIA := (HORA_ALBA + HORA_OCASO) * 0.5

## Elevacion del sol en grados: rasante al alba y al ocaso, alta al mediodia.
## No llega a 90: un sol cenital aplasta el relieve y borra las sombras, que es
## justo lo que dibuja el campo.
const ELEV_MIN := 5.0
const ELEV_MAX := 62.0

## Acimut: el sol cruza de levante a poniente. El barrido es menor que los 180
## grados reales para que las sombras no barran la pantalla entera.
const AZIMUT_ALBA := -104.0
const AZIMUT_OCASO := 46.0


## Fraccion del dia recorrida, 0 al alba y 1 al ocaso.
static func fase(hora: float) -> float:
	return clampf((hora - HORA_ALBA) / (HORA_OCASO - HORA_ALBA), 0.0, 1.0)


## Altura del sol sobre el horizonte, en grados. Un seno sobre la fase: sube
## deprisa al principio, se para arriba y baja igual. Es lo que hace que las
## sombras se alarguen al final de la tarde sin un salto.
static func elevacion(hora: float) -> float:
	return ELEV_MIN + (ELEV_MAX - ELEV_MIN) * sin(fase(hora) * PI)


static func azimut(hora: float) -> float:
	return lerpf(AZIMUT_ALBA, AZIMUT_OCASO, fase(hora))


## Rotacion de la DirectionalLight3D para esa hora. La -Z de la luz es la
## direccion en la que viaja la luz, asi que la elevacion va en negativo.
static func rotacion(hora: float) -> Vector3:
	return Vector3(deg_to_rad(-elevacion(hora)), deg_to_rad(azimut(hora)), 0.0)


## Cuanto de "bajo" esta el sol, 1 pegado al horizonte y 0 en lo alto. De aqui
## salen el color calido y el ambiente, que son lo mismo visto de dos maneras.
static func rasancia(hora: float) -> float:
	var t := (elevacion(hora) - ELEV_MIN) / (ELEV_MAX - ELEV_MIN)
	return 1.0 - clampf(t, 0.0, 1.0)


## Color de la luz: ambar al ras y casi blanco arriba. El sol bajo atraviesa mas
## atmosfera y pierde el azul; esto es esa perdida, no un filtro de postal.
static func color_luz(hora: float) -> Color:
	return Color(1.0, 0.72, 0.42).lerp(Color(1.0, 0.97, 0.91), 1.0 - rasancia(hora))


## Fuerza de la luz. Al ras el sol reparte menos energia por metro cuadrado
## porque llega de lado: la escena se oscurece sola sin tocar la exposicion.
static func energia(hora: float) -> float:
	return lerpf(0.58, 1.15, 1.0 - rasancia(hora))


## Opacidad de la sombra: al ras el cielo abre mucho y rellena las sombras, asi
## que no se van a negro aunque el sol pegue de lado.
static func opacidad_sombra(hora: float) -> float:
	return lerpf(0.68, 0.85, 1.0 - rasancia(hora))


static func color_cielo_alto(hora: float) -> Color:
	return Color(0.26, 0.42, 0.70).lerp(Color(0.15, 0.37, 0.76), 1.0 - rasancia(hora))


static func color_cielo_horizonte(hora: float) -> Color:
	return Color(0.94, 0.78, 0.62).lerp(Color(0.70, 0.82, 0.94), 1.0 - rasancia(hora))


## Ambiente: al ras sube, porque lo que ilumina las sombras es el cielo y al
## amanecer el cielo es lo unico que llega a los sitios que el sol no toca.
static func energia_ambiente(hora: float) -> float:
	return lerpf(0.74, 0.62, 1.0 - rasancia(hora))


static func color_niebla(hora: float) -> Color:
	return Color(0.88, 0.80, 0.72).lerp(Color(0.74, 0.83, 0.90), 1.0 - rasancia(hora))


## Vuelca la hora sobre la luz, el cielo y el ambiente. `cielo` es el
## ProceduralSkyMaterial; puede faltar y entonces solo se mueve la luz.
## No toca shadow_enabled, max_distance ni el modo de cascadas: eso lo decide
## `Quality` por escalon y pisarlo aqui desharia el escalon elegido.
## `clima` puede ser null. Cuando esta, es el unico que escribe la energia y el
## color de la luz, el ambiente y la niebla: aqui solo se le pasa la base de
## cielo raso y el pinta su evento encima. Escribirlas los dos dejaba ganar al
## ultimo y el otro parpadeaba.
static func aplicar(hora: float, sun: DirectionalLight3D, env: Environment,
		cielo: ProceduralSkyMaterial, clima: Node = null) -> void:
	if sun:
		sun.rotation = rotacion(hora)
		sun.shadow_opacity = opacidad_sombra(hora)
	if cielo:
		cielo.sky_top_color = color_cielo_alto(hora)
		cielo.sky_horizon_color = color_cielo_horizonte(hora)
	if clima:
		clima.fijar_base(energia(hora), color_luz(hora),
			energia_ambiente(hora), color_niebla(hora))
		return
	if sun:
		sun.light_color = color_luz(hora)
		sun.light_energy = energia(hora)
	if env:
		env.ambient_light_energy = energia_ambiente(hora)
		env.fog_light_color = color_niebla(hora)
