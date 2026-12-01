extends Control
class_name Hud
## Interfaz y controles tactiles. Todo en codigo, sin res/layout.
##
## Estetica: menus tipo juego de granja / mejoras (pergamino y madera, oro para
## las monedas, tarjetas de mejora con icono y estado); HUD de superviviencia
## (cristal oscuro calido, cartel de sector, zurron de carga, boton redondo de
## recoger). Los iconos salen de Icons.gd, dibujados por codigo.
##
## Reparto de la pantalla en horizontal:
##   mitad izquierda  -> joystick que nace donde cae el pulgar
##   mitad derecha    -> mirada por arrastre
##   botones encima   -> Godot entrega el toque al control de mas arriba

signal harvest_changed(down: bool)
signal dump_pressed()
signal plant_pressed()
signal shop_toggled()
signal buy_tool(level: int)
signal quality_cycled()
signal seeds_toggled()
signal seed_sell(variety: int)
signal seed_fuse(variety: int)
signal options_toggled()
signal buy_branch(level: int, branch: int)
signal buy_skin(index: int)

# --- paleta HUD (superviviencia, cristal oscuro) ---
const GOLD := Color(1.00, 0.80, 0.28)
const GOLD_DK := Color(0.80, 0.52, 0.12)
const LEAF := Color(0.47, 0.82, 0.36)
const LEAF_DK := Color(0.24, 0.55, 0.22)
const CARROT := Color(0.96, 0.55, 0.20)
const RED := Color(0.90, 0.35, 0.30)
const AMBAR := Color(1.0, 0.66, 0.22)
const CREAM := Color(0.97, 0.94, 0.87)
const HEAT_MAX := 5             ## niveles de vigilancia del vecino (ver Raid.gd)
const DIM := Color(0.74, 0.72, 0.64)
const GLASS := Color(0.07, 0.065, 0.05, 0.84)
const KRAFT := Color(0.40, 0.30, 0.19)
const KRAFT_LT := Color(0.72, 0.56, 0.36)
const INK_DK := Color(0.13, 0.08, 0.05)
const GLASS2 := Color(0.10, 0.09, 0.07, 0.90)
const EDGE := Color(1.0, 0.85, 0.50, 0.12)
# --- paleta menu (granja, pergamino y madera) ---
const WOOD := Color(0.24, 0.155, 0.08)
const WOOD_LT := Color(0.46, 0.31, 0.16)
const PARCH := Color(0.95, 0.89, 0.76)
const PARCH_DK := Color(0.88, 0.80, 0.63)
const INK := Color(0.22, 0.16, 0.10)
const INK_DIM := Color(0.48, 0.39, 0.28)
const TOOL_ICONS := ["cepillo", "cucharilla", "desplantador", "horca", "aspirador", "lsd9"]

var move_vec := Vector2.ZERO
var look_delta := Vector2.ZERO
var harvesting := false

var _joy_zone: Control
var _look_zone: Control
var _joy_origin := Vector2.ZERO
var _joy_now := Vector2.ZERO
var _joy_touch := -1
const JOY_R := 86.0

## Retícula única del chasis: margen exterior y hueco entre piezas (px, base 8).
## Todo el HUD y los menús se colocan con estas dos cifras, nada suelto.
const MARGEN := 28.0
## Holgura extra dentro del area segura: esquinas redondeadas y bordes de
## pantalla que el sistema no declara como recortados.
const SEGURO := 16.0
const HUECO := 10.0
const PIEZA_TOP_H := 92.0
const BOTON_GRANDE := 168.0
const BOTON_PEQ := 96.0

var _sector_name: Label
var _sector_bar: ProgressBar
var _sector_pct: Label
var _sector_count: Label
var _field_pct: Label
var _heat_panel: PanelContainer
var _heat_lbl: Label
var _money: Label
var _fps: Label
var _load_bar: ProgressBar
var _load_txt: Label
var _tool_txt: Label
var _tool_icon: TextureRect
var _reticle: Control
var _btn_dump: Button
var _btn_plant: Button
var _btn_shop: Button
var _btn_harvest: Button
var _shop: PanelContainer
var _shop_dim: ColorRect
var _shop_coins: Label
var _seeds_count: Label
var _seeds: PanelContainer
var _seed_rows: Array[Dictionary] = []
var _seed_dot_styles := {}
var _options: PanelContainer
var _sens_lbl: Label
var _opt_btns := {}
var _shop_rows: Array[Dictionary] = []
var _up_title: Label
var _up_sub: Label
var _up_lineage: Label
var _seed_sub: Label
var _tool_strip: ScrollContainer
var _seed_strip: ScrollContainer
var _tree: Control
var _tree_root: PanelContainer
var _up_branch: Array[Button] = []
var _up_skin: Array[Button] = []
var _up_level := 0
var _toast_panel: PanelContainer
var _sector_panel: PanelContainer
var _toast: Label
var _toast_t := 0.0
var _hint: Label
var _ret_hot := 0.0
var _fps_t := 0.0
var _can_dump := false


func _ready() -> void:
	# El rectangulo del raiz se fija a mano contra la ventana. Un Control cuyo
	# padre no es un Control (aqui cuelga de un CanvasLayer) ancla contra 0x0 y
	# todo hijo con ancla fraccionaria mediria cero.
	# Ancla en la esquina y el tamano va por offsets: con anclas opuestas
	# distintas, Godot descarta un size asignado y avisa en cada arranque.
	anchor_left = 0.0; anchor_top = 0.0; anchor_right = 0.0; anchor_bottom = 0.0
	offset_left = 0.0; offset_top = 0.0; offset_right = 0.0; offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit()
	get_viewport().size_changed.connect(_fit)
	_build_zones()
	_build_top()
	_build_reticle()
	_build_bottom()
	_build_shop()
	_fit()  # el fondo atenuado se crea despues del primer ajuste
	_apply_focus_theme()
	_build_options()
	_build_toast()
	apply_handed()
	Settings.changed.connect(_on_settings)


func _fit() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x > 0.0 and vp.y > 0.0:
		# Todo el HUD vive dentro del area segura: muescas, barras del sistema
		# y la holgura de los bordes. Asi ningun cartel queda recortado.
		var r := _area_segura(vp)
		position = r.position
		size = r.size
		# El fondo atenuado de los menus cubre la pantalla entera, no solo el area.
		if _shop_dim:
			_shop_dim.offset_left = -r.position.x
			_shop_dim.offset_top = -r.position.y
			_shop_dim.offset_right = vp.x - r.position.x
			_shop_dim.offset_bottom = vp.y - r.position.y
		if _shop:
			_fit_shop()


## Area segura en coordenadas del viewport. get_display_safe_area() viene en
## pixeles fisicos; el stretch del proyecto los escala con el factor final.
func _area_segura(vp: Vector2) -> Rect2:
	var full := Rect2(Vector2.ZERO, vp)
	var k := get_viewport().get_final_transform().get_scale().x
	var sa := Rect2(DisplayServer.get_display_safe_area())
	if k > 0.0 and sa.size.x > 0.0 and sa.size.y > 0.0:
		full = Rect2(sa.position / k, sa.size / k)
	return full.grow_individual(-SEGURO, -SEGURO, -SEGURO, -SEGURO)


## El menu se ajusta a la pantalla: en un movil bajo las tarjetas se desplazan
## en vez de salirse. Nunca mas ancho que la ventana menos un margen.
func _fit_shop() -> void:
	_fit_shop_panel(_shop, 660.0, 576.0)


func _fit_shop_panel(panel: Control, maxw: float, maxh: float) -> void:
	# Medida del propio HUD (ya es el area segura), no de la ventana entera.
	var vp := size
	var w := minf(maxw, vp.x - 2.0 * MARGEN)
	var h := minf(maxh, vp.y - 2.0 * MARGEN)
	_place(panel, 0.5, 0.5, Vector2(-w * 0.5, -h * 0.5), Vector2(w, h))


# -------------------------------------------------------------- iconos ---

func _ic(kind: String, px: int, col := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.get_icon(kind, px, col)
	t.custom_minimum_size = Vector2(px, px)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# -------------------------------------------------------------- estilos ---

func _glass(bg := KRAFT) -> StyleBox:
	# Dibujo animado: contorno de tinta, relleno plano y sombra dura (UiSkin.cartoon).
	return UiSkin.cartoon(bg, 13, INK_DK)


## Ningun texto baja de 14 px de diseno: por debajo no se lee en un movil.
const TEXTO_MIN := 14
# Arbol de mejoras: ancestro, fila de ramas, fila de mangos colgando de un tronco.
const TREE_H := 240.0
const TREE_ROOT_H := 84.0
const TREE_BR_Y := 102.0
const TREE_BR_H := 52.0
const TREE_SK_Y := 180.0
const TREE_SK_H := 44.0
const TREE_INSET := 22.0
const TREE_SPINE := 14.0
const TREE_GAP := 8.0
const TREE_GAP_SK := 4.0

## Tamano de texto de los ajustes aplicado a cada fuente explicita.
func _fs(n: int) -> int:
	return roundi(maxi(n, TEXTO_MIN) * Settings.text_scale)


func _lbl(txt: String, size: int, col := CREAM, outline := 4) -> Label:
	var l := Label.new()
	l.text = txt
	# Peso por tamano: cifras grandes en Black, cabeceras en Bold, resto en Medium.
	var peso := "Black" if size >= 22 else ("Bold" if size >= 18 else "Medium")
	l.add_theme_font_override("font", Cfg.fuente(peso))
	l.add_theme_font_size_override("font_size", _fs(size))
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.72))
	return l


func _bar(col: Color, h: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	b.max_value = 100.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.42)
	bg.set_corner_radius_all(h / 2)
	bg.set_border_width_all(1)
	bg.border_color = Color(0, 0, 0, 0.3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(h / 2)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


## Boton redondo/pildora del HUD (cristal oscuro, filo de oro al pulsar).
func _button(txt: String, size: Vector2, font := 17, accent := false) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", _fs(font))
	b.add_theme_font_override("font", Cfg.fuente("Bold"))
	b.add_theme_constant_override("outline_size", 4)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	var rad := int(minf(size.x, size.y) * 0.30)
	var bg: Color = GLASS2 if not accent else Color(0.40, 0.26, 0.05, 0.96)
	var bcol := Color(1.0, 0.82, 0.42, 0.55) if not accent else Color(GOLD.r, GOLD.g, GOLD.b, 0.85)
	var base := UiSkin.box(bg, rad, bcol, true, true, true)
	var hov := UiSkin.box(bg.lightened(0.10), rad, bcol, true, true, true)
	var prs := UiSkin.box(GOLD.darkened(0.05), rad, Color(1, 1, 1, 0.7), false, false, false)
	var dis := UiSkin.box(Color(0.12, 0.12, 0.11, 0.7), rad, Color(1, 1, 1, 0.08), true, false, false)
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_color", CREAM if not accent else GOLD)
	b.add_theme_color_override("font_pressed_color", Color(0.12, 0.09, 0.02))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.5))
	return b


# --------------------------------------------------- zonas de dedo ---

func _build_zones() -> void:
	_joy_zone = Control.new()
	_joy_zone.name = "ZonaJoystick"
	_joy_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	_joy_zone.anchor_right = 0.46
	_joy_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	_joy_zone.gui_input.connect(_on_joy_input)
	_joy_zone.draw.connect(_draw_joy)
	add_child(_joy_zone)

	_look_zone = Control.new()
	_look_zone.name = "ZonaMirada"
	_look_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	_look_zone.anchor_left = 0.46
	_look_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	_look_zone.gui_input.connect(_on_look_input)
	add_child(_look_zone)


func _on_joy_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed and _joy_touch < 0:
			_joy_touch = ev.index
			_joy_origin = ev.position
			_joy_now = ev.position
		elif not ev.pressed and ev.index == _joy_touch:
			_joy_touch = -1
			move_vec = Vector2.ZERO
		_joy_zone.queue_redraw()
	elif ev is InputEventScreenDrag and ev.index == _joy_touch:
		_joy_now = ev.position
		_update_joy()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_joy_touch = 1000
			_joy_origin = ev.position
			_joy_now = ev.position
		else:
			_joy_touch = -1
			move_vec = Vector2.ZERO
		_joy_zone.queue_redraw()
	elif ev is InputEventMouseMotion and _joy_touch == 1000:
		_joy_now = ev.position
		_update_joy()


func _update_joy() -> void:
	var d := _joy_now - _joy_origin
	if d.length() < 9.0:
		move_vec = Vector2.ZERO
	else:
		var v := d / JOY_R
		if v.length() > 1.0:
			v = v.normalized()
			_joy_origin = _joy_now - v * JOY_R
		move_vec = Vector2(v.x, -v.y)
	_joy_zone.queue_redraw()


func _draw_joy() -> void:
	if _joy_touch < 0:
		return
	var c := _joy_zone
	c.draw_circle(_joy_origin, JOY_R, Color(1, 1, 1, 0.05))
	c.draw_arc(_joy_origin, JOY_R, 0, TAU, 48, Color(GOLD.r, GOLD.g, GOLD.b, 0.22), 2.0, true)
	var knob := _joy_origin + Vector2(move_vec.x, -move_vec.y) * JOY_R
	c.draw_circle(knob, 30.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.32))
	c.draw_arc(knob, 30.0, 0, TAU, 32, GOLD, 2.5, true)


func _on_look_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed and _look_touch < 0:
			_look_touch = ev.index
		elif not ev.pressed and ev.index == _look_touch:
			_look_touch = -1
	elif ev is InputEventScreenDrag and ev.index == _look_touch:
		look_delta += ev.relative * Cfg.LOOK_SENS_TOUCH * Settings.sens
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		look_delta += ev.relative * Cfg.LOOK_SENS_TOUCH * Settings.sens

var _look_touch := -1


# ------------------------------------------------------------- arriba ---

func _build_top() -> void:
	# Cartel de sector, arriba a la izquierda: estilo ticket de encargo.
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _glass())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(p, 0.0, 0.0, Vector2(MARGEN, MARGEN), Vector2(306, PIEZA_TOP_H))
	_sector_panel = p
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	v.add_child(row)
	row.add_child(_ic("carrot", 22, CARROT))
	_sector_name = _lbl("Sector —", 22, GOLD)
	_sector_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sector_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_sector_name)
	_sector_pct = _lbl("0 %", 22, CREAM)
	_sector_pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_sector_pct)
	_sector_bar = _bar(GOLD, 9)
	v.add_child(_sector_bar)
	_sector_count = _lbl("0 / 100", 17, DIM, 3)
	_sector_count.add_theme_font_override("font", Cfg.fuente_ancha())
	v.add_child(_sector_count)

	# Centro arriba: progreso del campo, un galon fino.
	var fp := PanelContainer.new()
	fp.add_theme_stylebox_override("panel", _glass(Color(0.06, 0.055, 0.045, 0.6)))
	fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(fp, 0.5, 0.0, Vector2(-92, MARGEN), Vector2(184, 34))
	add_child(fp)
	_field_pct = _lbl("0,0 %", 18, DIM, 3)
	_field_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fp.add_child(_field_pct)

	# Vigilancia del vecino: solo aparece cuando hay algo que ver.
	_heat_panel = PanelContainer.new()
	_heat_panel.add_theme_stylebox_override("panel", _glass(Color(0.06, 0.055, 0.045, 0.6)))
	_heat_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_heat_panel, 0.5, 0.0, Vector2(-92, MARGEN + 42), Vector2(184, 28))
	_heat_panel.visible = false
	add_child(_heat_panel)
	_heat_lbl = _lbl("", 15, RED, 2)
	_heat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heat_panel.add_child(_heat_lbl)

	# Derecha arriba: bolsa de monedas con glifo.
	var rp := PanelContainer.new()
	rp.add_theme_stylebox_override("panel", _glass())
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(rp, 1.0, 0.0, Vector2(-MARGEN - 196.0, MARGEN), Vector2(196, PIEZA_TOP_H))
	# Si el texto pide mas ancho, el cartel crece hacia la izquierda y no se sale
	# por el borde de la pantalla.
	rp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 2)
	rp.add_child(rv)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 6)
	mrow.alignment = BoxContainer.ALIGNMENT_END
	rv.add_child(mrow)
	mrow.add_child(_ic("coin", 24, GOLD))
	_money = _lbl("0", 28, GOLD)
	_money.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mrow.add_child(_money)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	trow.alignment = BoxContainer.ALIGNMENT_END
	rv.add_child(trow)
	_tool_icon = _ic("cepillo", 16)
	trow.add_child(_tool_icon)
	_tool_txt = _lbl("Cepillo de dientes", 17, DIM, 3)
	_tool_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	trow.add_child(_tool_txt)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	srow.alignment = BoxContainer.ALIGNMENT_END
	rv.add_child(srow)
	srow.add_child(_ic("semilla", 16))
	_seeds_count = _lbl("0 semillas · 0/8 variedades", 11, Color(0.70, 0.78, 0.6), 2)
	_seeds_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	srow.add_child(_seeds_count)
	_fps = _lbl("— fps · —", 11, Color(0.55, 0.55, 0.5), 2)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps.visible = OS.is_debug_build()  # en la version de jugador no se ve
	rv.add_child(_fps)


func _build_reticle() -> void:
	_reticle = Control.new()
	_reticle.name = "Mira"
	_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.draw.connect(_draw_reticle)
	add_child(_reticle)


func _draw_reticle() -> void:
	var c := _reticle.size * 0.5
	var hot := _ret_hot
	var gap := 6.0 + hot * 7.0
	var len_ := 7.0 + hot * 3.0
	var col := Color(CREAM.r, CREAM.g, CREAM.b, 0.42 + hot * 0.52) if hot < 0.02 \
		else GOLD.lerp(Color.WHITE, hot * 0.35)
	var w := 1.6 + hot * 1.1
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_reticle.draw_line(c + d * gap, c + d * (gap + len_), col, w, true)
	_reticle.draw_circle(c, 1.4 + hot * 2.6, col)
	if hot > 0.01:
		_reticle.draw_arc(c, gap + len_ + 5.0, 0, TAU, 40,
			Color(GOLD.r, GOLD.g, GOLD.b, hot * 0.33), 1.5, true)


# ---------------------------------------------------------------- abajo ---

func _build_bottom() -> void:
	# Zurron de carga: barra ancha centrada, por encima del pulgar.
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", _glass())
	lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sobre la fila de VACIAR/MEJORAS, con el mismo hueco que hay entre piezas.
	_place(lp, 0.5, 1.0, Vector2(-168, -(MARGEN + BOTON_PEQ + HUECO + 56.0)), Vector2(336, 56))
	add_child(lp)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 11)
	lp.add_child(h)
	h.add_child(_ic("cesta", 32))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 3)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(lv)
	_load_txt = _lbl("Carga 0 / 8", 18, CREAM, 3)
	lv.add_child(_load_txt)
	_load_bar = _bar(LEAF, 11)
	lv.add_child(_load_bar)

	# Cluster de pulgar, abajo a la derecha. Boton primario grande y acciones
	# en arco a su alcance, objetivos tactiles amplios.
	_btn_harvest = _round_btn("carrot", Color.WHITE, int(BOTON_GRANDE), true, "RECOGER")
	_anclar(_btn_harvest, MARGEN, MARGEN, BOTON_GRANDE, BOTON_GRANDE, Settings.lefty)
	_btn_harvest.button_down.connect(func() -> void:
		harvesting = true
		harvest_changed.emit(true))
	_btn_harvest.button_up.connect(func() -> void:
		harvesting = false
		harvest_changed.emit(false))
	add_child(_btn_harvest)

	_btn_dump = _round_btn("verter", GOLD, int(BOTON_PEQ), false, "VACIAR")
	_anclar(_btn_dump, MARGEN + BOTON_GRANDE + HUECO, MARGEN, BOTON_PEQ, BOTON_PEQ, Settings.lefty)
	_btn_dump.pressed.connect(func() -> void: dump_pressed.emit())
	add_child(_btn_dump)

	_btn_shop = _round_btn("brote", LEAF, int(BOTON_PEQ), false, "MEJORAS")
	_anclar(_btn_shop, MARGEN + BOTON_GRANDE + HUECO + BOTON_PEQ + HUECO, MARGEN, BOTON_PEQ, BOTON_PEQ, Settings.lefty)
	_btn_shop.pressed.connect(func() -> void: shop_toggled.emit())
	add_child(_btn_shop)

	_hint = _lbl("", 20, GOLD, 4)
	_hint.add_theme_font_override("font", Cfg.fuente_ancha())
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Pista al pie: borde inferior alineado con los botones y en el hueco libre
	# junto al cluster del pulgar (en zurdo, al otro lado).
	var libre := MARGEN + BOTON_GRANDE + HUECO + BOTON_PEQ + HUECO + BOTON_PEQ + HUECO
	_hint.anchor_left = 0.0; _hint.anchor_right = 1.0
	_hint.anchor_top = 1.0; _hint.anchor_bottom = 1.0
	_hint.offset_top = -(MARGEN + 26.0); _hint.offset_bottom = -MARGEN
	if Settings.lefty:
		_hint.offset_left = libre; _hint.offset_right = -MARGEN
	else:
		_hint.offset_left = MARGEN; _hint.offset_right = -libre
	add_child(_hint)


## Boton redondo con icono centrado. primary = acento dorado y mas marcado.
func _round_btn(icon: String, icol: Color, dia: int, primary: bool, txt := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(dia, dia)
	b.focus_mode = Control.FOCUS_NONE
	if txt == "":
		b.icon = Icons.get_icon(icon, int(dia * 0.56), icol)
		b.expand_icon = false
	else:
		# Icono arriba, rotulo debajo: los dos centrados en la pieza, sin pisarse.
		var stack := VBoxContainer.new()
		stack.set_anchors_preset(Control.PRESET_FULL_RECT)
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", 4 if not primary else -4)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(stack)
		# Icono y rotulo del mismo color y pegados: el conjunto va centrado en la pieza.
		var tcol := GOLD if primary else CREAM
		var fr := 0.44 if primary else 0.38
		var tr := TextureRect.new()
		tr.texture = Icons.get_icon(icon, int(dia * fr), tcol)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(dia * fr, dia * fr)
		tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(tr)
		# Rotulo en arco, por fuera del disco: el icono queda limpio en el centro.
		# Separacion = la mitad de la altura de la letra (cap ~ 0,7 del cuerpo).
		var fsz := _fs(23 if primary else 21)
		b.add_child(_arc_text(txt, fsz, tcol, dia, fsz * 0.5))
	# Mismo acabado de dibujo animado que el resto de botones: tinta, relleno en
	# escalones y sombra dura. Pulsado cambia de tono y pierde la sombra: se hunde.
	var bg: Color = Color(0.46, 0.30, 0.07) if primary else KRAFT_LT
	var ink := INK_DK
	b.add_theme_stylebox_override("normal", UiSkin.disco(bg, dia, ink))
	b.add_theme_stylebox_override("hover", UiSkin.disco(bg.lightened(0.08), dia, ink))
	b.add_theme_stylebox_override("pressed", UiSkin.disco(bg.darkened(0.18), dia, ink))
	b.add_theme_stylebox_override("disabled", UiSkin.disco(Color(0.58, 0.53, 0.44), dia, Color(0.30, 0.26, 0.20)))
	return b



## Texto en arco: cada letra va colocada y girada sobre un circulo de radio r
## (centro = centro del boton), con la base en r y la cabeza hacia fuera.
func _arc_text(txt: String, fsz: int, col: Color, dia: float, gap: float) -> Control:
	var font := Cfg.fuente("Bold")
	var r := dia * 0.5 - UiSkin.DISCO_INSET + gap
	var pad := fsz * 2.0 + 4.0
	var d2 := 2.0 * (r + pad)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(d2, d2)
	# El centro del arco es el centro del boton (el hijo se coloca desde su esquina).
	c.position = Vector2(dia * 0.5 - d2 * 0.5, dia * 0.5 - d2 * 0.5)
	c.draw.connect(func() -> void: _dibujar_arco(c, font, txt, fsz, col, r))
	return c


func _dibujar_arco(c: Control, font: Font, txt: String, fsz: int, col: Color, r: float) -> void:
	var ctr := c.size * 0.5
	var ws := PackedFloat32Array()
	var total := 0.0
	for i in txt.length():
		var w := font.get_string_size(txt[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		ws.append(w)
		total += w
	var acc := 0.0
	for i in txt.length():
		var cx := acc + ws[i] * 0.5 - total * 0.5
		acc += ws[i]
		var th := -PI * 0.5 + cx / r
		c.draw_set_transform(ctr + Vector2(cos(th), sin(th)) * r, th + PI * 0.5, Vector2.ONE)
		c.draw_string_outline(font, Vector2(-ws[i] * 0.5, 0), txt[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 4, Color(0, 0, 0, 0.7))
		c.draw_string(font, Vector2(-ws[i] * 0.5, 0), txt[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)



## Pildora de accion: icono a la izquierda, texto a la derecha.
func _icon_pill(txt: String, icon: String, icol: Color) -> Button:
	var b := _button("  " + txt, Vector2(126, 52), 14)
	b.icon = Icons.get_icon(icon, 26, icol)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.expand_icon = false
	return b


# ------------------------------------------------------------------- menu ---

func _build_shop() -> void:
	# Fondo atenuado que ademas bloquea el toque al mundo.
	_shop_dim = ColorRect.new()
	_shop_dim.color = Color(0, 0, 0, 0.55)
	_shop_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_shop_dim.visible = false
	add_child(_shop_dim)

	# Marco de madera con cara de pergamino.
	var frame := StyleBoxFlat.new()
	frame.bg_color = PARCH
	frame.set_border_width_all(6)
	frame.border_color = WOOD
	frame.set_corner_radius_all(20)
	frame.content_margin_left = 20; frame.content_margin_right = 20
	frame.content_margin_top = 16; frame.content_margin_bottom = 16
	frame.shadow_color = Color(0, 0, 0, 0.55); frame.shadow_size = 18

	_shop = PanelContainer.new()
	_shop.add_theme_stylebox_override("panel", frame)
	_shop.visible = false
	add_child(_shop)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_shop.add_child(v)

	# Cabecera: estandarte de madera.
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UiSkin.box(WOOD_LT, 12, Color(0.98, 0.88, 0.62, 0.6), true, true, true))
	v.add_child(head)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	head.add_child(hrow)
	hrow.add_child(_ic("sello", 30))
	var htxt := VBoxContainer.new()
	htxt.add_theme_constant_override("separation", 0)
	htxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(htxt)
	htxt.add_child(_lbl("TALLER DE HERRAMIENTAS", 20, Color(0.98, 0.95, 0.86), 3))
	htxt.add_child(_lbl("Departamento de Superficie Agricola", 11, Color(0.86, 0.78, 0.64), 2))
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	hrow.add_child(crow)
	crow.add_child(_ic("coin", 24, GOLD))
	_shop_coins = _lbl("0", 20, GOLD)
	_shop_coins.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crow.add_child(_shop_coins)

	# Tarjetas de herramienta en tira horizontal: la altura del menu no cambia
	# nunca; lo que no cabe se desplaza de lado.
	_tool_strip = _h_strip(v, 214)
	var list := HBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tool_strip.add_child(list)
	for i in Cfg.TOOLS.size():
		list.add_child(_tool_card(i))

	_build_upgrades(v)

	# Pie: calidad y cerrar.
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)
	var q := _wood_button("  CALIDAD", "cog", Color(0.90, 0.92, 0.94))
	q.pressed.connect(func() -> void: quality_cycled.emit())
	foot.add_child(q)
	var sd := _wood_button("  SEMILLERO", "semilla", Color(0.7, 0.85, 0.5))
	sd.pressed.connect(func() -> void: seeds_toggled.emit())
	foot.add_child(sd)
	var aj := _wood_button("  AJUSTES", "cog", Color(0.9, 0.92, 0.94))
	aj.pressed.connect(func() -> void: options_toggled.emit())
	foot.add_child(aj)
	var cl := _wood_button("  CERRAR", "equis", Color(0.95, 0.6, 0.55))
	cl.pressed.connect(func() -> void: shop_toggled.emit())
	foot.add_child(cl)

	_build_seeds()


## Tarjeta de una herramienta: medallon con icono y escalon, nombre, chips de
## stats y boton de estado a la derecha.
func _tool_card(i: int) -> PanelContainer:
	var t: Dictionary = Cfg.TOOLS[i]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(204, 0)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cs := StyleBoxFlat.new()
	cs.bg_color = PARCH_DK
	cs.set_corner_radius_all(12)
	cs.set_border_width_all(2)
	cs.border_color = Color(WOOD_LT.r, WOOD_LT.g, WOOD_LT.b, 0.5)
	cs.border_width_top = 2
	cs.content_margin_left = 10; cs.content_margin_right = 10
	cs.content_margin_top = 8; cs.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", cs)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)

	# Medallon centrado con el icono y el escalon.
	var med := PanelContainer.new()
	med.add_theme_stylebox_override("panel", UiSkin.box(WOOD_LT.darkened(0.05), 11, Color(0.98, 0.88, 0.62, 0.55), true, true, true))
	med.custom_minimum_size = Vector2(52, 52)
	med.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(med)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 0)
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	med.add_child(mv)
	var mi := _ic(TOOL_ICONS[i], 28)
	mi.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mv.add_child(mi)
	var tier := _lbl("Nv %d" % (i + 1), 10, Color(0.92, 0.86, 0.72), 2)
	tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(tier)

	var nm := _lbl(t["name"], 16, INK, 0)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(nm)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 4)
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(chips)
	chips.add_child(_chip("rayo", "%.0f/s" % t["rate"], GOLD))
	chips.add_child(_chip("regla", "%.1f m" % t["range"], Color(0.60, 0.50, 0.22)))
	chips.add_child(_chip("cesta", "%d" % t["load"], LEAF_DK))

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	var b := _wood_button("—", "", GOLD)
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lvl := i
	b.pressed.connect(func() -> void: buy_tool.emit(lvl))
	col.add_child(b)

	_shop_rows.append({ "btn": b, "card": card, "style": cs })
	return card


## Tira horizontal con altura fija: sin desplazamiento vertical en los menus.
func _h_strip(parent: VBoxContainer, card_h: int) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, card_h)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(sc)
	return sc


## Panel de mejoras de la herramienta en uso: tres ramas y cinco skins del mango.
func _build_upgrades(v: VBoxContainer) -> void:
	var box := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = PARCH_DK
	cs.set_corner_radius_all(12)
	cs.content_margin_left = 12; cs.content_margin_right = 12
	cs.content_margin_top = 8; cs.content_margin_bottom = 8
	box.add_theme_stylebox_override("panel", cs)
	v.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	box.add_child(col)

	# Arbol genealogico: ancestro (la herramienta) arriba, ramas debajo y mangos
	# colgando de un tronco a la izquierda. Los nodos se colocan a mano en _layout_tree.
	_tree = Control.new()
	_tree.custom_minimum_size = Vector2(0, TREE_H)
	_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree.draw.connect(_dibujar_linaje)
	_tree.resized.connect(_layout_tree)
	col.add_child(_tree)

	_tree_root = PanelContainer.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = INK
	rs.set_corner_radius_all(10)
	rs.content_margin_left = 10; rs.content_margin_right = 10
	rs.content_margin_top = 4; rs.content_margin_bottom = 4
	_tree_root.add_theme_stylebox_override("panel", rs)
	_tree.add_child(_tree_root)
	var raiz := VBoxContainer.new()
	raiz.add_theme_constant_override("separation", 0)
	_tree_root.add_child(raiz)
	_up_title = _lbl("", 16, Color(1.0, 0.96, 0.84), 0)
	_up_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	raiz.add_child(_up_title)
	# Efecto de la rama elegida (o la invitacion a elegir).
	_up_sub = _lbl("", 12, Color(0.92, 0.84, 0.66), 0)
	_up_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	raiz.add_child(_up_sub)
	# Linaje: lo que llevas de cada herramienta. Nada se apila entre ellas.
	_up_lineage = _lbl("", 11, Color(0.70, 0.64, 0.52), 0)
	_up_lineage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	raiz.add_child(_up_lineage)

	for k in Progreso.BRANCHES.size():
		var bid := k + 1
		var btn := _wood_button("", Progreso.BRANCHES[k]["icon"], GOLD)
		btn.custom_minimum_size = Vector2(0, TREE_BR_H)
		btn.add_theme_font_size_override("font_size", _fs(12))
		btn.pressed.connect(func() -> void: buy_branch.emit(_up_level, bid))
		_tree.add_child(btn)
		_up_branch.append(btn)

	for k in Progreso.SKINS.size():
		var sid := k
		var sb := _wood_button("", "", GOLD)
		sb.custom_minimum_size = Vector2(0, TREE_SK_H)
		sb.add_theme_font_size_override("font_size", _fs(12))
		sb.pressed.connect(func() -> void: buy_skin.emit(sid))
		_tree.add_child(sb)
		_up_skin.append(sb)
	_layout_tree()


## Coloca ancestro, ramas y mangos según el ancho disponible.
func _layout_tree() -> void:
	if _tree == null or _tree.size.x < 1.0:
		return
	var w := _tree.size.x
	var area := w - TREE_INSET
	var cx := TREE_INSET + area * 0.5
	var rw := minf(area, 300.0)
	_tree_root.position = Vector2(cx - rw * 0.5, 0.0)
	_tree_root.size = Vector2(rw, TREE_ROOT_H)
	var bw := (area - 2.0 * TREE_GAP) / 3.0
	for k in _up_branch.size():
		_up_branch[k].position = Vector2(TREE_INSET + k * (bw + TREE_GAP), TREE_BR_Y)
		_up_branch[k].size = Vector2(bw, TREE_BR_H)
	var sw := (area - 4.0 * TREE_GAP_SK) / 5.0
	for k in _up_skin.size():
		_up_skin[k].position = Vector2(TREE_INSET + k * (sw + TREE_GAP_SK), TREE_SK_Y)
		_up_skin[k].size = Vector2(sw, TREE_SK_H)
	_tree.queue_redraw()


## Lineas del arbol: bus de ramas bajo el ancestro, tronco izquierdo hasta los mangos.
func _dibujar_linaje() -> void:
	var w := _tree.size.x
	if w < 1.0 or _up_branch.size() == 0 or _up_skin.size() == 0:
		return
	var linea := Color(0.22, 0.16, 0.10, 0.8)
	var grosor := 2.0
	var cx := TREE_INSET + (w - TREE_INSET) * 0.5
	var root_bot := TREE_ROOT_H
	var bus_y := (root_bot + TREE_BR_Y) * 0.5
	_tree.draw_line(Vector2(cx, root_bot), Vector2(cx, bus_y), linea, grosor, true)
	var first_x := _up_branch[0].position.x + _up_branch[0].size.x * 0.5
	var last_x := _up_branch[_up_branch.size() - 1].position.x + _up_branch[_up_branch.size() - 1].size.x * 0.5
	_tree.draw_line(Vector2(first_x, bus_y), Vector2(last_x, bus_y), linea, grosor, true)
	for b in _up_branch:
		var bx: float = b.position.x + b.size.x * 0.5
		_tree.draw_line(Vector2(bx, bus_y), Vector2(bx, TREE_BR_Y), linea, grosor, true)
	# Tronco: sale por el borde izquierdo del ancestro y baja junto al lateral.
	var root_mid := TREE_ROOT_H * 0.5
	var spine_x := TREE_SPINE
	_tree.draw_line(Vector2(_tree_root.position.x, root_mid), Vector2(spine_x, root_mid), linea, grosor, true)
	var sk_bus := (TREE_BR_Y + TREE_BR_H + TREE_SK_Y) * 0.5
	_tree.draw_line(Vector2(spine_x, root_mid), Vector2(spine_x, sk_bus), linea, grosor, true)
	var s_last := _up_skin[_up_skin.size() - 1].position.x + _up_skin[_up_skin.size() - 1].size.x * 0.5
	_tree.draw_line(Vector2(spine_x, sk_bus), Vector2(s_last, sk_bus), linea, grosor, true)
	for s in _up_skin:
		var sx: float = s.position.x + s.size.x * 0.5
		_tree.draw_line(Vector2(sx, sk_bus), Vector2(sx, TREE_SK_Y), linea, grosor, true)


func _refresh_upgrades(money: int, level: int) -> void:
	_up_level = level
	var chosen := Progreso.branch_of(level)
	var herr := String(Cfg.TOOLS[level]["name"]).to_upper()
	if chosen > 0:
		_up_title.text = "%s · %s" % [herr, String(Progreso.BRANCHES[chosen - 1]["name"]).to_upper()]
		_up_sub.text = String(Progreso.BRANCHES[chosen - 1]["desc"])
	else:
		_up_title.text = "%s · SIN RAMA" % herr
		_up_sub.text = "Elige una rama. Solo una por herramienta."
	_up_lineage.text = _linaje_texto(level)
	var bc := Progreso.branch_cost(level)
	for k in _up_branch.size():
		var b := _up_branch[k]
		var nm: String = Progreso.BRANCHES[k]["name"]
		b.tooltip_text = Progreso.BRANCHES[k]["desc"]
		if chosen == k + 1:
			b.text = nm + "\nEN USO"
			b.icon = Icons.get_icon("check", 18, Color(0.55, 0.95, 0.55))
			b.disabled = true
		elif chosen > 0:
			b.text = nm
			b.icon = Icons.get_icon("lock", 18, Color(0.45, 0.42, 0.40))
			b.disabled = true
		else:
			b.text = "%s\n%d" % [nm, bc]
			b.icon = Icons.get_icon("coin", 18, GOLD)
			b.disabled = money < bc
	for k in _up_skin.size():
		var sb := _up_skin[k]
		var sk: Dictionary = Progreso.SKINS[k]
		sb.tooltip_text = "Mango %s" % sk["name"]
		if Progreso.is_selected(k):
			sb.text = sk["name"] + "\nUSANDO"
			sb.icon = Icons.get_icon("check", 18, Color(0.55, 0.95, 0.55))
			sb.disabled = true
		elif Progreso.owns(k):
			sb.text = sk["name"] + "\nUSAR"
			sb.icon = null
			sb.disabled = false
		elif int(sk["cost"]) > 0:
			sb.text = "%s\n%d" % [sk["name"], int(sk["cost"])]
			sb.icon = Icons.get_icon("coin", 16, GOLD)
			sb.disabled = money < int(sk["cost"])
		else:
			sb.text = "%s\n%d var." % [sk["name"], int(sk["seeds_req"])]
			sb.icon = Icons.get_icon("lock", 16, Color(0.45, 0.42, 0.40))
			sb.disabled = true


## Linaje: cada herramienta que ya llevas con su rama ("Cepillo Vel · Cucharilla —").
## La actual va la ultima; las anteriores conservan su rama aunque ya no se vean.
func _linaje_texto(level: int) -> String:
	var partes: PackedStringArray = []
	for k in range(level + 1):
		var nom := String(Cfg.TOOLS[k]["name"]).split(" ")[0]
		var b := Progreso.branch_of(k)
		var corta := "—" if b == 0 else String(Progreso.BRANCHES[b - 1]["name"]).substr(0, 3)
		partes.append("%s %s" % [nom, corta])
	return "  ›  ".join(partes)


## Chip de estadistica: iconito + valor sobre fondo claro.
func _chip(icon: String, val: String, icol: Color) -> PanelContainer:
	var c := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1.0, 0.98, 0.92, 0.7)
	s.set_corner_radius_all(8)
	s.content_margin_left = 7; s.content_margin_right = 9
	s.content_margin_top = 2; s.content_margin_bottom = 2
	c.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	c.add_child(h)
	h.add_child(_ic(icon, 15, icol))
	h.add_child(_lbl(val, 12, INK, 0))
	return c


## Boton de madera del menu (pergamino): otra familia visual que el HUD.
func _wood_button(txt: String, icon: String, icol: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(132, 44)
	# El icono va del mismo color que el texto, como en los botones redondos.
	var tcol := Color(0.99, 0.96, 0.88)
	b.add_theme_font_size_override("font_size", _fs(15))
	b.add_theme_font_override("font", Cfg.fuente("Bold"))
	if icon != "":
		b.icon = Icons.get_icon(icon, 20, tcol)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.expand_icon = false
	var base := UiSkin.cartoon(KRAFT_LT, 11, INK_DK)
	var hov := UiSkin.cartoon(KRAFT_LT.lightened(0.08), 11, INK_DK)
	var prs := UiSkin.cartoon(GOLD_DK, 11, INK_DK)
	var dis := UiSkin.cartoon(Color(0.58, 0.53, 0.44), 11, Color(0.30, 0.26, 0.20))
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	b.add_theme_color_override("font_disabled_color", Color(0.80, 0.76, 0.68))
	b.add_theme_constant_override("outline_size", 3)
	b.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.05, 0.6))
	return b


func shop_visible() -> bool:
	return _shop.visible


func set_shop(on: bool, money: int, level: int) -> void:
	_shop.visible = on
	_shop_dim.visible = on
	if on:
		_fit_shop()
	if not on:
		return
	_shop_coins.text = Cfg.fmt_num(money)
	_refresh_upgrades(money, level)
	_tool_strip.set_deferred("scroll_horizontal", level * 214)
	_focus_first.call_deferred(_shop)
	for i in _shop_rows.size():
		var b: Button = _shop_rows[i]["btn"]
		var cs: StyleBoxFlat = _shop_rows[i]["style"]
		var cost := int(Cfg.TOOLS[i]["cost"])
		b.disabled = false
		if i == level:
			b.text = "  EN USO"
			b.icon = Icons.get_icon("check", 20, Color(0.55, 0.95, 0.55))
			b.disabled = true
			cs.border_color = GOLD; cs.border_width_left = 7
			cs.bg_color = Color(0.98, 0.92, 0.72)
		elif i < level:
			b.text = "  GUARDADA"
			b.icon = Icons.get_icon("check", 20, Color(0.35, 0.70, 0.35))
			b.disabled = true
			cs.border_color = Color(WOOD_LT.r, WOOD_LT.g, WOOD_LT.b, 0.5)
			cs.border_width_left = 7
			cs.bg_color = PARCH_DK
		elif i == level + 1:
			b.text = "  %d" % cost
			b.icon = Icons.get_icon("coin", 20, GOLD)
			b.disabled = money < cost
			cs.border_color = LEAF if money >= cost else Color(WOOD_LT.r, WOOD_LT.g, WOOD_LT.b, 0.5)
			cs.border_width_left = 7
			cs.bg_color = PARCH_DK
		else:
			b.text = "  %d" % cost
			b.icon = Icons.get_icon("lock", 20, Color(0.45, 0.42, 0.40))
			b.disabled = true
			cs.border_color = Color(WOOD_LT.r, WOOD_LT.g, WOOD_LT.b, 0.4)
			cs.border_width_left = 7
			cs.bg_color = Color(0.82, 0.76, 0.64)


# ----------------------------------------------------------------- semillero ---

func _build_seeds() -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = PARCH
	frame.set_border_width_all(6)
	frame.border_color = WOOD
	frame.set_corner_radius_all(20)
	frame.content_margin_left = 20; frame.content_margin_right = 20
	frame.content_margin_top = 16; frame.content_margin_bottom = 16
	frame.shadow_color = Color(0, 0, 0, 0.55); frame.shadow_size = 18
	_seeds = PanelContainer.new()
	_seeds.add_theme_stylebox_override("panel", frame)
	_seeds.visible = false
	add_child(_seeds)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_seeds.add_child(v)

	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UiSkin.box(Color(0.30, 0.42, 0.20), 12, Color(0.8, 0.92, 0.55, 0.6), true, true, true))
	v.add_child(head)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	head.add_child(hrow)
	hrow.add_child(_ic("semilla", 28))
	var htxt := VBoxContainer.new()
	htxt.add_theme_constant_override("separation", 0)
	htxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(htxt)
	htxt.add_child(_lbl("SEMILLERO", 20, Color(0.98, 0.99, 0.90), 3))
	_seed_sub = _lbl("", 11, Color(0.86, 0.92, 0.76), 2)
	htxt.add_child(_seed_sub)

	_seed_strip = _h_strip(v, 176)
	var slist := HBoxContainer.new()
	slist.add_theme_constant_override("separation", 12)
	slist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_seed_strip.add_child(slist)
	for i in Seeds.VARIEDADES.size():
		slist.add_child(_seed_card(i))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)
	var tl := _wood_button("  AL TALLER", "brote", LEAF)
	tl.pressed.connect(func() -> void: shop_toggled.emit())
	foot.add_child(tl)
	var cl := _wood_button("  CERRAR", "equis", Color(0.95, 0.6, 0.55))
	cl.pressed.connect(func() -> void: seeds_toggled.emit())
	foot.add_child(cl)


func _seed_card(i: int) -> PanelContainer:
	var vr: Dictionary = Seeds.VARIEDADES[i]
	var rc: Color = Seeds.rarity_color(vr["rarity"])
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(230, 0)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cs := StyleBoxFlat.new()
	cs.bg_color = PARCH_DK
	cs.set_corner_radius_all(11)
	cs.set_border_width_all(2)
	cs.border_color = Color(rc.r, rc.g, rc.b, 0.55)
	cs.border_width_top = 2
	cs.content_margin_left = 12; cs.content_margin_right = 12
	cs.content_margin_top = 8; cs.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", cs)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	card.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	var dot := PanelContainer.new()
	var ds := StyleBoxFlat.new()
	ds.bg_color = rc; ds.set_corner_radius_all(9)
	dot.add_theme_stylebox_override("panel", ds)
	_seed_dot_styles[i] = ds
	dot.custom_minimum_size = Vector2(18, 18)
	var dw := Control.new(); dw.custom_minimum_size = Vector2(18, 18)
	dot.add_child(dw)
	top.add_child(dot)
	top.add_child(_lbl(vr["name"], 17, INK, 0))
	var cnt := _lbl("x0", 17, INK, 0)
	cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(cnt)

	col.add_child(_lbl("%s · %s%% de aparicion" % [Seeds.RARITIES[vr["rarity"]], _pct(vr["prob"])], 11, INK_DIM, 0))
	# Barra de probabilidad: 40 % llena la barra.
	var pb := _bar(rc, 9)
	pb.value = minf(float(vr["prob"]) * 2.5, 100.0)
	col.add_child(pb)

	# La semilla grande ocupa el hueco central de la tarjeta, con su color de rareza.
	var mid := CenterContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(mid)
	mid.add_child(_ic("semilla", 84, rc))
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 10)
	col.add_child(acts)
	var vi := i
	var sell := _wood_button("Vender", "coin", GOLD)
	sell.custom_minimum_size = Vector2(0, 40)
	sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell.pressed.connect(func() -> void: seed_sell.emit(vi))
	acts.add_child(sell)
	var fuse := _wood_button("Fundir", "rayo", GOLD)
	fuse.custom_minimum_size = Vector2(0, 40)
	fuse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fuse.pressed.connect(func() -> void: seed_fuse.emit(vi))
	acts.add_child(fuse)
	_seed_rows.append({ "count": cnt, "name": vr["name"], "style": cs, "rarity": int(vr["rarity"]), "sell": sell, "fuse": fuse })
	return card


func _pct(p: float) -> String:
	return ("%.1f" % p) if p < 10.0 else ("%d" % int(p))


func seeds_visible() -> bool:
	return _seeds.visible


func set_seeds(on: bool) -> void:
	_seeds.visible = on
	_shop_dim.visible = on
	if on:
		_fit_shop_panel(_seeds, 680.0, 490.0)
		_focus_first.call_deferred(_seeds)


func update_seeds(total: int, distintas: int, found: PackedInt32Array) -> void:
	if _seed_sub:
		_seed_sub.text = "%d variedades · cobro x%.2f en todo lo que entregas" % [distintas, Seeds.pay_mult()]
	_seeds_count.text = "%d semillas · %d/%d variedades" % [total, distintas, Seeds.VARIEDADES.size()]
	for i in _seed_rows.size():
		var n: int = found[i] if i < found.size() else 0
		var lbl: Label = _seed_rows[i]["count"]
		lbl.text = "x%d" % n
		var cs: StyleBoxFlat = _seed_rows[i]["style"]
		var rc: Color = Seeds.rarity_color(_seed_rows[i]["rarity"])
		cs.border_color = Color(rc.r, rc.g, rc.b, 0.55)
		if _seed_dot_styles.has(i):
			_seed_dot_styles[i].bg_color = rc
		cs.bg_color = PARCH_DK if n > 0 else Color(0.80, 0.76, 0.66)
		lbl.add_theme_color_override("font_color", INK if n > 0 else INK_DIM)
		var sb: Button = _seed_rows[i]["sell"]
		var fb: Button = _seed_rows[i]["fuse"]
		sb.disabled = n <= 1
		fb.disabled = not Seeds.can_fuse(i)


# ------------------------------------------------------------------ ajustes ---

func _build_options() -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = PARCH; frame.set_border_width_all(6); frame.border_color = WOOD
	frame.set_corner_radius_all(20)
	frame.content_margin_left = 20; frame.content_margin_right = 20
	frame.content_margin_top = 16; frame.content_margin_bottom = 16
	frame.shadow_color = Color(0, 0, 0, 0.55); frame.shadow_size = 18
	_options = PanelContainer.new()
	_options.add_theme_stylebox_override("panel", frame)
	_options.visible = false
	add_child(_options)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10)
	_options.add_child(v)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UiSkin.box(WOOD_LT, 12, Color(0.98, 0.88, 0.62, 0.6), true, true, true))
	v.add_child(head)
	var hr := HBoxContainer.new(); hr.add_theme_constant_override("separation", 10); head.add_child(hr)
	hr.add_child(_ic("cog", 26))
	hr.add_child(_lbl("AJUSTES", 20, Color(0.98, 0.95, 0.86), 3))

	# Sensibilidad
	var minus := _wood_button(" -", "", GOLD); minus.custom_minimum_size = Vector2(54, 42)
	minus.pressed.connect(func() -> void: _set_sens(Settings.sens - 0.1))
	_sens_lbl = _lbl("1.0", 17, INK, 0); _sens_lbl.custom_minimum_size = Vector2(46, 0)
	_sens_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := _wood_button(" +", "", GOLD); plus.custom_minimum_size = Vector2(54, 42)
	plus.pressed.connect(func() -> void: _set_sens(Settings.sens + 0.1))
	v.add_child(_opt_card("Sensibilidad de mirada", [minus, _sens_lbl, plus]))

	# Zurdo
	var lb := _wood_button("", "", GOLD); lb.custom_minimum_size = Vector2(110, 42)
	lb.pressed.connect(func() -> void:
		Settings.lefty = not Settings.lefty; Settings.apply())
	_opt_btns["lefty"] = lb
	v.add_child(_opt_card("Controles para zurdos", [lb]))

	# Tamano de texto (se aplica al arrancar la app)
	var tx := _wood_button("", "", GOLD); tx.custom_minimum_size = Vector2(150, 42)
	tx.pressed.connect(func() -> void:
		var pasos := [1.0, 1.25, 1.5]
		var i := pasos.find(Settings.text_scale)
		Settings.text_scale = pasos[(i + 1) % pasos.size()]
		Settings.apply())
	_opt_btns["txt"] = tx
	v.add_child(_opt_card("Tamano de texto (al reiniciar)", [tx]))

	# Movimiento reducido
	var rm := _wood_button("", "", GOLD); rm.custom_minimum_size = Vector2(110, 42)
	rm.pressed.connect(func() -> void:
		Settings.reduce_motion = not Settings.reduce_motion; Settings.apply())
	_opt_btns["rm"] = rm
	v.add_child(_opt_card("Movimiento reducido", [rm]))

	# Daltonico
	var cb := _wood_button("", "", GOLD); cb.custom_minimum_size = Vector2(110, 42)
	cb.pressed.connect(func() -> void:
		Settings.colorblind = not Settings.colorblind; Settings.apply())
	_opt_btns["cb"] = cb
	v.add_child(_opt_card("Paleta daltonicos", [cb]))

	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 10)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(foot)
	var cl := _wood_button("  CERRAR", "equis", Color(0.95, 0.6, 0.55))
	cl.pressed.connect(func() -> void: options_toggled.emit())
	foot.add_child(cl)
	_refresh_options()


func _opt_card(title: String, ctrls: Array) -> PanelContainer:
	var card := PanelContainer.new()
	var cs := StyleBoxFlat.new(); cs.bg_color = PARCH_DK; cs.set_corner_radius_all(11)
	cs.content_margin_left = 14; cs.content_margin_right = 14
	cs.content_margin_top = 8; cs.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", cs)
	card.custom_minimum_size = Vector2(580, 0)
	var inner := HBoxContainer.new(); inner.add_theme_constant_override("separation", 10)
	card.add_child(inner)
	var t := _lbl(title, 17, INK, 0); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(t)
	for c in ctrls:
		inner.add_child(c)
	return card


func _set_sens(v: float) -> void:
	Settings.sens = clampf(snappedf(v, 0.1), 0.3, 3.0)
	Settings.apply()


func _refresh_options() -> void:
	if _sens_lbl: _sens_lbl.text = "%.1f" % Settings.sens
	if _opt_btns.has("lefty"): _opt_btns["lefty"].text = "SI" if Settings.lefty else "NO"
	if _opt_btns.has("cb"): _opt_btns["cb"].text = "SI" if Settings.colorblind else "NO"
	if _opt_btns.has("rm"): _opt_btns["rm"].text = "SI" if Settings.reduce_motion else "NO"
	if _opt_btns.has("txt"):
		_opt_btns["txt"].text = {1.0: "NORMAL", 1.25: "GRANDE", 1.5: "MUY GRANDE"}.get(Settings.text_scale, "NORMAL")


func options_visible() -> bool:
	return _options.visible


func set_options(on: bool) -> void:
	_options.visible = on
	_shop_dim.visible = on
	if on:
		_fit_shop_panel(_options, 640.0, 360.0)
		_refresh_options()
		_focus_first.call_deferred(_options)


## Enfoca el primer boton visible del panel: con mando o teclado se puede
## navegar sin tener que buscarlo con el puntero.
func _focus_first(panel: Control) -> void:
	for n in panel.find_children("*", "Button", true, false):
		var b := n as Button
		# Un boton desactivado (EN USO, sin fondos) no puede tomar el foco.
		if b != null and b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus()
			return


## Anillo dorado para el foco: sin el, con mando no se sabe donde esta el cursor.
func _apply_focus_theme() -> void:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = GOLD
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(12)
	ring.expand_margin_left = 3; ring.expand_margin_right = 3
	ring.expand_margin_top = 3; ring.expand_margin_bottom = 3
	var th := Theme.new()
	th.set_stylebox("focus", "Button", ring)
	theme = th


## Reacciona a un cambio de ajustes: zurdo y daltonicos.
func _on_settings() -> void:
	_refresh_options()
	apply_handed()
	if _seeds and _seeds.visible:
		update_seeds(Seeds.total(), Seeds.distintas(), Seeds.found)


## Coloca zonas tactiles y cluster segun diestro/zurdo.
func apply_handed() -> void:
	var L := Settings.lefty
	_joy_zone.anchor_left = 0.54 if L else 0.0
	_joy_zone.anchor_right = 1.0 if L else 0.46
	_look_zone.anchor_left = 0.0 if L else 0.46
	_look_zone.anchor_right = 0.46 if L else 1.0
	_anclar(_btn_harvest, MARGEN, MARGEN, BOTON_GRANDE, BOTON_GRANDE, L)
	_anclar(_btn_dump, MARGEN + BOTON_GRANDE + HUECO, MARGEN, BOTON_PEQ, BOTON_PEQ, L)
	_anclar(_btn_shop, MARGEN + BOTON_GRANDE + HUECO + BOTON_PEQ + HUECO, MARGEN, BOTON_PEQ, BOTON_PEQ, L)


## Pieza en la esquina inferior; ins_x e ins_y son los huecos hasta el borde
## de la pantalla. Zurdo = espejo en horizontal, misma retícula.
func _anclar(c: Control, ins_x: float, ins_y: float, w: float, h: float, zurdo: bool) -> void:
	var x := ins_x if zurdo else -ins_x - w
	_place(c, 0.0 if zurdo else 1.0, 1.0, Vector2(x, -ins_y - h), Vector2(w, h))


# -------------------------------------------------------------------- avisos ---

func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", _glass(Color(0.08, 0.07, 0.05, 0.86)))
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.modulate.a = 0.0
	_toast_panel.anchor_left = 0.5; _toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0; _toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -300.0; _toast_panel.offset_right = 300.0
	_toast_panel.offset_top = MARGEN + PIEZA_TOP_H + HUECO; _toast_panel.offset_bottom = _toast_panel.offset_top
	add_child(_toast_panel)
	_toast = _lbl("", 20, GOLD, 4)
	_toast.add_theme_font_override("font", Cfg.fuente_ancha())
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.custom_minimum_size = Vector2(560, 0)
	_toast_panel.add_child(_toast)


## Avisos en cola: uno detras de otro, sin pisarse. Duracion minima por longitud
## del texto para que se pueda leer aunque sea largo.
var _cola: Array = []

func toast(msg: String, secs := 3.4) -> void:
	var dur := maxf(secs, 1.4 + msg.length() * 0.05)
	if _toast_t > 0.0:
		if _cola.size() < 4:
			_cola.append([msg, dur])
		return
	_mostrar_aviso(msg, dur)


func _mostrar_aviso(msg: String, dur: float) -> void:
	_toast.text = msg
	_ajustar_aviso()
	_toast_t = dur


## La caja del aviso se ajusta al texto: ancho de la frase hasta un maximo, y
## a partir de ahi la frase se parte en lineas.
func _ajustar_aviso() -> void:
	var txt_w := _ancho_texto(_toast, _toast.text)
	var inner := clampf(txt_w, 120.0, 512.0)
	_toast.custom_minimum_size = Vector2(inner, 0)
	var total := inner + 48.0
	_toast_panel.offset_left = -total * 0.5
	_toast_panel.offset_right = total * 0.5


## Ancho en pixeles que ocupa `txt` con la fuente y el tamano de `l`.
func _ancho_texto(l: Label, txt: String) -> float:
	var f := l.get_theme_font("font")
	if f == null:
		return 0.0
	return f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x


# ---------------------------------------------------------- colocacion ---

func _place(c: Control, ax: float, ay: float, off: Vector2, sz: Vector2) -> void:
	c.anchor_left = ax; c.anchor_right = ax
	c.anchor_top = ay; c.anchor_bottom = ay
	c.offset_left = off.x; c.offset_top = off.y
	c.offset_right = off.x + sz.x; c.offset_bottom = off.y + sz.y


func _row(c: Control, y: float, h: float, from_bottom := false) -> void:
	c.anchor_left = 0.0; c.anchor_right = 1.0
	c.anchor_top = 1.0 if from_bottom else 0.0
	c.anchor_bottom = c.anchor_top
	c.offset_left = 16.0; c.offset_right = -16.0
	c.offset_top = y; c.offset_bottom = y + h


# ---------------------------------------------------------------- por cuadro ---

func consume_look() -> Vector2:
	var d := look_delta
	look_delta = Vector2.ZERO
	return d


func flash_reticle() -> void:
	_ret_hot = 1.0


func set_can_dump(on: bool, _has_deposit: bool, load_n: int) -> void:
	_can_dump = on
	_btn_dump.disabled = not (on and load_n > 0)
	if load_n > 0 and not on:
		_hint.text = "Lleva la carga al granero"
	elif on and load_n > 0:
		_hint.text = "Vaciar en el granero  (%d)" % load_n
	else:
		_hint.text = ""


func update_sector(name_: String, harvested: int, total: int, next_name := "") -> void:
	_sector_name.text = name_
	var pct := float(harvested) / total * 100.0
	_sector_bar.value = pct
	_sector_pct.text = "%d %%" % int(pct)
	_sector_count.text = "%d / %d" % [harvested, total]
	if next_name != "":
		_sector_count.text += "  →  " + next_name
	# El cartel se ensancha con su texto, sin pasar de 440 px ni bajar de 306.
	var fila := _ancho_texto(_sector_name, name_) + _ancho_texto(_sector_pct, _sector_pct.text) + 22.0 + 14.0
	var need := maxf(fila, _ancho_texto(_sector_count, _sector_count.text))
	_sector_panel.offset_right = MARGEN + clampf(need + 52.0, 306.0, 440.0)


func update_field(pct: float) -> void:
	_field_pct.text = "Campo %.1f %%" % pct


func update_heat(level: int) -> void:
	_heat_panel.visible = level > 0
	_heat_lbl.text = "Vigilancia %d / %d" % [level, HEAT_MAX]
	_heat_lbl.add_theme_color_override("font_color", RED if level >= HEAT_MAX else (AMBAR if level >= 3 else CREAM))


func update_money(m: int) -> void:
	_money.text = Cfg.fmt_num(m)


func update_load(now: int, cap: int) -> void:
	_load_bar.max_value = cap
	_load_bar.value = now
	_load_txt.text = "Carga %d / %d" % [now, cap]
	# Estados de la carga: verde < 80 %, ambar desde 80 %, rojo al llenarse.
	var full := now >= cap
	var fg := _load_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fg:
		fg.bg_color = RED if full else (AMBAR if now >= cap * 0.8 else LEAF)
	if full:
		_hint.text = "Carga llena — vacia en el deposito"


func update_tool(nm: String) -> void:
	_tool_txt.text = nm
	for i in Cfg.TOOLS.size():
		if Cfg.TOOLS[i]["name"] == nm:
			_tool_icon.texture = Icons.get_icon(TOOL_ICONS[i], 16)
			break


func _process(dt: float) -> void:
	_ret_hot = move_toward(_ret_hot, 0.0, dt * 3.4)
	_reticle.queue_redraw()
	if _toast_t > 0.0:
		_toast_t -= dt
		_toast_panel.modulate.a = clampf(_toast_t, 0.0, 1.0)
	elif not _cola.is_empty():
		var nx: Array = _cola.pop_front()
		_mostrar_aviso(nx[0], nx[1])
	elif _toast_panel.modulate.a > 0.0:
		_toast_panel.modulate.a = 0.0
	_toast_panel.visible = _toast_panel.modulate.a > 0.003 and not _shop.visible and not _seeds.visible
	# El rotulo de fps se reescribe cada 0,25 s: reformatear texto cada fotograma
	# obliga a rehacer el layout del Label sin que nadie lo note.
	_fps_t -= dt
	if _fps_t <= 0.0:
		_fps_t = 0.25
		_fps.text = "%d fps · %s" % [int(round(Quality.fps_smooth)), Quality.tier_name()]
