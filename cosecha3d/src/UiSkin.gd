extends RefCounted
class_name UiSkin
## Pieles de interfaz vectoriales: StyleBoxFlat con esquinas redondeadas, bordes
## y sombra que calcula el motor en el tamano real de cada pieza. Sin bitmaps:
## las lineas y los filos son nitidos a cualquier resolucion, como un SVG.

## Inset del contorno respecto al borde del boton. Ya no hace falta: el disco
## ocupa exactamente la caja. Lo usa el texto en arco (Hud._arc_text).
const DISCO_INSET := 0.0

const SOMBRA := Color(0.09, 0.05, 0.02)


static func _plano(bg: Color, radius: int, borde: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(bw)
	sb.border_color = borde
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	return sb


## Carton: pieza mate, sin brillo, con un borde fino de color de acento.
static func carton(base: Color, radius: int, accent: Color) -> StyleBoxFlat:
	return box(base, radius, accent)


## Dibujo animado: contorno de tinta grueso y sombra dura desplazada, sin difuminar.
## (El nombre se queda por compatibilidad; ya no es de dibujo animado.)
## Pieza limpia: filo de 1 px y sombra suave y corta, de papel sobre la mesa.
static func cartoon(base: Color, radius: int, ink: Color) -> StyleBoxFlat:
	var sb := _plano(base, radius, ink, 1)
	sb.shadow_color = Color(0, 0, 0, 0.16)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 9
	sb.content_margin_bottom = 12
	return sb


## Pieza con sombra difuminada (paneles y botones de madera). raised=false quita
## sombra y contorno: es la pieza pulsada, que se hunde.
static func box(base: Color, radius: int, accent: Color, raised := true, shadow := true, _gloss := true, _matte := false) -> StyleBoxFlat:
	var sb := _plano(base, radius, Color(accent.r, accent.g, accent.b, 0.6), 1)
	if raised and shadow:
		sb.shadow_color = Color(0, 0, 0, 0.14)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 2)
	elif not raised:
		sb.border_width_bottom = 0
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	return sb


## Disco perfecto: circulo de tinta, relleno plano y sombra difuminada al 20 %,
## que cae hacia abajo y se desvanece.
static func disco(base: Color, d: int, ink: Color) -> StyleBoxFlat:
	var sb := _plano(base, d / 2, ink, 1)
	sb.shadow_color = Color(0, 0, 0, 0.22)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 3)
	return sb
