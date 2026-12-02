extends Control
## Ruleta diaria. Una tirada al dia (mas las que conceda el gajo "Otra"), con
## racha de dias seguidos que sube las monedas. Sin class_name a proposito:
## sin pasar por el editor Godot no registra clases nuevas. Main la carga con
## preload.
##
## El gajo ganador se sortea ANTES de girar (Progreso.sortear) y la rueda se
## frena justo en el: la animacion es teatro, la probabilidad son los pesos.

signal premio(i: int)
signal cerrada()

const GIRO := 4.2                 ## segundos de giro
const VUELTAS := 6                ## vueltas completas antes de frenar

const SURF := Color(0.972, 0.974, 0.977)
const INK := Color(0.106, 0.122, 0.141)
const INK_2 := Color(0.353, 0.388, 0.427)
const ORANGE := Color(0.933, 0.388, 0.071)
const ORANGE_DK := Color(0.808, 0.345, 0.047)

var rng := RandomNumberGenerator.new()

var _panel: PanelContainer
var _rueda: Control
var _boton: Button
var _racha: Label
var _resultado: Label
var _rot := 0.0
var _desde := 0.0
var _hasta := 0.0
var _t := -1.0                    ## <0 = quieta
var _gajo := -1
var _ultimo_tick := 0
var _pulso := 0.0
var _polys: Array[PackedVector2Array] = []
var _radio := 0.0


func _ready() -> void:
	rng.randomize()
	# Cuelga de un CanvasLayer, no de un Control: las anclas irian contra un
	# rectangulo de 0x0 y la hoja salia en la esquina. Se mide con el viewport.
	get_viewport().size_changed.connect(_medir)
	_medir()
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var velo := ColorRect.new()
	velo.color = Color(0.05, 0.06, 0.08, 0.55)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if _t < 0.0 and ((ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed)):
			cerrar())
	add_child(velo)

	_panel = PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = SURF
	ps.set_corner_radius_all(18)
	ps.content_margin_left = 18; ps.content_margin_right = 18
	ps.content_margin_top = 14; ps.content_margin_bottom = 16
	ps.shadow_color = Color(0, 0, 0, 0.35); ps.shadow_size = 24; ps.shadow_offset = Vector2(0, 6)
	_panel.add_theme_stylebox_override("panel", ps)
	add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)

	var titulo := _lbl("Ruleta diaria", 22, INK, "Black")
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(titulo)
	_racha = _lbl("", 14, ORANGE_DK, "Bold")
	_racha.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_racha)

	_rueda = Control.new()
	_rueda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rueda.draw.connect(_dibujar)
	_rueda.resized.connect(_preparar)
	v.add_child(_rueda)

	_resultado = _lbl("", 16, INK, "Bold")
	_resultado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_resultado)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(fila)
	_boton = Button.new()
	_boton.text = "GIRAR"
	_boton.custom_minimum_size = Vector2(170, 52)
	_boton.focus_mode = Control.FOCUS_NONE
	_boton.add_theme_font_override("font", Cfg.fuente("Black"))
	_boton.add_theme_font_size_override("font_size", 20)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(26)
		s.bg_color = ORANGE if st != "disabled" else Color(0.80, 0.82, 0.85)
		if st == "pressed":
			s.bg_color = ORANGE_DK
		s.shadow_color = Color(0, 0, 0, 0.18); s.shadow_size = 6; s.shadow_offset = Vector2(0, 3)
		_boton.add_theme_stylebox_override(st, s)
	_boton.add_theme_color_override("font_color", Color.WHITE)
	_boton.add_theme_color_override("font_hover_color", Color.WHITE)
	_boton.add_theme_color_override("font_pressed_color", Color.WHITE)
	_boton.add_theme_color_override("font_disabled_color", INK_2)
	_boton.pressed.connect(_girar)
	fila.add_child(_boton)
	var cerrar_b := Button.new()
	cerrar_b.text = "Cerrar"
	cerrar_b.custom_minimum_size = Vector2(110, 52)
	cerrar_b.focus_mode = Control.FOCUS_NONE
	cerrar_b.add_theme_font_override("font", Cfg.fuente("Bold"))
	cerrar_b.add_theme_font_size_override("font_size", 16)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(26)
		s.bg_color = Color(0.925, 0.932, 0.940)
		cerrar_b.add_theme_stylebox_override(st, s)
	cerrar_b.add_theme_color_override("font_color", INK)
	cerrar_b.add_theme_color_override("font_hover_color", INK)
	cerrar_b.pressed.connect(func() -> void:
		if _t < 0.0:
			cerrar())
	fila.add_child(cerrar_b)

	resized.connect(_colocar)
	set_process(false)


func _lbl(txt: String, px: int, col: Color, peso: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", Cfg.fuente(peso))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l


func _medir() -> void:
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size


## Rueda cuadrada que cabe en la pantalla con su marco y sus botones.
func _colocar() -> void:
	var lado := clampf(minf(size.x * 0.80, size.y - 230.0), 180.0, 420.0)
	_rueda.custom_minimum_size = Vector2(lado, lado)
	_panel.reset_size()
	_panel.position = (size - _panel.size) * 0.5


func abrir() -> void:
	_medir()
	visible = true
	_resultado.text = ""
	_refrescar()
	_colocar.call_deferred()
	set_process(true)


func cerrar() -> void:
	visible = false
	set_process(false)
	cerrada.emit()


func disponible() -> bool:
	return Progreso.puede_tirar(Progreso.hoy())


func _refrescar() -> void:
	var ok := disponible()
	_boton.disabled = not ok or _t >= 0.0
	_boton.text = "GIRAR" if ok else "MAÑANA"
	if Progreso.racha > 0:
		_racha.text = "Racha de %d %s · monedas +%d %%" % [Progreso.racha,
			"dia" if Progreso.racha == 1 else "dias", int(round((Progreso.racha_mult() - 1.0) * 100.0))]
	else:
		_racha.text = "Vuelve cada dia: la racha sube las monedas"
	if Progreso.tirada_extra:
		_racha.text = "¡Tirada extra!"


func _girar() -> void:
	if _t >= 0.0 or not disponible():
		return
	_gajo = Progreso.sortear(rng)
	var seg := TAU / Progreso.PREMIOS.size()
	# Pequeña holgura dentro del gajo para que no pare siempre en el centro.
	var dentro := rng.randf_range(-0.32, 0.32) * seg
	var destino := -((_gajo + 0.5) * seg + dentro)
	_desde = _rot
	var delta := fposmod(destino - _rot, TAU)
	_hasta = _rot + delta + VUELTAS * TAU
	_t = 0.0
	_ultimo_tick = int(floor(_rot / seg))
	_boton.disabled = true
	_resultado.text = ""
	Sfx.click()


func _process(dt: float) -> void:
	_pulso += dt
	if _t >= 0.0:
		_t += dt
		var u := clampf(_t / GIRO, 0.0, 1.0)
		# Frenado de rueda real: cubica hacia fuera.
		var e := 1.0 - pow(1.0 - u, 3.0)
		_rot = lerpf(_desde, _hasta, e)
		var seg := TAU / Progreso.PREMIOS.size()
		var tick := int(floor(_rot / seg))
		if tick != _ultimo_tick:
			_ultimo_tick = tick
			Sfx.click()
		if u >= 1.0:
			_t = -1.0
			_rot = fposmod(_rot, TAU)
			Progreso.anotar_tirada(Progreso.hoy())
			premio.emit(_gajo)
			_resultado.text = _texto_premio(_gajo)
			_refrescar()
	_rueda.queue_redraw()


func _texto_premio(i: int) -> String:
	var p: Dictionary = Progreso.PREMIOS[i]
	match String(p["kind"]):
		"coins": return "¡%d monedas!" % int(round(int(p["n"]) * Progreso.racha_mult()))
		"seeds": return "¡%d semillas!" % int(p["n"])
		"boost": return "¡Monedas dobles %d min!" % int(int(p["n"]) / 60)
		"ropa": return "¡Ropa nueva para tu personaje!"
		"respin": return "¡Otra tirada!"
	return ""


## Gajos en coordenadas de la rueda (centro 0,0). Se cachean al cambiar de
## tamaño; por fotograma solo se rota con draw_set_transform.
func _preparar() -> void:
	_radio = minf(_rueda.size.x, _rueda.size.y) * 0.5 - 8.0
	_polys.clear()
	var n := Progreso.PREMIOS.size()
	var seg := TAU / n
	for i in n:
		var pts := PackedVector2Array()
		pts.append(Vector2.ZERO)
		var a0 := -PI * 0.5 + i * seg
		for k in 17:
			var a := a0 + seg * k / 16.0
			pts.append(Vector2(cos(a), sin(a)) * _radio)
		_polys.append(pts)


func _dibujar() -> void:
	if _polys.is_empty():
		_preparar()
	var c := _rueda.size * 0.5
	var n := Progreso.PREMIOS.size()
	var seg := TAU / n
	# Aro exterior con luces que parpadean: feria.
	_rueda.draw_circle(c, _radio + 8.0, Color(0.20, 0.16, 0.14))
	for k in 24:
		var a := TAU * k / 24.0
		var on := (int(_pulso * 6.0) + k) % 2 == 0
		_rueda.draw_circle(c + Vector2(cos(a), sin(a)) * (_radio + 4.0), 3.0,
			Color(1.0, 0.92, 0.55) if on else Color(0.55, 0.42, 0.30))
	_rueda.draw_set_transform(c, _rot)
	var font := Cfg.fuente("Black")
	for i in n:
		var col: Color = Progreso.PREMIOS[i]["color"]
		_rueda.draw_colored_polygon(_polys[i], col)
	for i in n:
		var a := -PI * 0.5 + (i + 1) * seg
		_rueda.draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * _radio, Color(1, 1, 1, 0.85), 2.0, true)
	# Rotulos radiales, leyendo desde el centro hacia fuera.
	for i in n:
		var am := -PI * 0.5 + (i + 0.5) * seg + _rot
		_rueda.draw_set_transform(c, am)
		var txt := String(Progreso.PREMIOS[i]["name"])
		var fs := int(clampf(_radio * 0.10, 11.0, 22.0))
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos := Vector2(_radio * 0.92 - w, fs * 0.35)
		_rueda.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.35))
		_rueda.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	_rueda.draw_set_transform(Vector2.ZERO, 0.0)
	# Buje central y puntero fijo arriba.
	_rueda.draw_circle(c, _radio * 0.16, Color.WHITE)
	_rueda.draw_circle(c, _radio * 0.11, ORANGE)
	var tip := c + Vector2(0, -_radio + 14.0)
	var pts := PackedVector2Array([tip, c + Vector2(-14, -_radio - 14.0), c + Vector2(14, -_radio - 14.0)])
	_rueda.draw_colored_polygon(pts, Color(0.95, 0.95, 0.97))
	_rueda.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), INK, 2.0, true)
