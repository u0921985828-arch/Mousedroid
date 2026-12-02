extends RefCounted
class_name Icons
## Iconos del juego dibujados por codigo, sin un solo archivo. Cada glifo se
## evalua por pixel con distancias con suavizado (SDF) para que tenga el borde
## limpio a cualquier tamano, y se cachea como ImageTexture. Es la misma
## filosofia que el resto del proyecto: nada de res/, el APK no engorda.

static var _cache := {}

static var _svg := {
	"coin": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><circle cx='32' cy='32' r='24'/><circle cx='32' cy='32' r='15' stroke-width='3'/><path d='M36 27c-1.5-2-3-3-5-3-3 0-5 2-5 5s2 4 5 5 5 2 5 5-2 5-5 5c-2 0-3.5-1-5-3'/></svg>",
	"carrot": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M32 60L22 28Q32 22 42 28Z'/><path d='M32 24L28 8M32 24V6M32 24L36 8'/><path d='M27 38h10M28 46h8' stroke-width='3'/></svg>",
	"cesta": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M10 28h44l-5 26H15Z'/><path d='M16 28Q32 12 48 28'/><path d='M24 34l-1 16M32 34v16M40 34l1 16' stroke-width='3'/></svg>",
	"brote": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M32 54V30'/><path d='M32 36C22 36 16 30 15 20C26 20 32 26 32 36Z'/><path d='M32 30C34 22 40 16 49 16C48 26 42 30 32 30Z'/><path d='M18 58h28'/></svg>",
	"cog": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><circle cx='32' cy='32' r='21' stroke-width='7' stroke-dasharray='6.6 6.6'/><circle cx='32' cy='32' r='15' stroke-width='3'/><circle cx='32' cy='32' r='5' stroke-width='3'/></svg>",
	"verter": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M32 6v20M24 18l8 8 8-8'/><path d='M14 40h36l-3 16H17Z'/></svg>",
	"equis": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><circle cx='32' cy='32' r='24'/><path d='M23 23L41 41M41 23L23 41'/></svg>",
	"check": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><circle cx='32' cy='32' r='24'/><path d='M20 33l8 8 16-18'/></svg>",
	"lock": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><rect x='16' y='30' width='32' height='26' rx='6'/><path d='M22 30v-6a10 10 0 0 1 20 0v6'/><path d='M32 40v6'/></svg>",
	"arrow": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M12 32h38M36 20l14 12-14 12'/></svg>",
	"rayo": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M36 4L16 36h14l-6 24 26-34H34Z'/></svg>",
	"regla": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><rect x='6' y='24' width='52' height='16' rx='3'/><path d='M14 24v6M22 24v9M30 24v6M38 24v9M46 24v6' stroke-width='3'/></svg>",
	"patata": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M10 36c-1-13 9-22 23-22s21 9 20 21-9 19-23 19S11 48 10 36Z'/><circle cx='26' cy='32' r='1.8' fill='#ffffff'/><circle cx='40' cy='40' r='1.8' fill='#ffffff'/><circle cx='36' cy='26' r='1.8' fill='#ffffff'/></svg>",
	"tomate": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M32 20c-14 0-22 8-22 20s9 18 22 18 22-6 22-18-8-20-22-20Z'/><path d='M20 22l12 7 12-7M32 29V10M24 14l8 4 8-4'/></svg>",
	"pepino": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><rect x='23' y='4' width='18' height='56' rx='9' transform='rotate(38 32 32)'/><path d='M27 22l4 3M33 30l4 3M23 34l4 3' stroke-width='3'/></svg>",
	"semilla": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'><ellipse cx='32' cy='42' rx='12' ry='16' fill='#ffffff'/><path d='M31 25C29 17 24 12 16 11c0 8 6 13 15 14Z' fill='#ffffff'/><path d='M33 25c2-8 7-13 15-14 0 8-6 13-15 14Z' fill='#ffffff'/></svg>",
	"sello": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><circle cx='32' cy='32' r='24'/><path d='M32 17l4 9 9 1-7 6 2 9-8-5-8 5 2-9-7-6 9-1Z'/></svg>",
	"conejo": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M24 28C20 18 20 6 25 5s8 12 8 21M40 28c4-10 4-22-1-23s-8 12-8 21'/><circle cx='32' cy='42' r='16'/><circle cx='26' cy='40' r='1.5' fill='#ffffff'/><circle cx='38' cy='40' r='1.5' fill='#ffffff'/><path d='M29 48l3 2 3-2'/></svg>",
	"ruleta": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><circle cx='32' cy='34' r='22'/><path d='M32 12v44M10 34h44M16 18l32 32M48 18L16 50'/><path d='M26 4h12l-6 8z' fill='#ffffff'/></svg>",
	"mano": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M22 34V16a4 4 0 0 1 8 0v14V11a4 4 0 0 1 8 0v19V14a4 4 0 0 1 8 0v18V22a4 4 0 0 1 8 0v16c0 12-7 20-18 20h-2c-6 0-10-3-13-8l-8-12a4 4 0 0 1 6-5l3 4'/></svg>",
	"azadilla": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M12 54L40 26'/><path d='M40 26l6-6'/><path d='M36 12l18 18-6 6-18-18z'/></svg>",
	"cepillo": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><rect x='28' y='8' width='8' height='34' rx='4'/><rect x='22' y='42' width='20' height='9' rx='3'/><path d='M26 51v7M32 51v7M38 51v7' stroke-width='3'/></svg>",
	"cucharilla": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><rect x='29' y='26' width='6' height='32' rx='3'/><ellipse cx='32' cy='18' rx='13' ry='15'/></svg>",
	"desplantador": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><rect x='29' y='40' width='6' height='18' rx='3'/><path d='M22 42h20L34 10q-2-4-4 0Z'/></svg>",
	"horca": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M32 56V34'/><path d='M20 32h24'/><path d='M21 32v-20q0-3 3-3t3 3v20M29 32v-22q0-3 3-3t3 3v22M37 32v-20q0-3 3-3t3 3v20'/></svg>",
	"aspirador": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><rect x='28' y='30' width='26' height='22' rx='8'/><path d='M30 34L14 52'/><circle cx='13' cy='53' r='6'/></svg>",
	"llave": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='5' stroke-linecap='round' stroke-linejoin='round'><path d='M41 9a13 13 0 0 0-12 17L10 45a5.6 5.6 0 0 0 8 8l19-19a13 13 0 0 0 17-12l-8 4-6-2-2-6 8-4c-1-3-3-5-5-5Z'/></svg>",
	"raton": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4.5' stroke-linecap='round' stroke-linejoin='round'><rect x='16' y='6' width='32' height='52' rx='16'/><path d='M32 6v18M16 24h32'/></svg>",
	"campo": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4.5' stroke-linecap='round' stroke-linejoin='round'><rect x='8' y='8' width='48' height='48' rx='6'/><path d='M8 32h48M32 8v48'/></svg>",
	"granero": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4.5' stroke-linecap='round' stroke-linejoin='round'><path d='M8 28L32 10l24 18v28H8Z'/><path d='M24 56V38h16v18M24 38l16 18M40 38L24 56'/></svg>",
	"ojo": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4.5' stroke-linecap='round' stroke-linejoin='round'><path d='M4 32s10-18 28-18 28 18 28 18-10 18-28 18S4 32 4 32Z'/><circle cx='32' cy='32' r='8'/></svg>",
	"ajustes": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4.5' stroke-linecap='round' stroke-linejoin='round'><path d='M10 18h26M46 18h8M10 46h8M28 46h26'/><circle cx='41' cy='18' r='5'/><circle cx='23' cy='46' r='5'/></svg>",
	"mejora": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4.5' stroke-linecap='round' stroke-linejoin='round'><path d='M32 54V12M16 28l16-16 16 16'/><path d='M14 56h36'/></svg>",
	"lsd9": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><rect x='14' y='26' width='26' height='14' rx='5'/><rect x='38' y='28' width='16' height='7' rx='3'/><rect x='20' y='38' width='9' height='16' rx='3'/><circle cx='54' cy='31' r='4'/></svg>",
	"tractor": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><circle cx='20' cy='44' r='11'/><circle cx='50' cy='48' r='7'/><path d='M8 40V30h26V14h14l4 16h6v12'/><path d='M34 30h18'/><path d='M31 44h12'/></svg>",
	"gota": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M32 8C22 22 16 31 16 40a16 16 0 0 0 32 0c0-9-6-18-16-32Z'/><path d='M25 42a7 7 0 0 0 7 7'/></svg>",
	"caja": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M10 22l22-12 22 12v22L32 56 10 44Z'/><path d='M10 22l22 12 22-12'/><path d='M32 34v22'/></svg>",
	"vaso": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M18 14h28l-4 42H22Z'/><path d='M20 28h24'/><path d='M38 14l6-9'/></svg>",
	"sol": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><circle cx='32' cy='32' r='10'/><path d='M32 6v8M32 50v8M6 32h8M50 32h8M13 13l6 6M45 45l6 6M13 51l6-6M45 19l6-6'/></svg>",
	"almacen": "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64' fill='none' stroke='#ffffff' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'><path d='M8 28L32 12l24 16v26H8Z'/><path d='M22 54V38h20v16'/><path d='M22 46h20'/></svg>",
}


## Trazo lineal monocromo: el blanco de origen se sustituye por el color que
## pide cada sitio (la misma silueta sirve para todos los tonos).

## Sobremuestreo HD: los SVG se rasterizan a px * hd y la textura declara px
## (set_size_override). El layout no cambia y en una pantalla 1080p o 4K, donde
## el stretch amplia la interfaz, el icono baja de resolucion en vez de subir:
## filo nitido, no borroso. La HUD lo ajusta al factor real de la ventana.
static var hd := 2


static func get_icon(kind: String, px: int, col := Color.WHITE) -> ImageTexture:
	var key := "%s|%d|%d|%d" % [kind, px, col.to_rgba32(), hd]
	if _cache.has(key):
		return _cache[key]
	if _svg.has(kind):
		var si := Image.new()
		var src: String = _svg[kind].replace("#ffffff", "#" + col.to_html(false))
		si.load_svg_from_string(src, float(px * hd) / 64.0)
		si.convert(Image.FORMAT_RGBA8)
		si.generate_mipmaps()
		var st := ImageTexture.create_from_image(si)
		st.set_size_override(Vector2i(px, px))
		_cache[key] = st
		return st
	var logico := px
	px = px * hd
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var aa := 1.4 / px
	for y in px:
		for x in px:
			var u := (x + 0.5) / px
			var v := (y + 0.5) / px
			var cov := _coverage(kind, u, v, aa)
			if cov.a > 0.003:
				img.set_pixel(x, y, Color(cov.r, cov.g, cov.b, cov.a))
	# Pos-proceso: perfil oscuro (keyline), sombreado vertical y brillo arriba.
	# Es lo que saca a los iconos de "plano" y los deja con cuerpo.
	var out_img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	out_img.fill(Color(0, 0, 0, 0))
	var rr := maxi(1, px / 26)
	for y in px:
		for x in px:
			var c := img.get_pixel(x, y)
			if c.a > 0.35:
				var vv := float(y) / px
				var sh := lerpf(1.16, 0.80, vv)
				var rgb := Color(clampf(c.r * sh, 0, 1), clampf(c.g * sh, 0, 1), clampf(c.b * sh, 0, 1))
				if vv < 0.34:
					rgb = rgb.lerp(Color(1, 1, 1), (0.34 - vv) / 0.34 * 0.20)
				out_img.set_pixel(x, y, Color(rgb.r, rgb.g, rgb.b, c.a))
			else:
				var near := false
				for dy in range(-rr, rr + 1):
					for dx in range(-rr, rr + 1):
						var nx := x + dx
						var ny := y + dy
						if nx >= 0 and nx < px and ny >= 0 and ny < px and img.get_pixel(nx, ny).a > 0.55:
							near = true
							break
					if near:
						break
				if near:
					out_img.set_pixel(x, y, Color(0.10, 0.09, 0.07, 0.92))
	out_img.generate_mipmaps()
	var t := ImageTexture.create_from_image(out_img)
	t.set_size_override(Vector2i(logico, logico))
	_cache[key] = t
	return t


# Devuelve el color (con la base col) y alfa de cobertura en (u,v) en [0,1].
static func _coverage(kind: String, u: float, v: float, aa: float) -> Color:
	return _generic(kind, u, v, aa)


# ---- utilidades SDF -------------------------------------------------------

static func _sdf_circle(u: float, v: float, cx: float, cy: float, r: float) -> float:
	return Vector2(u - cx, v - cy).length() - r


static func _sdf_seg(u: float, v: float, ax: float, ay: float, bx: float, by: float, r: float) -> float:
	var pa := Vector2(u - ax, v - ay)
	var ba := Vector2(bx - ax, by - ay)
	var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * h).length() - r


static func _sdf_box(u: float, v: float, cx: float, cy: float, hw: float, hh: float, r: float) -> float:
	var dx := absf(u - cx) - hw + r
	var dy := absf(v - cy) - hh + r
	var ox := maxf(dx, 0.0)
	var oy := maxf(dy, 0.0)
	return Vector2(ox, oy).length() + minf(maxf(dx, dy), 0.0) - r


static func _sdf_tri(u: float, v: float, a: Vector2, b: Vector2, c: Vector2) -> float:
	# Negativo dentro del triangulo.
	var p := Vector2(u, v)
	var d := _sdf_seg(u, v, a.x, a.y, b.x, b.y, 0.0)
	d = minf(d, _sdf_seg(u, v, b.x, b.y, c.x, c.y, 0.0))
	d = minf(d, _sdf_seg(u, v, c.x, c.y, a.x, a.y, 0.0))
	var s := _sign2(p, a, b) < 0.0 and _sign2(p, b, c) < 0.0 and _sign2(p, c, a) < 0.0
	return -d if s else d


static func _sign2(p: Vector2, a: Vector2, b: Vector2) -> float:
	return (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)


static func _fill(d: float, aa: float, c: Color) -> Color:
	var a := clampf(0.5 - d / aa, 0.0, 1.0)
	return Color(c.r, c.g, c.b, c.a * a)


static func _over(base: Color, top: Color) -> Color:
	var a := top.a + base.a * (1.0 - top.a)
	if a <= 0.0001:
		return Color(0, 0, 0, 0)
	var r := (top.r * top.a + base.r * base.a * (1.0 - top.a)) / a
	var g := (top.g * top.a + base.g * base.a * (1.0 - top.a)) / a
	var b := (top.b * top.a + base.b * base.a * (1.0 - top.a)) / a
	return Color(r, g, b, a)


# ---- glifos ---------------------------------------------------------------

static func _generic(kind: String, u: float, v: float, aa: float) -> Color:
	var out := Color(0, 0, 0, 0)
	match kind:
		"carrot":
			var cl := Vector2(0.28, 0.44)
			var cr := Vector2(0.72, 0.44)
			var ctip := Vector2(0.5, 0.93)
			out = _over(out, _fill(_sdf_tri(u, v, cl, cr, ctip), aa, Color(0.96, 0.54, 0.18)))
			for k in 3:
				var yy := 0.56 + k * 0.13
				var w := 0.19 * (1.0 - (yy - 0.44) / 0.5)
				out = _over(out, _fill(_sdf_seg(u, v, 0.5 - w, yy, 0.5 + w, yy, 0.014), aa, Color(0.80, 0.38, 0.12, 0.8)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.46, 0.34, 0.12, 0.05), aa, Color(0.40, 0.70, 0.26)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.46, 0.5, 0.07, 0.05), aa, Color(0.46, 0.76, 0.30)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.46, 0.66, 0.12, 0.05), aa, Color(0.40, 0.70, 0.26)))
		"lock":
			var sh := absf(_sdf_circle(u, v, 0.5, 0.42, 0.17)) - 0.045
			if v < 0.46:
				out = _over(out, _fill(sh, aa, Color(0.72, 0.72, 0.75)))
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.64, 0.24, 0.20, 0.06), aa, Color(0.80, 0.80, 0.84)))
			out = _over(out, _fill(_sdf_circle(u, v, 0.5, 0.62, 0.045), aa, Color(0.30, 0.26, 0.22)))
		"check":
			out = _over(out, _fill(_sdf_circle(u, v, 0.5, 0.5, 0.44), aa, Color(0.30, 0.66, 0.30)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.30, 0.52, 0.45, 0.68, 0.055), aa, Color.WHITE))
			out = _over(out, _fill(_sdf_seg(u, v, 0.45, 0.68, 0.72, 0.33, 0.055), aa, Color.WHITE))
		"coin":
			out = _over(out, _fill(_sdf_circle(u, v, 0.5, 0.5, 0.44), aa, Color(0.86, 0.60, 0.14)))
			out = _over(out, _fill(_sdf_circle(u, v, 0.5, 0.5, 0.34), aa, Color(1.0, 0.82, 0.30)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.28, 0.5, 0.72, 0.05), aa, Color(0.80, 0.52, 0.10)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.40, 0.34, 0.40, 0.66, 0.035), aa, Color(0.80, 0.52, 0.10)))
		"bag":
			# zurron: cuerpo redondeado con solapa
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.58, 0.30, 0.30, 0.16), aa, Color(0.52, 0.34, 0.18)))
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.30, 0.26, 0.10, 0.07), aa, Color(0.42, 0.27, 0.14)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.40, 0.5, 0.74, 0.03), aa, Color(0.30, 0.19, 0.10, 0.8)))
		"cog":
			var d := _sdf_circle(u, v, 0.5, 0.5, 0.30)
			for k in 8:
				var a := TAU * k / 8.0
				var cx := 0.5 + cos(a) * 0.36
				var cy := 0.5 + sin(a) * 0.36
				d = minf(d, _sdf_box(u, v, cx, cy, 0.075, 0.075, 0.02))
			out = _over(out, _fill(d, aa, Color(0.78, 0.80, 0.82)))
			out = _over(out, _fill(_sdf_circle(u, v, 0.5, 0.5, 0.12), aa, Color(0.20, 0.20, 0.22)))
		"home":
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.5, 0.14), Vector2(0.08, 0.52), Vector2(0.92, 0.52)), aa, Color(0.90, 0.46, 0.22)))
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.68, 0.30, 0.22, 0.03), aa, Color(0.72, 0.36, 0.16)))
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.74, 0.08, 0.14, 0.01), aa, Color(0.35, 0.22, 0.12)))
		"hand":
			# mano de recoger: palma + tres dedos
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.62, 0.22, 0.20, 0.10), aa, Color(0.95, 0.80, 0.60)))
			for d in [-0.14, 0.0, 0.14]:
				out = _over(out, _fill(_sdf_box(u, v, 0.5 + d, 0.36, 0.055, 0.16, 0.05), aa, Color(0.95, 0.80, 0.60)))
			out = _over(out, _fill(_sdf_box(u, v, 0.26, 0.56, 0.07, 0.11, 0.05), aa, Color(0.95, 0.80, 0.60)))
		"arrow":
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.80, 0.5), Vector2(0.42, 0.18), Vector2(0.42, 0.82)), aa, Color(1.0, 0.82, 0.30)))
			out = _over(out, _fill(_sdf_box(u, v, 0.30, 0.5, 0.18, 0.09, 0.03), aa, Color(1.0, 0.82, 0.30)))
		"tool", "azada":
			# azada: mango de madera diagonal y cabeza metalica en L
			out = _over(out, _fill(_sdf_seg(u, v, 0.28, 0.86, 0.62, 0.34, 0.048), aa, Color(0.55, 0.37, 0.20)))
			out = _over(out, _fill(_sdf_box(u, v, 0.66, 0.30, 0.15, 0.05, 0.02), aa, Color(0.72, 0.74, 0.78)))
			out = _over(out, _fill(_sdf_box(u, v, 0.75, 0.42, 0.05, 0.13, 0.02), aa, Color(0.66, 0.68, 0.72)))
		"cesta":
			# cesta de mimbre: cuerpo, borde, asa y vetas
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.62, 0.30, 0.22, 0.10), aa, Color(0.60, 0.40, 0.19)))
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.40, 0.33, 0.05, 0.03), aa, Color(0.46, 0.29, 0.13)))
			var ca := absf(_sdf_circle(u, v, 0.5, 0.40, 0.22)) - 0.032
			if v < 0.42:
				out = _over(out, _fill(ca, aa, Color(0.50, 0.33, 0.15)))
			for dx in [-0.15, -0.05, 0.05, 0.15]:
				out = _over(out, _fill(_sdf_seg(u, v, 0.5 + dx, 0.44, 0.5 + dx * 0.7, 0.80, 0.012), aa, Color(0.44, 0.28, 0.12, 0.7)))
		"silo":
			# silo/granero: cuerpo con bandas y cupula
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.64, 0.22, 0.28, 0.04), aa, Color(0.82, 0.80, 0.74)))
			var dome := _sdf_circle(u, v, 0.5, 0.40, 0.24)
			if v < 0.40:
				out = _over(out, _fill(dome, aa, Color(0.64, 0.62, 0.58)))
			for yy in [0.54, 0.68, 0.82]:
				out = _over(out, _fill(_sdf_seg(u, v, 0.30, yy, 0.70, yy, 0.012), aa, Color(0.55, 0.54, 0.50, 0.7)))
		"brote":
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.86, 0.28, 0.07, 0.05), aa, Color(0.42, 0.28, 0.15)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.82, 0.5, 0.46, 0.04), aa, Color(0.36, 0.62, 0.24)))
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.5, 0.58), Vector2(0.18, 0.44), Vector2(0.48, 0.34)), aa, Color(0.44, 0.72, 0.28)))
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.5, 0.58), Vector2(0.82, 0.44), Vector2(0.52, 0.34)), aa, Color(0.40, 0.68, 0.26)))
		"semilla":
			out = _over(out, _fill(_sdf_circle(u, v, 0.5, 0.62, 0.25), aa, Color(0.66, 0.47, 0.25)))
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.28, 0.56), Vector2(0.72, 0.56), Vector2(0.5, 0.16)), aa, Color(0.70, 0.51, 0.28)))
			out = _over(out, _fill(_sdf_circle(u, v, 0.42, 0.56, 0.065), aa, Color(0.88, 0.76, 0.54, 0.85)))
		"cepillo":
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.40, 0.055, 0.30, 0.03), aa, Color(0.42, 0.72, 0.80)))
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.74, 0.11, 0.07, 0.02), aa, Color(0.95, 0.95, 0.92)))
			for bx in [-0.06, -0.02, 0.02, 0.06]:
				out = _over(out, _fill(_sdf_seg(u, v, 0.5 + bx, 0.80, 0.5 + bx, 0.90, 0.015), aa, Color(0.85, 0.86, 0.82)))
		"cucharilla":
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.86, 0.5, 0.40, 0.04), aa, Color(0.78, 0.80, 0.84)))
			out = _over(out, _fill(_sdf_circle(u, v, 0.5, 0.30, 0.17), aa, Color(0.84, 0.86, 0.90)))
			out = _over(out, _fill(_sdf_circle(u, v, 0.5, 0.31, 0.11), aa, Color(0.62, 0.64, 0.70)))
		"desplantador":
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.88, 0.5, 0.56, 0.05), aa, Color(0.55, 0.37, 0.20)))
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.32, 0.54), Vector2(0.68, 0.54), Vector2(0.5, 0.12)), aa, Color(0.80, 0.82, 0.86)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.50, 0.5, 0.16, 0.014), aa, Color(0.58, 0.60, 0.64)))
		"horca":
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.88, 0.5, 0.52, 0.045), aa, Color(0.55, 0.37, 0.20)))
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.50, 0.17, 0.035, 0.02), aa, Color(0.78, 0.80, 0.84)))
			for tx in [-0.13, 0.0, 0.13]:
				out = _over(out, _fill(_sdf_seg(u, v, 0.5 + tx, 0.50, 0.5 + tx, 0.16, 0.028), aa, Color(0.80, 0.82, 0.86)))
		"aspirador":
			out = _over(out, _fill(_sdf_box(u, v, 0.58, 0.44, 0.20, 0.24, 0.08), aa, Color(0.40, 0.70, 0.78)))
			out = _over(out, _fill(_sdf_circle(u, v, 0.58, 0.44, 0.10), aa, Color(0.20, 0.24, 0.28)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.40, 0.56, 0.18, 0.84, 0.055), aa, Color(0.34, 0.60, 0.68)))
			out = _over(out, _fill(_sdf_circle(u, v, 0.18, 0.86, 0.075), aa, Color(0.28, 0.32, 0.36)))
		"lsd9":
			out = _over(out, _fill(_sdf_box(u, v, 0.46, 0.46, 0.20, 0.12, 0.05), aa, Color(0.52, 0.54, 0.62)))
			out = _over(out, _fill(_sdf_box(u, v, 0.74, 0.44, 0.14, 0.055, 0.03), aa, Color(0.64, 0.66, 0.72)))
			out = _over(out, _fill(_sdf_box(u, v, 0.42, 0.66, 0.07, 0.16, 0.03), aa, Color(0.44, 0.46, 0.54)))
			out = _over(out, _fill(_sdf_circle(u, v, 0.88, 0.44, 0.07), aa, Color(0.55, 0.95, 0.60)))
		"verter":
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.70, 0.30, 0.20, 0.06), aa, Color(0.58, 0.40, 0.20)))
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.50, 0.33, 0.045, 0.02), aa, Color(0.44, 0.29, 0.14)))
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.26, 0.075, 0.13, 0.02), aa, Color(1.0, 0.82, 0.30)))
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.33, 0.40), Vector2(0.67, 0.40), Vector2(0.5, 0.62)), aa, Color(1.0, 0.82, 0.30)))
		"equis":
			out = _over(out, _fill(_sdf_seg(u, v, 0.26, 0.26, 0.74, 0.74, 0.07), aa, Color(0.86, 0.40, 0.34)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.74, 0.26, 0.26, 0.74, 0.07), aa, Color(0.86, 0.40, 0.34)))
		"regla":
			out = _over(out, _fill(_sdf_box(u, v, 0.5, 0.5, 0.40, 0.12, 0.03), aa, Color(0.90, 0.78, 0.40)))
			for rx in [-0.28, -0.14, 0.0, 0.14, 0.28]:
				out = _over(out, _fill(_sdf_seg(u, v, 0.5 + rx, 0.38, 0.5 + rx, 0.47, 0.012), aa, Color(0.45, 0.34, 0.14)))
		"rayo":
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.56, 0.10), Vector2(0.30, 0.56), Vector2(0.52, 0.52)), aa, Color(1.0, 0.82, 0.25)))
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.44, 0.90), Vector2(0.70, 0.44), Vector2(0.48, 0.48)), aa, Color(1.0, 0.82, 0.25)))
		"moneda2":
			out = _over(out, _fill(_sdf_circle(u, v, 0.5, 0.5, 0.40), aa, Color(0.55, 0.95, 0.60)))
		"sello":
			# sello del Departamento: anillo con mini zanahoria
			out = _over(out, _fill(absf(_sdf_circle(u, v, 0.5, 0.5, 0.42)) - 0.035, aa, Color(0.80, 0.52, 0.12)))
			out = _over(out, _fill(absf(_sdf_circle(u, v, 0.5, 0.5, 0.31)) - 0.018, aa, Color(0.80, 0.52, 0.12, 0.65)))
			out = _over(out, _fill(_sdf_tri(u, v, Vector2(0.38, 0.40), Vector2(0.62, 0.40), Vector2(0.5, 0.68)), aa, Color(0.95, 0.52, 0.18)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.40, 0.44, 0.28, 0.03), aa, Color(0.34, 0.60, 0.24)))
			out = _over(out, _fill(_sdf_seg(u, v, 0.5, 0.40, 0.56, 0.28, 0.03), aa, Color(0.34, 0.60, 0.24)))
	return out
