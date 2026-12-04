extends Control
class_name Hud
## Interfaz y controles tactiles. Todo en codigo, sin res/layout.
##
## Lenguaje "equipo de campo": sale de lo que ya hay en pantalla. Las piezas de
## interfaz son del mismo plastico blanco que la maquinaria, la accion va en el
## naranja de seguridad de las asas, el ambar es el del marco del sector y el
## texto es grafito. Nada de cajas dentro de cajas: una pieza, un filo de 1 px,
## una sombra corta, y el aire justo para que se lea.
##
## Reparto:
##   arriba izquierda -> barra de trabajo: sector, avance, campo
##   arriba derecha   -> barra de cuenta (semillas, monedas) y boton Taller
##   bajo la barra    -> registro de avisos, apilado, una linea cada uno
##   abajo (pulgar)   -> disco Recoger con la herramienta y el anillo de carga;
##                       "Vaciar" aparece encima solo junto al granero
##   menus            -> hoja lateral con pestanas segmentadas
## En ordenador cada accion lleva su tecla dibujada.
##
## Modo de entrada: lo decide el ultimo aparato tocado, no la plataforma. Un
## portatil tactil pasa a modo dedo al tocar la pantalla y vuelve a teclado y
## raton al pulsar una tecla. En modo raton las zonas de dedo no atrapan clics:
## el clic va a Main, que captura el puntero.
##
## Reparto tactil en horizontal:
##   mitad izquierda  -> joystick que nace donde cae el pulgar
##   mitad derecha    -> mirada por arrastre
##   botones encima   -> Godot entrega el toque al control de mas arriba
## Multitactil: Godot solo convierte en raton el PRIMER dedo, y un Button solo
## escucha al raton. Por eso Recoger y Vaciar leen el toque a mano: con el
## pulgar izquierdo ya en el joystick, el derecho tiene que poder recoger.
##
## HD: los iconos se rasterizan al doble (o al factor real de la ventana) y
## declaran su tamano logico; las fuentes son del sistema en pesos reales.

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
signal buy_machine(index: int)
signal buy_planta(index: int)
signal ruleta_pressed()
signal jump_pressed()
signal subir_pressed()
signal vista_pressed()
signal prestigio_pressed()
signal buy_ropa(kind: String, index: int)

# --- paleta "equipo de campo" (sale de los materiales del juego) ---
const SURF := Color(0.972, 0.974, 0.977)        ## plastico blanco
const SURF_2 := Color(0.925, 0.932, 0.940)      ## hueco, pista, fondo de pestanas
const HAIR := Color(0.835, 0.851, 0.867)        ## filo de 1 px
const INK := Color(0.106, 0.122, 0.141)         ## grafito
const INK_2 := Color(0.353, 0.388, 0.427)       ## texto secundario (#5A636D, 6:1)
const INK_3 := Color(0.596, 0.627, 0.663)       ## apagado
## Naranja de seguridad: accion. Un punto mas hondo que el de las asas
## (#F47216): con aquel el blanco encima se quedaba en 2,9:1; asi pasa de 3:1.
const ORANGE := Color(0.933, 0.388, 0.071)
const ORANGE_HI := Color(1.0, 0.545, 0.208)
const ORANGE_DK := Color(0.808, 0.345, 0.047)
const AMBER := Color(0.973, 0.698, 0.157)       ## marco del sector, monedas
const OK := Color(0.200, 0.659, 0.341)          ## hecho
const RED := Color(0.851, 0.259, 0.212)
const WHITE := Color(1, 1, 1)
const SHADOW := Color(0.05, 0.07, 0.10, 0.20)
const HEAT_MAX := 5             ## niveles de vigilancia del vecino (ver Raid.gd)
const TOOL_ICONS := ["mano", "desplantador", "horca", "azadilla", "aspirador", "lsd9"]

# --- reticula ---
const SEGURO := 14.0            ## del borde de la pantalla al primer pixel de HUD
const BARRA_H := 40.0           ## alto de las barras de arriba y las pildoras
const HUECO := 8.0
const RADIO := 10
const DISCO := 116.0
const ANILLO := 10.0            ## ancho del collar blanco que lleva la carga
const TEXTO_MIN := 12

var move_vec := Vector2.ZERO
var move_run := false           ## joystick empujado mas alla del aro: correr
var look_delta := Vector2.ZERO
var harvesting := false

var _joy_zone: Control
var _look_zone: Control
var _joy_origin := Vector2.ZERO
var _joy_now := Vector2.ZERO
var _joy_touch := -1
var _look_touch := -1
const JOY_R := 86.0
const RUN_OUT := 1.35           ## hasta donde se aleja el dedo antes de arrastrar el aro

## Pestanas de la hoja lateral.
enum Tab { HERRAMIENTAS, MEJORAS, CONEJO, GRANJA, SEMILLERO, AJUSTES }
const TAB_NOMBRES := ["Herramientas", "Mejoras", "Conejo", "Granja", "Semillero", "Ajustes"]
const TAB_ICONOS := ["llave", "mejora", "conejo", "tractor", "semilla", "ajustes"]
## Pestanas del Taller. Ajustes del juego va aparte, con su engranaje.
const N_TALLER := 5
const PersonajeScript := preload("res://src/Personaje.gd")

## Modo dedo (true) o teclado/raton/mando (false). Ver cabecera.
var touch_mode := false
var _keycaps: Array[Control] = []
var _click_hint: PanelContainer
var _harvest_id := -2           ## dedo (o -1 = raton) que mantiene Recoger

# --- arriba ---
var _bar_l: PanelContainer
var _bar_r: PanelContainer
var _sector_name: Label
var _sector_meter: Control
var _sector_frac := 0.0
var _sector_count: Label
var _sector_next: Label
var _field_pct: Label
var _seeds_count: Label
var _money: Label
var _btn_shop: Button
var _btn_ruleta: Button
var _btn_salto: Button
var _btn_subir: Button
var _subir_on := false
var _ruleta_on := false
var _combo_lbl: Label
var _combo_n := 0
var _combo_tw: Tween
var _boost_chip: PanelContainer
var _metas_panel: PanelContainer
var _metas_body: VBoxContainer
var _metas_toggle: Button
var _met_sig: Array = []        ## [etiqueta, barra] de «siguiente»
var _met_enc: Array = []        ## tres encargos: [etiqueta, barra]
var _met_sem: Array = []
var _met_ev: Label
var _met_pre: Button
var _boost_lbl: Label
var _fps: Label
var _left_col: VBoxContainer
var _heat_chip: PanelContainer
var _heat_lbl: Label
var _feed: VBoxContainer
var _feed_items: Array = []     ## [panel, segundos restantes, texto]

# --- pulgar ---
var _btn_harvest: Button
var _gauge: Control
var _tool_glyph: TextureRect
var _load_txt: Label
var _btn_dump: Button
var _dump_txt: Label
var _hint: Label
var _reticle: Control
var _ret_hot := 0.0
var _load_now := 0
var _load_cap := 1
var _near_barn := false

# --- hoja lateral ---
var _dim: ColorRect
var _panel: PanelContainer
var _shop_coins: Label
var _shop_seeds: Label
var _tab_btns: Array[Button] = []
var _tab_pages: Array[ScrollContainer] = []
var _rail: Control
var _btn_ajustes: Button
var _btn_volver: Button
var _tab: int = Tab.HERRAMIENTAS
var _money_v := 0
var _level_v := 0
var _panel_fit_queued := false
var _focus_ring: StyleBoxFlat
var _focus_on := false          ## aro de foco visible: solo navegando con mando o flechas
var _kc_e: Control              ## tecla E del disco

var _tool_rows: Array[Dictionary] = []
var _up_tile: StyleBoxFlat
var _up_icon: TextureRect
var _up_title: Label
var _up_sub: Label
var _up_lineage: Label
var _branch_rows: Array[Dictionary] = []
var _skin_btns: Array[Button] = []
var _ropa_btns: Array[Dictionary] = []   ## {btn, kind, i}
var _swatch_cache := {}
var _prev_vp: SubViewport
var _prev_pj: Node3D
var _btn_vista: Button
var _farm_title: Label
var _farm_sub: Label
var _farm_bar: Control
var _farm_frac := 0.0
var _maq_rows: Array[Dictionary] = []
var _plant_rows: Array[Dictionary] = []
var _farm_info := {}
var _farm_mq: Array[bool] = []
var _farm_pl := PackedByteArray()
var _seed_sub: Label
var _seed_rows: Array[Dictionary] = []
var _sens_lbl: Label
var _zona_btn: Button
var _mus_btn: Button
var _cul_btn: Button
var _ic_cultivo: TextureRect
var _seed_names: Array = []   ## etiquetas de variedad: cambian con el cultivo
var _efe_btn: Button
var _opt_btns := {}
var _controls_help: VBoxContainer
var _help_title: Label
var _top_r: HBoxContainer
var _fade: TextureRect          ## degradado al pie de la hoja: queda mas abajo

## Escala de toda la interfaz. 1 en ordenador; en un movil pequeno sube para
## que el disco y los botones midan lo que mide un dedo, y el ajuste de
## tamano la multiplica en vivo (antes solo cambiaba la letra y al reiniciar).
var ui_k := 1.0
var ui_k_force := 0.0           ## solo capturas: simula la escala de un movil
## Controles que crecen en modo dedo: [control, tamano raton, tamano dedo].
var _tsz: Array = []

var _fps_t := 0.0


func _ready() -> void:
	# El rectangulo del raiz se fija a mano contra la ventana. Un Control cuyo
	# padre no es un Control (aqui cuelga de un CanvasLayer) ancla contra 0x0 y
	# todo hijo con ancla fraccionaria mediria cero.
	anchor_left = 0.0; anchor_top = 0.0; anchor_right = 0.0; anchor_bottom = 0.0
	offset_left = 0.0; offset_top = 0.0; offset_right = 0.0; offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_mode = DisplayServer.is_touchscreen_available()
	# Iconos al factor real de la ventana por la escala de la interfaz (minimo
	# 2x): nitidos en 1080p, en 4K y en un movil con la interfaz agrandada.
	var esc := get_viewport().get_final_transform().get_scale().x
	Icons.hd = clampi(ceili(esc * 2.0), 2, 4)
	_fit()
	get_viewport().size_changed.connect(_fit)
	_build_zones()
	_build_reticle()
	_build_top()
	_build_thumb()
	_build_panel()
	_apply_focus_theme()
	_fit()
	apply_handed()
	_apply_input_mode()
	Settings.changed.connect(_on_settings)
	Quality.tier_changed.connect(func(_t: int, _n: String) -> void: _refresh_options())


func _fit() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x > 0.0 and vp.y > 0.0:
		var r := _area_segura(vp)
		ui_k = _ui_scale(r.size)
		scale = Vector2(ui_k, ui_k)
		position = r.position
		size = r.size / ui_k
		# El velo de los menus cubre la pantalla entera, no solo el area.
		if _dim:
			_dim.offset_left = -r.position.x / ui_k
			_dim.offset_top = -r.position.y / ui_k
			_dim.offset_right = (vp.x - r.position.x) / ui_k
			_dim.offset_bottom = (vp.y - r.position.y) / ui_k
		if _panel:
			_fit_panel()
		if _btn_harvest:
			apply_handed()


## Cuanto se agranda la interfaz. En modo dedo se mira el tamano FISICO de la
## pantalla: la base de 720 px de alto en un movil de 6" deja el disco en 8 mm
## y la letra en 3 pt. Se busca que 116 px de disco midan unos 16 mm.
func _ui_scale(area: Vector2) -> float:
	var k := 1.0
	if touch_mode:
		var dpi := float(DisplayServer.screen_get_dpi())
		var win_h := float(DisplayServer.window_get_size().y)
		var vp_h := get_viewport().get_visible_rect().size.y
		if dpi > 0.0 and win_h > 0.0 and vp_h > 0.0:
			var pulgada_por_px := win_h / dpi / vp_h
			k = clampf(0.0054 / pulgada_por_px, 1.0, 1.45)
	if ui_k_force > 0.0:
		k = ui_k_force
	k *= Settings.text_scale
	# Tope: que siempre quepan las dos barras de arriba y la hoja lateral.
	return maxf(1.0, minf(k, minf(area.y / 470.0, area.x / 820.0)))


## Area segura en coordenadas del viewport. get_display_safe_area() es del
## MONITOR, en coordenadas de pantalla: se pasa a la ventana y se recorta.
func _area_segura(vp: Vector2) -> Rect2:
	var full := Rect2(Vector2.ZERO, vp)
	var xf := get_viewport().get_final_transform()
	var win := Rect2(Vector2(DisplayServer.window_get_position()), Vector2(DisplayServer.window_get_size()))
	var sa := Rect2(DisplayServer.get_display_safe_area()).intersection(win)
	if xf.get_scale().x > 0.0 and sa.size.x > 0.0 and sa.size.y > 0.0:
		sa.position -= win.position
		var r := (xf.affine_inverse() * sa).intersection(full)
		if r.size.x > 0.0 and r.size.y > 0.0:
			full = r
	return full.grow_individual(-SEGURO, -SEGURO, -SEGURO, -SEGURO)


## Hoja lateral: lo justo para que quepan las filas sin partir, y nunca mas
## de lo que deja ver el campo.
func _panel_w() -> float:
	return clampf(size.x * 0.40, minf(456.0, size.x), 540.0)


## La hoja sale del lado de Taller: derecha, o izquierda si es zurdo.
func _fit_panel() -> void:
	var w := _panel_w()
	var L := Settings.lefty
	_panel.anchor_left = 0.0 if L else 1.0
	_panel.anchor_right = _panel.anchor_left
	_panel.anchor_top = 0.0; _panel.anchor_bottom = 0.0
	_panel.offset_left = 0.0 if L else -w
	_panel.offset_right = w if L else 0.0
	_panel.offset_top = 0.0
	_fit_panel_height()


## La hoja mide lo que su contenido, no la pantalla entera: con seis filas
## dejaba media hoja en blanco. Solo cuando no cabe llega abajo y desplaza.
func _fit_panel_height() -> void:
	_panel_fit_queued = false
	if _panel == null or _tab_pages.is_empty():
		return
	var chrome := _panel.get_combined_minimum_size().y   # las paginas miden 0
	var content := _page(_tab).get_combined_minimum_size().y
	_panel.offset_bottom = minf(size.y, chrome + content + 2.0)
	_update_fade.call_deferred()


func _update_fade() -> void:
	if _fade == null or _tab_pages.is_empty():
		return
	var bar := _tab_pages[_tab].get_v_scroll_bar()
	_fade.visible = bar.visible and bar.value + bar.page < bar.max_value - 2.0


func _queue_panel_fit() -> void:
	if not _panel_fit_queued:
		_panel_fit_queued = true
		_fit_panel_height.call_deferred()


# ------------------------------------------------------------- piezas ---

func _fs(n: int) -> int:
	return maxi(n, TEXTO_MIN)   # el tamano del jugador va en ui_k, no aqui


func _lbl(txt: String, size_: int, col := INK, peso := "Medium") -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", Cfg.fuente(peso))
	l.add_theme_font_size_override("font_size", _fs(size_))
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Texto claro que flota sobre la escena: sombra corta en vez de contorno.
func _float_lbl(txt: String, size_: int) -> Label:
	var l := _lbl(txt, size_, WHITE, "Bold")
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 4)
	return l


func _ic(kind: String, px: int, col := INK) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.get_icon(kind, px, col)
	t.custom_minimum_size = Vector2(px, px)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	return h


func _vbox(sep := 0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _sb(bg: Color, radius := RADIO, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.set_border_width_all(bw)
		sb.border_color = border
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 0.8
	return sb


func _margins(sb: StyleBoxFlat, h: float, v: float) -> StyleBoxFlat:
	sb.content_margin_left = h; sb.content_margin_right = h
	sb.content_margin_top = v; sb.content_margin_bottom = v
	return sb


## Pieza flotante sobre el campo: plastico blanco, filo y sombra corta.
func _piece(h := 12.0, v := 0.0, alpha := 0.96) -> StyleBoxFlat:
	var sb := _margins(_sb(Color(SURF.r, SURF.g, SURF.b, alpha), RADIO, HAIR, 1), h, v)
	sb.shadow_color = SHADOW
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 2)
	return sb


## Filete vertical entre lecturas de una barra.
func _vsep(h := 18.0) -> ColorRect:
	var r := ColorRect.new()
	r.color = HAIR
	r.custom_minimum_size = Vector2(1, h)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Filete horizontal entre filas de una lista.
func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(HAIR.r, HAIR.g, HAIR.b, 0.8)
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Tecla dibujada (solo en teclado/raton): dice que tecla hace lo mismo.
func _keycap(t: String, on_dark := false) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _sb(Color(1, 1, 1, 0.22) if on_dark else SURF, 5, Color(1, 1, 1, 0.55) if on_dark else HAIR, 1)
	s.border_width_bottom = 2
	_margins(s, 5, 0)
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(_lbl(t, 11, WHITE if on_dark else INK_2, "Bold"))
	p.visible = not touch_mode
	_keycaps.append(p)
	return p


## Boton. kind: "primary" (naranja), "secondary" (blanco con filo), "ghost".
func _btn(txt: String, kind := "secondary", icon := "", h := 34.0) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_override("font", Cfg.fuente("Bold"))
	b.add_theme_font_size_override("font_size", _fs(13))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation", 6)
	b.set_meta("icon_kind", icon)
	_style_btn(b, kind)
	return b


func _style_btn(b: Button, kind: String) -> void:
	var bg: Color; var hov: Color; var prs: Color; var edge: Color; var fc: Color
	var bw := 1
	match kind:
		"primary":
			bg = ORANGE; hov = ORANGE_HI; prs = ORANGE_DK; edge = ORANGE_DK; fc = WHITE; bw = 0
		"ghost":
			bg = Color(0, 0, 0, 0); hov = SURF_2; prs = HAIR; edge = Color(0, 0, 0, 0); fc = INK_2; bw = 0
		_:
			bg = SURF; hov = WHITE; prs = SURF_2; edge = HAIR; fc = INK
	var mk := func(c: Color, e: Color) -> StyleBoxFlat:
		return _margins(_sb(c, 8, e, bw), 12, 0)
	b.add_theme_stylebox_override("normal", mk.call(bg, edge))
	b.add_theme_stylebox_override("hover", mk.call(hov, INK_3 if kind == "secondary" else edge))
	b.add_theme_stylebox_override("pressed", mk.call(prs, edge))
	b.add_theme_stylebox_override("hover_pressed", mk.call(prs, edge))
	var dis: StyleBoxFlat = _margins(_sb(SURF_2 if kind != "ghost" else Color(0, 0, 0, 0), 8), 12, 0)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_focus_color", fc)
	b.add_theme_color_override("font_hover_color", fc)
	b.add_theme_color_override("font_pressed_color", fc)
	b.add_theme_color_override("font_hover_pressed_color", fc)
	b.add_theme_color_override("font_disabled_color", INK_3)
	var ik: String = b.get_meta("icon_kind", "")
	if ik != "":
		b.icon = Icons.get_icon(ik, 16, fc)
		b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.5))


func _section(txt: String) -> Label:
	var l := _lbl(txt, 12, INK_2, "Bold")
	l.custom_minimum_size = Vector2(0, 30)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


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
			move_run = false
		_joy_zone.queue_redraw()
	elif ev is InputEventScreenDrag and ev.index == _joy_touch:
		_joy_now = ev.position
		_update_joy()
	# Los eventos de raton que llegan aqui son el eco del primer dedo
	# (emulacion de Godot): contarlos tambien movia dos veces.


func _update_joy() -> void:
	var d := _joy_now - _joy_origin
	var l := d.length()
	# Correr en movil: sacar el pulgar un poco mas alla del aro. El origen solo
	# persigue al dedo a partir de RUN_OUT, asi que ese tramo extra existe.
	if l > JOY_R * 1.12:
		move_run = true
	elif l < JOY_R * 0.6:
		move_run = false
	if l > JOY_R * RUN_OUT:
		_joy_origin = _joy_now - d / l * JOY_R * RUN_OUT
	if l < 9.0:
		move_vec = Vector2.ZERO
	else:
		var v := d / JOY_R
		if v.length() > 1.0:
			v = v.normalized()
		move_vec = Vector2(v.x, -v.y)
	_joy_zone.queue_redraw()


func _draw_joy() -> void:
	if _joy_touch < 0:
		return
	var c := _joy_zone
	c.draw_circle(_joy_origin, JOY_R, Color(1, 1, 1, 0.08))
	c.draw_arc(_joy_origin, JOY_R, 0, TAU, 64, Color(1, 1, 1, 0.55), 1.5, true)
	var knob := _joy_origin + Vector2(move_vec.x, -move_vec.y) * JOY_R
	c.draw_circle(knob, 28.0, Color(1, 1, 1, 0.85) if not move_run else ORANGE)
	c.draw_arc(knob, 28.0, 0, TAU, 48, Color(0, 0, 0, 0.18), 1.0, true)
	if move_run:
		c.draw_arc(_joy_origin, JOY_R + 5.0, 0, TAU, 64, Color(ORANGE.r, ORANGE.g, ORANGE.b, 0.85), 2.5, true)


func _on_look_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed and _look_touch < 0:
			_look_touch = ev.index
		elif not ev.pressed and ev.index == _look_touch:
			_look_touch = -1
	elif ev is InputEventScreenDrag and ev.index == _look_touch:
		# El evento llega en coordenadas locales, ya divididas por ui_k: se
		# deshace para que agrandar la interfaz no ralentice la mirada.
		look_delta += ev.relative * ui_k * Cfg.LOOK_SENS_TOUCH * Settings.sens
	# Sin rama de raton: el eco del primer dedo sumaba el giro dos veces.


# ------------------------------------------------------------- mira ---

func _build_reticle() -> void:
	_reticle = Control.new()
	_reticle.name = "Mira"
	_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.draw.connect(_draw_reticle)
	add_child(_reticle)


## Mira de cuatro trazos con un punto. Al recoger se abre y toma el naranja.
func _draw_reticle() -> void:
	# El HUD esta desplazado por el area segura: la mira va al centro de la
	# PANTALLA, que es donde apunta la camara.
	var c := (get_viewport().get_visible_rect().size * 0.5 - position) / ui_k
	var hot := _ret_hot
	var gap := 5.0 + hot * 6.0
	var len_ := 6.0 + hot * 2.0
	var col := Color(1, 1, 1, 0.80).lerp(ORANGE_HI, hot)
	var sh := Color(0, 0, 0, 0.30)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_reticle.draw_line(c + d * gap + Vector2(0, 1), c + d * (gap + len_) + Vector2(0, 1), sh, 2.0, true)
		_reticle.draw_line(c + d * gap, c + d * (gap + len_), col, 1.6, true)
	_reticle.draw_circle(c, 1.5 + hot * 1.5, col)


# ------------------------------------------------------------- arriba ---

func _build_top() -> void:
	# Barra de trabajo: donde estoy y cuanto me queda, en una sola linea.
	_bar_l = PanelContainer.new()
	_bar_l.name = "BarraTrabajo"
	_bar_l.add_theme_stylebox_override("panel", _piece(12))
	_bar_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_bar_l, 0.0, 0.0, Vector2.ZERO, Vector2(10, BARRA_H))
	add_child(_bar_l)
	var h := _hbox(10)
	_bar_l.add_child(h)
	_ic_cultivo = _ic(String(Cfg.cultivo()["icono"]), 18, ORANGE)
	h.add_child(_ic_cultivo)
	_sector_name = _lbl("—", 15, INK, "Black")
	h.add_child(_sector_name)
	_sector_meter = Control.new()
	_sector_meter.custom_minimum_size = Vector2(84, 6)
	_sector_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sector_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sector_meter.draw.connect(_draw_sector_meter)
	h.add_child(_sector_meter)
	_sector_count = _lbl("0/100", 13, INK_2, "Medium")
	h.add_child(_sector_count)
	_sector_next = _lbl("", 13, INK_2, "Medium")
	_sector_next.visible = false
	h.add_child(_sector_next)
	h.add_child(_vsep())
	h.add_child(_ic("campo", 14, INK_2))
	_field_pct = _lbl("0.0 %", 13, INK_2, "Medium")
	h.add_child(_field_pct)

	# Barra de cuenta + Taller, arriba a la derecha.
	var right := _hbox(int(HUECO))
	right.name = "Cuenta"
	_place(right, 1.0, 0.0, Vector2(-10, 0), Vector2(10, BARRA_H))
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(right)
	_top_r = right
	_bar_r = PanelContainer.new()
	_bar_r.add_theme_stylebox_override("panel", _piece(12))
	_bar_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(_bar_r)
	var r := _hbox(8)
	_bar_r.add_child(r)
	r.add_child(_ic("semilla", 18, INK))
	_seeds_count = _lbl("0 · 0/8", 14, INK, "Bold")
	r.add_child(_seeds_count)
	r.add_child(_vsep())
	r.add_child(_ic("coin", 18, AMBER))
	_money = _lbl("0", 16, INK, "Bold")
	r.add_child(_money)

	# Ruleta diaria: blanca cuando ya has tirado, naranja y con punto cuando
	# hay tirada pendiente. Va antes del Taller: es lo primero que se mira.
	# Vista: primera o tercera persona (tecla V). Solo icono: la barra no da para mas.
	_btn_vista = _btn("", "secondary", "ojo", BARRA_H)
	_btn_vista.name = "BotonVista"
	_btn_vista.focus_mode = Control.FOCUS_NONE
	_btn_vista.tooltip_text = "Primera / tercera persona (V)"
	_btn_vista.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tsize(_btn_vista, Vector2(BARRA_H, BARRA_H), Vector2(48, 48))
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var vs := _btn_vista.get_theme_stylebox(st) as StyleBoxFlat
		vs.set_corner_radius_all(RADIO)
		vs.content_margin_left = 6; vs.content_margin_right = 6
		vs.shadow_color = SHADOW; vs.shadow_size = 8; vs.shadow_offset = Vector2(0, 2)
	_btn_vista.pressed.connect(func() -> void: vista_pressed.emit())
	right.add_child(_btn_vista)

	_btn_ruleta = _btn("Ruleta", "secondary", "ruleta", BARRA_H)
	_btn_ruleta.name = "BotonRuleta"
	_btn_ruleta.focus_mode = Control.FOCUS_NONE
	_btn_ruleta.add_theme_font_size_override("font_size", _fs(14))
	_btn_ruleta.pressed.connect(func() -> void: ruleta_pressed.emit())
	right.add_child(_btn_ruleta)

	_btn_shop = _btn("Taller", "primary", "llave", BARRA_H)
	_btn_shop.name = "BotonTaller"
	_btn_shop.focus_mode = Control.FOCUS_NONE
	_btn_shop.add_theme_font_size_override("font_size", _fs(14))
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := _btn_shop.get_theme_stylebox(st) as StyleBoxFlat
		s.set_corner_radius_all(RADIO)
		s.content_margin_right = 8
		s.shadow_color = SHADOW; s.shadow_size = 8; s.shadow_offset = Vector2(0, 2)
	_btn_shop.pressed.connect(func() -> void: shop_toggled.emit())
	right.add_child(_btn_shop)
	# La tecla va pegada al rotulo, dentro del boton.
	var kc := _keycap("Tab", true)
	_btn_shop.add_child(kc)
	_btn_shop.resized.connect(func() -> void:
		kc.position = Vector2(_btn_shop.size.x - kc.size.x - 8, (_btn_shop.size.y - kc.size.y) * 0.5))
	_btn_shop.custom_minimum_size.x = 132.0 if not touch_mode else 0.0

	_fps = _float_lbl("—", 11)
	_fps.add_theme_font_override("font", Cfg.fuente("Medium"))
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps.visible = OS.is_debug_build()  # en la version de jugador no se ve
	_place(_fps, 1.0, 0.0, Vector2(-240, BARRA_H + 4), Vector2(240, 16))
	add_child(_fps)

	# Columna bajo la barra de trabajo: vigilancia (si la hay) y el registro.
	_left_col = _vbox(6)
	_place(_left_col, 0.0, 0.0, Vector2(0, BARRA_H + HUECO), Vector2(440, 10))
	add_child(_left_col)
	_heat_chip = PanelContainer.new()
	_heat_chip.add_theme_stylebox_override("panel", _feed_style(RED))
	_heat_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heat_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_heat_chip.visible = false
	var hh := _hbox(8)
	_heat_chip.add_child(hh)
	hh.add_child(_ic("ojo", 15, RED))
	_heat_lbl = _lbl("", 13, RED, "Bold")
	hh.add_child(_heat_lbl)
	_left_col.add_child(_heat_chip)
	# Monedas dobles de la ruleta, con su cuenta atras.
	_boost_chip = PanelContainer.new()
	_boost_chip.add_theme_stylebox_override("panel", _feed_style(Color(0.30, 0.62, 0.95)))
	_boost_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boost_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_boost_chip.visible = false
	var bh := _hbox(8)
	_boost_chip.add_child(bh)
	bh.add_child(_ic("coin", 15, AMBER))
	_boost_lbl = _lbl("", 13, Color(0.16, 0.40, 0.78), "Bold")
	bh.add_child(_boost_lbl)
	_left_col.add_child(_boost_chip)
	_build_metas()
	_feed = _vbox(6)
	_left_col.add_child(_feed)

	# Combo: grande sobre la mira, cambia de color segun sube.
	_combo_lbl = _float_lbl("", 30)
	_combo_lbl.add_theme_font_override("font", Cfg.fuente("Black"))
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_lbl.add_theme_constant_override("outline_size", 8)
	_combo_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.08, 0.06, 0.65))
	_combo_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_lbl.visible = false
	_place(_combo_lbl, 0.5, 0.5, Vector2(-160, -130), Vector2(320, 44))
	_combo_lbl.pivot_offset = Vector2(160, 22)
	add_child(_combo_lbl)


func _draw_sector_meter() -> void:
	var c := _sector_meter
	var s := c.size
	var r := s.y * 0.5
	_capsule(c, Rect2(Vector2.ZERO, s), Color(0.784, 0.804, 0.827), r)
	if _sector_frac > 0.0:
		var w := maxf(s.y, s.x * _sector_frac)
		_capsule(c, Rect2(Vector2.ZERO, Vector2(w, s.y)), OK if _sector_frac >= 1.0 else ORANGE, r)


## Capsula con extremos redondos (draw_rect no redondea).
func _capsule(ci: CanvasItem, rc: Rect2, col: Color, r: float) -> void:
	ci.draw_rect(Rect2(rc.position + Vector2(r, 0), Vector2(maxf(rc.size.x - 2 * r, 0), rc.size.y)), col)
	ci.draw_circle(rc.position + Vector2(r, r), r, col)
	ci.draw_circle(rc.position + Vector2(rc.size.x - r, r), r, col)


## Metas: lo siguiente por comprar, tres encargos, el reto semanal y el evento
## del campo. Se pliega con el boton; en pantallas cortas nace plegado.
func _build_metas() -> void:
	_metas_panel = PanelContainer.new()
	_metas_panel.add_theme_stylebox_override("panel", _feed_style(ORANGE))
	_metas_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metas_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_metas_panel.custom_minimum_size = Vector2(250, 0)
	var col := _vbox(4)
	_metas_panel.add_child(col)
	var cab := _hbox(6)
	col.add_child(cab)
	var t := _lbl("Metas", 13, INK, "Bold")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(t)
	_metas_toggle = _btn("–", "secondary", "", 24)
	_metas_toggle.custom_minimum_size = Vector2(34, 24)
	_metas_toggle.pressed.connect(func() -> void:
		_metas_body.visible = not _metas_body.visible
		_metas_toggle.text = "–" if _metas_body.visible else "+")
	cab.add_child(_metas_toggle)
	_metas_body = _vbox(4)
	col.add_child(_metas_body)
	_met_sig = _fila_meta(_metas_body, ORANGE)
	for k in 3:
		_met_enc.append(_fila_meta(_metas_body, AMBER))
	_met_sem = _fila_meta(_metas_body, Color(0.30, 0.62, 0.95))
	_met_ev = _lbl("", 12, INK_2, "Bold")
	_met_ev.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_met_ev.visible = false
	_metas_body.add_child(_met_ev)
	_met_pre = _btn("Nueva cosecha", "primary", "", 30)
	_met_pre.visible = false
	_met_pre.pressed.connect(func() -> void: prestigio_pressed.emit())
	_metas_body.add_child(_met_pre)
	_left_col.add_child(_metas_panel)
	var corto := get_viewport().get_visible_rect().size.y < 560.0
	_metas_body.visible = not corto
	_metas_toggle.text = "+" if corto else "–"


func _fila_meta(padre: VBoxContainer, col: Color) -> Array:
	var v := _vbox(1)
	var l := _lbl("", 12, INK, "Medium")
	l.clip_text = true
	v.add_child(l)
	var b := ProgressBar.new()
	b.show_percentage = false
	b.min_value = 0.0
	b.max_value = 1.0
	b.custom_minimum_size = Vector2(0, 5)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", _sb(INK_3, 3))
	b.add_theme_stylebox_override("fill", _sb(col, 3))
	v.add_child(b)
	v.visible = false
	padre.add_child(v)
	return [l, b, v]


func _pon_fila(f: Array, txt: String, frac: float) -> void:
	var v: VBoxContainer = f[2]
	v.visible = txt != ""
	if txt == "":
		return
	(f[0] as Label).text = txt
	(f[1] as ProgressBar).value = clampf(frac, 0.0, 1.0)


## d: sig [txt, f], enc [[txt, f]...], sem [txt, f], ev txt, pre [txt, activo]
func update_metas(d: Dictionary) -> void:
	var sg: Array = d.get("sig", ["", 0.0])
	_pon_fila(_met_sig, sg[0], sg[1])
	var en: Array = d.get("enc", [])
	for k in _met_enc.size():
		if k < en.size():
			_pon_fila(_met_enc[k], en[k][0], en[k][1])
		else:
			_pon_fila(_met_enc[k], "", 0.0)
	var sm: Array = d.get("sem", ["", 0.0])
	_pon_fila(_met_sem, sm[0], sm[1])
	var ev := String(d.get("ev", ""))
	_met_ev.visible = ev != ""
	_met_ev.text = ev
	var pr: Array = d.get("pre", ["", false])
	_met_pre.visible = String(pr[0]) != ""
	_met_pre.text = String(pr[0])
	_met_pre.disabled = not bool(pr[1])


func _feed_style(accent := ORANGE) -> StyleBoxFlat:
	var sb := _piece(10, 6, 1.0)   # opaco: sobre el tejado se transparentaba
	sb.border_width_left = 3
	sb.border_color = accent
	sb.border_width_top = 0; sb.border_width_right = 0; sb.border_width_bottom = 0
	sb.content_margin_left = 10
	return sb


# ---------------------------------------------------------- pulgar ---

func _build_thumb() -> void:
	# Recoger: disco naranja con la herramienta en mano. Mientras se mantiene,
	# recoge; el anillo de fuera es la carga, legible sin apartar la vista.
	_btn_harvest = Button.new()
	_btn_harvest.name = "BotonRecoger"
	_btn_harvest.focus_mode = Control.FOCUS_NONE
	_btn_harvest.custom_minimum_size = Vector2(DISCO, DISCO)
	var rr := int(DISCO * 0.5)
	var dn := _sb(ORANGE, rr)
	dn.shadow_color = Color(0.25, 0.08, 0.0, 0.35); dn.shadow_size = 12; dn.shadow_offset = Vector2(0, 3)
	var dh := _sb(ORANGE_HI, rr); dh.shadow_color = dn.shadow_color; dh.shadow_size = 12; dh.shadow_offset = dn.shadow_offset
	var dp := _sb(ORANGE_DK, rr); dp.shadow_color = dn.shadow_color; dp.shadow_size = 6; dp.shadow_offset = Vector2(0, 1)
	_btn_harvest.add_theme_stylebox_override("normal", dn)
	_btn_harvest.add_theme_stylebox_override("hover", dh)
	_btn_harvest.add_theme_stylebox_override("pressed", dp)
	_btn_harvest.add_theme_stylebox_override("hover_pressed", dp)
	_btn_harvest.add_theme_stylebox_override("disabled", _sb(INK_3, rr))
	_hold_btn(_btn_harvest, true)
	add_child(_btn_harvest)
	_gauge = Control.new()
	_gauge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.draw.connect(_draw_gauge)
	_btn_harvest.add_child(_gauge)
	var st := _vbox(2)
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn_harvest.add_child(st)
	_tool_glyph = _ic(TOOL_ICONS[0], 40, WHITE)
	_tool_glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	st.add_child(_tool_glyph)
	var rl := _lbl("Recoger", 12, WHITE, "Black")
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.add_child(rl)
	_load_txt = _lbl("0/8", 16, WHITE, "Black")
	_load_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.add_child(_load_txt)
	_kc_e = _keycap("E")
	_btn_harvest.add_child(_kc_e)

	# Saltar: pastilla encima del disco de recoger, mismo lado.
	_btn_salto = _btn("Saltar", "secondary", "", 80.0)
	_btn_salto.name = "BotonSaltar"
	_btn_salto.focus_mode = Control.FOCUS_NONE
	_btn_salto.pressed.connect(func() -> void: jump_pressed.emit())
	add_child(_btn_salto)
	_btn_subir = _btn("Subir", "primary", "", 80.0)
	_btn_subir.name = "BotonSubir"
	_btn_subir.focus_mode = Control.FOCUS_NONE
	_btn_subir.visible = false
	_btn_subir.pressed.connect(func() -> void: subir_pressed.emit())
	add_child(_btn_subir)

	# Vaciar: solo existe cuando sirve (junto al granero y con carga).
	_btn_dump = Button.new()
	_btn_dump.name = "BotonVaciar"
	_btn_dump.focus_mode = Control.FOCUS_NONE
	# Misma pieza que las barras (filo de 1 px); la llamada la ponen el icono
	# naranja y el golpe de escala al aparecer.
	var pn := _piece(12)
	var ph := pn.duplicate() as StyleBoxFlat
	ph.bg_color = WHITE
	var pp := pn.duplicate() as StyleBoxFlat
	pp.bg_color = Color(1.0, 0.90, 0.82)
	_btn_dump.add_theme_stylebox_override("normal", pn)
	_btn_dump.add_theme_stylebox_override("hover", ph)
	_btn_dump.add_theme_stylebox_override("pressed", pp)
	_btn_dump.add_theme_stylebox_override("hover_pressed", pp)
	_hold_btn(_btn_dump, false)
	_btn_dump.visible = false
	add_child(_btn_dump)
	var dbox := _hbox(6)
	dbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	dbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn_dump.add_child(dbox)
	dbox.add_child(_ic("granero", 18, ORANGE))
	_dump_txt = _lbl("Vaciar", 14, INK, "Bold")
	dbox.add_child(_dump_txt)
	dbox.add_child(_keycap("Q"))

	# Pista de contexto: ocupa el mismo hueco que Vaciar cuando este no esta.
	_hint = _float_lbl("", 14)
	add_child(_hint)


## Boton que se lee a mano: responde a cualquier dedo, no solo al primero.
## hold = Recoger (mantener); si no, Vaciar (un toque). El raton real tambien
## vale; el eco de raton del primer dedo se descarta para no contar dos veces.
func _hold_btn(b: Button, hold: bool) -> void:
	b.button_mask = 0           # el Button no se pulsa solo: lo hacemos aqui
	b.toggle_mode = true        # solo para pintar el estado "pressed"
	b.gui_input.connect(func(ev: InputEvent) -> void:
		var id := -2
		var down := false
		if ev is InputEventScreenTouch:
			id = ev.index; down = ev.pressed
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT \
				and ev.device != InputEvent.DEVICE_ID_EMULATION:
			id = -1; down = ev.pressed
		else:
			return
		b.accept_event()
		if not hold:
			b.set_pressed_no_signal(down)
			if down:
				dump_pressed.emit()
			return
		if down and _harvest_id == -2:
			_harvest_id = id
			b.set_pressed_no_signal(true)
			harvesting = true
			harvest_changed.emit(true)
		elif not down and id == _harvest_id:
			_release_harvest())


func _release_harvest() -> void:
	if _harvest_id == -2 and not harvesting:
		return
	_harvest_id = -2
	_btn_harvest.set_pressed_no_signal(false)
	harvesting = false
	harvest_changed.emit(false)


## Collar de carga: el mismo plastico blanco que el resto del HUD, con su filo,
## abrazando el disco; dentro corre la carga en naranja oscuro, ambar al 80 %
## y rojo llena. Empieza arriba y gira en sentido horario.
func _draw_gauge() -> void:
	var c := _gauge
	var ctr := c.size * 0.5
	var r := DISCO * 0.5 + ANILLO * 0.5
	c.draw_arc(ctr, r, 0, TAU, 128, Color(SURF.r, SURF.g, SURF.b, 0.97), ANILLO, true)
	c.draw_arc(ctr, DISCO * 0.5 + ANILLO + 0.5, 0, TAU, 128, HAIR, 1.0, true)
	c.draw_arc(ctr, r, 0, TAU, 128, Color(HAIR.r, HAIR.g, HAIR.b, 0.6), 4.0, true)
	if _load_cap > 0 and _load_now > 0:
		var f := clampf(float(_load_now) / _load_cap, 0.0, 1.0)
		c.draw_arc(ctr, r, -PI * 0.5, -PI * 0.5 + TAU * f, maxi(8, int(128 * f)), _load_col(), 4.0, true)


func _load_col() -> Color:
	if _load_now >= _load_cap:
		return RED
	if _load_now >= _load_cap * 0.8:
		return AMBER
	return ORANGE_DK


## Decide que ocupa el hueco sobre el disco: Vaciar, una pista o nada.
func _refresh_context() -> void:
	var can := _near_barn and _load_now > 0
	var antes := _btn_dump.visible
	_btn_dump.visible = can and not _panel.visible
	# Al aparecer da un golpe de escala: es una accion nueva en pantalla.
	if _btn_dump.visible and not antes and not Settings.reduce_motion:
		_btn_dump.pivot_offset = _btn_dump.size * 0.5
		_btn_dump.scale = Vector2(0.86, 0.86)
		create_tween().tween_property(_btn_dump, "scale", Vector2.ONE, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dump_txt.text = "Vaciar %.1f kg" % (_load_now * Cfg.kg())
	if can:
		_hint.text = ""
	elif _load_now >= _load_cap:
		_hint.text = "Carga llena · vuelve al granero"
	elif _load_now >= _load_cap * 0.8:
		_hint.text = "Casi lleno"
	else:
		_hint.text = ""
	_hint.visible = _hint.text != "" and not _panel.visible


# -------------------------------------------------------------- hoja ---

func _build_panel() -> void:
	# Velo sobre el campo: lo atenua sin taparlo y un toque en el lo cierra.
	_dim = ColorRect.new()
	_dim.name = "Velo"
	_dim.color = Color(0.078, 0.086, 0.102, 0.35)   # neutro: el azul enfriaba el cielo
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	_dim.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_close_panel())
	add_child(_dim)

	_panel = PanelContainer.new()
	_panel.name = "PanelTaller"
	var ps := _margins(_sb(SURF, 16, HAIR, 1), 14, 12)
	ps.shadow_color = Color(0.02, 0.04, 0.07, 0.30); ps.shadow_size = 28
	ps.shadow_offset = Vector2(-2, 6)
	_panel.add_theme_stylebox_override("panel", ps)
	_panel.visible = false
	add_child(_panel)

	var v := _vbox(10)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	_panel.add_child(v)

	# Cabecera: la cartera a la izquierda, cerrar a la derecha. El titulo lo
	# dice ya la pestana activa: repetirlo era aire.
	var head := _hbox(8)
	head.custom_minimum_size = Vector2(0, 32)
	v.add_child(head)
	head.add_child(_chip("coin", AMBER, true))
	_shop_coins = head.get_child(0).get_meta("lbl")
	head.add_child(_chip("semilla", INK_2, false))
	_shop_seeds = head.get_child(1).get_meta("lbl")
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(sp)
	_btn_volver = _btn("‹ Taller", "ghost", "", 32)
	_btn_volver.name = "VolverTaller"
	_btn_volver.visible = false
	_btn_volver.pressed.connect(func() -> void: _open_tab(Tab.HERRAMIENTAS))
	head.add_child(_btn_volver)
	_btn_ajustes = _btn("", "ghost", "ajustes", 32)
	_btn_ajustes.name = "Ajustes"
	_tsize(_btn_ajustes, Vector2(32, 32), Vector2(48, 48))
	_btn_ajustes.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn_ajustes.icon = Icons.get_icon("ajustes", 20, INK_2)
	_btn_ajustes.tooltip_text = "Ajustes del juego"
	_btn_ajustes.pressed.connect(func() -> void: _open_tab(Tab.AJUSTES))
	head.add_child(_btn_ajustes)
	var close := _btn("", "ghost", "equis", 32)
	close.name = "Cerrar"
	_tsize(close, Vector2(32, 32), Vector2(48, 48))
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.icon = Icons.get_icon("equis", 20, INK_2)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		(close.get_theme_stylebox(st) as StyleBoxFlat).content_margin_left = 6
		(close.get_theme_stylebox(st) as StyleBoxFlat).content_margin_right = 6
	close.tooltip_text = "Cerrar (Esc)"
	close.pressed.connect(_close_panel)
	head.add_child(close)

	# Pestanas segmentadas: un carril gris con la activa en blanco encima.
	var rail := PanelContainer.new()
	rail.add_theme_stylebox_override("panel", _margins(_sb(SURF_2, 10), 3, 3))
	v.add_child(rail)
	var tabs := _hbox(2)
	tabs.mouse_filter = Control.MOUSE_FILTER_PASS
	rail.add_child(tabs)
	_rail = rail
	var grupo := ButtonGroup.new()
	for k in N_TALLER:
		var tb := _tab_button(k, grupo)
		var idx := k
		tb.pressed.connect(func() -> void: _open_tab(idx))
		tabs.add_child(tb)
		_tab_btns.append(tb)

	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages.clip_contents = true
	v.add_child(pages)
	for k in TAB_NOMBRES.size():
		var sc := ScrollContainer.new()
		sc.set_anchors_preset(Control.PRESET_FULL_RECT)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.visible = false
		_slim_scrollbar(sc)
		pages.add_child(sc)
		_tab_pages.append(sc)
		var col := _vbox(0)
		col.mouse_filter = Control.MOUSE_FILTER_PASS
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.minimum_size_changed.connect(_queue_panel_fit)
		sc.add_child(col)
		sc.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _update_fade())
		sc.get_v_scroll_bar().changed.connect(_update_fade)
		sc.get_v_scroll_bar().visibility_changed.connect(_update_fade)
	# Degradado al pie: cuando la pagina sigue, la ultima fila no se corta en
	# seco sino que se funde con el plastico.
	var g := Gradient.new()
	g.set_color(0, Color(SURF.r, SURF.g, SURF.b, 0.0))
	g.set_color(1, Color(SURF.r, SURF.g, SURF.b, 0.75))   # atenua, no borra
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1)
	gt.width = 4; gt.height = 32
	_fade = TextureRect.new()
	_fade.texture = gt
	_fade.stretch_mode = TextureRect.STRETCH_SCALE
	_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.anchor_left = 0.0; _fade.anchor_right = 1.0
	_fade.anchor_top = 1.0; _fade.anchor_bottom = 1.0
	_fade.offset_top = -16.0; _fade.offset_right = -12.0
	_fade.visible = false
	pages.add_child(_fade)
	_build_tools(_page(Tab.HERRAMIENTAS))
	_build_upgrades(_page(Tab.MEJORAS))
	_build_conejo(_page(Tab.CONEJO))
	_build_farm(_page(Tab.GRANJA))
	_build_seeds(_page(Tab.SEMILLERO))
	_build_options(_page(Tab.AJUSTES))


## Ficha de cifra con icono (cartera de la cabecera).
func _chip(icon: String, icol: Color, strong: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _margins(_sb(SURF_2, 8), 10, 0))
	p.custom_minimum_size = Vector2(0, 32)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := _hbox(6)
	p.add_child(h)
	h.add_child(_ic(icon, 16, icol))
	var l := _lbl("0", 15 if strong else 13, INK if strong else INK_2, "Bold" if strong else "Medium")
	h.add_child(l)
	p.set_meta("lbl", l)
	return p


func _slim_scrollbar(sc: ScrollContainer) -> void:
	var bar := sc.get_v_scroll_bar()
	# 8 px: con 4 no se veia que la hoja seguia.
	var g := _sb(INK_3, 4)
	g.content_margin_left = 4; g.content_margin_right = 4
	var gh := _sb(INK_2, 4)
	gh.content_margin_left = 4; gh.content_margin_right = 4
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 4; empty.content_margin_right = 0
	bar.add_theme_stylebox_override("scroll", empty)
	bar.add_theme_stylebox_override("grabber", g)
	bar.add_theme_stylebox_override("grabber_highlight", gh)
	bar.add_theme_stylebox_override("grabber_pressed", gh)


func _page(t: int) -> VBoxContainer:
	return _tab_pages[t].get_child(0) as VBoxContainer


## Pestana: icono y rotulo juntos en el centro. El icono de Button se va al
## borde izquierdo y dejaba el rotulo suelto en medio; por eso van dentro.
func _tab_button(k: int, grupo: ButtonGroup) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = grupo
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tsize(b, Vector2(0, 32), Vector2(0, 48))
	b.set_meta("k", k)
	var hb := _hbox(6)
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(hb)
	var ic := _ic(TAB_ICONOS[k], 14, INK_2)
	hb.add_child(ic)
	var l := _lbl(TAB_NOMBRES[k], 12, INK_2, "Bold")
	hb.add_child(l)
	b.set_meta("ic", ic)
	b.set_meta("lbl", l)
	# Si algun rotulo no cabe con su icono (texto grande, hoja estrecha), se
	# retiran los iconos de TODAS las pestanas: mejor eso que unas si y otras no.
	b.resized.connect(_update_tab_icons)
	var n := _margins(_sb(Color(0, 0, 0, 0), 8), 6, 0)
	var hv := _margins(_sb(Color(1, 1, 1, 0.5), 8), 6, 0)
	var on := _margins(_sb(WHITE, 8), 6, 0)
	on.shadow_color = Color(0, 0, 0, 0.10); on.shadow_size = 3; on.shadow_offset = Vector2(0, 1)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	return b


func _update_tab_icons() -> void:
	# Aire por lado: 6 px con raton (la hoja es compacta), 12 con el dedo.
	var aire := 24.0 if touch_mode else 12.0
	var caben := true
	for tb in _tab_btns:
		var tl := tb.get_meta("lbl") as Label
		if tb.size.x < tl.get_combined_minimum_size().x + 14.0 + 6.0 + aire:
			caben = false
	for tb in _tab_btns:
		(tb.get_meta("ic") as TextureRect).visible = caben


## Abre la hoja (si no lo estaba) en la pestana t y la refresca.
func _open_tab(t: int) -> void:
	var was := _panel.visible
	if was and t != _tab:
		Sfx.click()
	_tab = t
	for k in _tab_pages.size():
		_tab_pages[k].visible = k == t
	for k in _tab_btns.size():
		var on := k == t
		_tab_btns[k].set_pressed_no_signal(on)
		(_tab_btns[k].get_meta("ic") as TextureRect).texture = Icons.get_icon(TAB_ICONOS[k], 14, ORANGE if on else INK_2)
		(_tab_btns[k].get_meta("lbl") as Label).add_theme_color_override("font_color", INK if on else INK_2)
	match t:
		Tab.HERRAMIENTAS: _refresh_tools()
		Tab.MEJORAS: _refresh_upgrades()
		Tab.CONEJO: _refresh_ropa(_money_v)
		Tab.GRANJA: _refresh_farm_rows()
		Tab.AJUSTES:
			_refresh_options()
			_refresh_controls_help()
	var en_ajustes := t == Tab.AJUSTES
	_rail.visible = not en_ajustes
	_btn_ajustes.visible = not en_ajustes
	_btn_volver.visible = en_ajustes
	_shop_coins.text = Cfg.fmt_num(_money_v)
	_panel.visible = true
	_dim.visible = true
	_set_play_hud(false)
	_fit_panel()
	_queue_panel_fit()
	if not was:
		Sfx.click()
		_slide_in()
	if _focus_on:
		_focus_first.call_deferred(_tab_pages[t])


func _close_panel() -> void:
	if _panel.visible:
		Sfx.click()
	_panel.visible = false
	_dim.visible = false
	_set_play_hud(true)


## Con la hoja abierta el racimo del pulgar y la mira sobran.
func _set_play_hud(on: bool) -> void:
	if not on:
		_release_harvest()
		_joy_touch = -1
		_look_touch = -1
		move_vec = Vector2.ZERO
		move_run = false
		_joy_zone.queue_redraw()
	_btn_harvest.visible = on
	_btn_subir.visible = on and _subir_on
	_reticle.visible = on
	# La cuenta y Taller quedaban asomando por la esquina de la hoja; la
	# cabecera de la hoja ya lleva monedas y semillas. Los avisos, bajo el
	# velo, eran manchas grises: vuelven al cerrar.
	_top_r.visible = on
	_left_col.visible = on
	_refresh_context()


func _slide_in() -> void:
	if Settings.reduce_motion:
		_panel.modulate.a = 1.0
		return
	var w := _panel_w()
	var a := 0.0 if Settings.lefty else -w      # borde izquierdo final
	var d := -28.0 if Settings.lefty else 28.0  # entra desde su borde
	_panel.offset_left = a + d
	_panel.offset_right = a + w + d
	_panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "offset_left", a, 0.22)
	tw.tween_property(_panel, "offset_right", a + w, 0.22)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.14)


# ------------------------------------------------------ filas de lista ---

## Fila de lista: sin caja propia. Las filas se separan con un filete; la
## seleccionada lleva una barra naranja a la izquierda.
func _row_style() -> StyleBoxFlat:
	var cs := _sb(Color(0, 0, 0, 0), 8)
	cs.content_margin_left = 8; cs.content_margin_right = 4
	cs.content_margin_top = 8; cs.content_margin_bottom = 8
	return cs


func _row_state(cs: StyleBoxFlat, state: String) -> void:
	cs.border_width_left = 0
	cs.bg_color = Color(0, 0, 0, 0)
	match state:
		"current":
			cs.bg_color = Color(ORANGE.r, ORANGE.g, ORANGE.b, 0.07)
			cs.border_width_left = 3
			cs.border_color = ORANGE
		"next":
			cs.border_width_left = 3
			cs.border_color = AMBER
		"dim":
			pass


## Losa de icono: 40 px, gris en reposo, naranja si es la que esta en uso.
func _tile(icon: String) -> Array:
	var tile := PanelContainer.new()
	var ts := _sb(SURF_2, 9)
	tile.add_theme_stylebox_override("panel", ts)
	tile.custom_minimum_size = Vector2(40, 40)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(cc)
	var ic := _ic(icon, 22, INK)
	cc.add_child(ic)
	return [tile, ts, ic]


func _row(col: VBoxContainer) -> Array:
	if col.get_child_count() > 0 and not (col.get_child(col.get_child_count() - 1) is Label):
		col.add_child(_rule())
	var row := PanelContainer.new()
	var cs := _row_style()
	row.add_theme_stylebox_override("panel", cs)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(row)
	var h := _hbox(12)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(h)
	return [row, cs, h]


func _text_block(title: String, sub: String) -> Array:
	var tv := _vbox(1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := _lbl(title, 15, INK, "Bold")
	tv.add_child(a)
	var b := _lbl(sub, 13, INK_2, "Regular")
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(b)
	return [tv, a, b]


## Accion de fila: ancho fijo para que todas las columnas cuadren.
func _action_btn() -> Button:
	var b := _btn("—", "secondary", "", 32)
	_tsize(b, Vector2(104, 32), Vector2(116, 48))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b


## Estado de un boton de accion de fila.
## st: "buy" (comprable), "poor" (sin dinero), "locked", "owned", "current".
func _set_action(b: Button, st: String, cost := 0) -> void:
	b.tooltip_text = ""
	match st:
		"buy":
			b.set_meta("icon_kind", "coin"); _style_btn(b, "primary")
			b.icon = Icons.get_icon("coin", 16, WHITE)
			b.text = Cfg.fmt_num(cost); b.disabled = false
		"poor":
			# Sin dinero: el precio en rojo. El candado queda para lo que
			# exige otra cosa antes (la herramienta anterior, otra rama).
			b.set_meta("icon_kind", ""); _style_btn(b, "secondary")
			b.icon = Icons.get_icon("coin", 16, RED)
			b.text = Cfg.fmt_num(cost); b.disabled = true
			b.tooltip_text = "Te faltan %s" % Cfg.fmt_num(cost - _money_v)
			b.add_theme_color_override("font_disabled_color", RED)
			return
		"locked":
			# El precio es informacion: se lee en gris medio, no en fantasma.
			b.set_meta("icon_kind", ""); _style_btn(b, "secondary")
			b.icon = Icons.get_icon("lock", 14, Color(0.541, 0.573, 0.608))
			b.text = Cfg.fmt_num(cost) if cost > 0 else "Cerrada"; b.disabled = true
		"owned":
			b.set_meta("icon_kind", ""); _style_btn(b, "ghost")
			b.icon = Icons.get_icon("check", 16, INK_2)
			b.text = "Comprada"; b.disabled = true
		"current":
			b.set_meta("icon_kind", ""); _style_btn(b, "ghost")
			b.icon = Icons.get_icon("check", 16, ORANGE)
			b.text = "En uso"; b.disabled = true
			b.add_theme_color_override("font_disabled_color", ORANGE_DK)
			return
	b.add_theme_color_override("font_disabled_color", INK_2)


# ------------------------------------------------- pestana herramientas ---

func _build_tools(col: VBoxContainer) -> void:
	for i in Cfg.TOOLS.size():
		var t: Dictionary = Cfg.TOOLS[i]
		var r := _row(col)
		var h: HBoxContainer = r[2]
		var tile := _tile(TOOL_ICONS[i])
		h.add_child(tile[0])
		var datos := "%.0f/s · alcance %.1f m · ancho %.0f m · carga %d" % [t["rate"], t["range"], Cfg.tool_ancho(i), t["load"]]
		var tb := _text_block(t["name"], datos)
		h.add_child(tb[0])
		var b := _action_btn()
		var lvl := i
		b.pressed.connect(func() -> void: buy_tool.emit(lvl))
		h.add_child(b)
		_tool_rows.append({ "row": r[0], "btn": b, "style": r[1], "tile": tile[1], "icon": tile[2],
			"kind": TOOL_ICONS[i], "sub": tb[2], "datos": datos })


func _refresh_tools() -> void:
	var money := _money_v
	var level := _level_v
	for i in _tool_rows.size():
		var d: Dictionary = _tool_rows[i]
		var b: Button = d["btn"]
		var cs: StyleBoxFlat = d["style"]
		var ts: StyleBoxFlat = d["tile"]
		var ic: TextureRect = d["icon"]
		var cost := int(Cfg.TOOLS[i]["cost"])
		var sub: Label = d["sub"]
		sub.text = d["datos"]
		ts.bg_color = SURF_2
		ic.texture = Icons.get_icon(d["kind"], 22, INK)
		if i == level:
			_set_action(b, "current")
			_row_state(cs, "current")
			ts.bg_color = ORANGE
			ic.texture = Icons.get_icon(d["kind"], 22, WHITE)
		elif i < level:
			_set_action(b, "owned")
			_row_state(cs, "")
		elif i == level + 1:
			_set_action(b, "buy" if money >= cost else "poor", cost)
			_row_state(cs, "")
		else:
			# Bloqueada: se dice por que, que el candado solo no lo explica.
			_set_action(b, "locked", cost)
			_row_state(cs, "dim")
			ic.texture = Icons.get_icon(d["kind"], 22, INK_3)
			sub.text = "%s\nRequiere %s" % [d["datos"], String(Cfg.TOOLS[i - 1]["name"]).to_lower()]
	if _tab == Tab.HERRAMIENTAS and level < _tool_rows.size():
		var sc := _tab_pages[Tab.HERRAMIENTAS]
		var row: Control = _tool_rows[level]["row"]
		sc.ensure_control_visible.call_deferred(row)


# ------------------------------------------------------ pestana granja ---

func _build_farm(col: VBoxContainer) -> void:
	# Cabecera: el almacen del granero con su barra de llenado.
	var r := _row(col)
	var h: HBoxContainer = r[2]
	var tile := _tile("almacen")
	h.add_child(tile[0])
	var tb := _text_block("Granero", "")
	h.add_child(tb[0])
	_farm_title = tb[1]
	_farm_sub = tb[2]
	_farm_bar = Control.new()
	_farm_bar.custom_minimum_size = Vector2(0, 6)
	_farm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_farm_bar.draw.connect(func() -> void:
		var rc := Rect2(Vector2.ZERO, _farm_bar.size)
		_capsule(_farm_bar, rc, SURF_2, 3.0)
		if _farm_frac > 0.0:
			var w := maxf(rc.size.x * _farm_frac, 6.0)
			_capsule(_farm_bar, Rect2(rc.position, Vector2(w, rc.size.y)), AMBER if _farm_frac < 0.95 else RED, 3.0))
	(tb[0] as VBoxContainer).add_child(_farm_bar)

	col.add_child(_section("Maquinas · trabajan solas"))
	for i in Cfg.MAQUINAS.size():
		var d: Dictionary = Cfg.MAQUINAS[i]
		var rr := _row(col)
		var hh: HBoxContainer = rr[2]
		var t := _tile("tractor")
		hh.add_child(t[0])
		var datos := "%.0f/s · ancho %.1f m (%d filas) · tolva %d" % [Cfg.maq_ritmo(i), Cfg.maq_ancho(i), d["filas"], d["tolva"]]
		var txt := _text_block(d["name"], datos)
		hh.add_child(txt[0])
		var b := _action_btn()
		var idx := i
		b.pressed.connect(func() -> void: buy_machine.emit(idx))
		hh.add_child(b)
		_maq_rows.append({ "row": rr[0], "style": rr[1], "tile": t[1], "icon": t[2], "sub": txt[2], "btn": b, "datos": datos })

	col.add_child(_section("Procesado · paga mas por cada pieza"))
	for i in Cfg.PLANTAS.size():
		var d: Dictionary = Cfg.PLANTAS[i]
		var rr := _row(col)
		var hh: HBoxContainer = rr[2]
		var t := _tile(d["icon"])
		hh.add_child(t[0])
		var datos := "Paga +%.1f por pieza · procesa %.0f/s" % [d["extra"], d["ritmo"]]
		var txt := _text_block(d["name"], datos)
		hh.add_child(txt[0])
		var b := _action_btn()
		var idx := i
		b.pressed.connect(func() -> void: buy_planta.emit(idx))
		hh.add_child(b)
		_plant_rows.append({ "row": rr[0], "style": rr[1], "tile": t[1], "icon": t[2], "sub": txt[2], "btn": b, "datos": datos, "kind": d["icon"] })


func _refresh_farm_rows() -> void:
	if _farm_title == null:
		return
	var stock: int = _farm_info.get("stock", 0)
	var ritmo: float = _farm_info.get("ritmo", 0.0)
	_farm_frac = clampf(float(stock) / Cfg.ALMACEN, 0.0, 1.0)
	_farm_title.text = "Granero · %s / %s" % [Cfg.fmt_num(stock), Cfg.fmt_num(Cfg.ALMACEN)]
	if ritmo > 0.0:
		_farm_sub.text = "Procesan hasta %.0f/s · primero la que mas paga" % ritmo
	else:
		_farm_sub.text = "Sin plantas: el mayorista se lo lleva a granel"
	_farm_bar.queue_redraw()
	var estados: Array = _farm_info.get("estados", [])
	for i in _maq_rows.size():
		var d: Dictionary = _maq_rows[i]
		var own := i < _farm_mq.size() and _farm_mq[i]
		var prev := i == 0 or (i - 1 < _farm_mq.size() and _farm_mq[i - 1])
		_fila_granja(d, own, prev, int(Cfg.MAQUINAS[i]["cost"]), "tractor",
			("%s\n%s" % [String(estados[i]) if i < estados.size() else "", d["datos"]]) if own else d["datos"],
			"" if i == 0 else String(Cfg.MAQUINAS[i - 1]["name"]))
	for i in _plant_rows.size():
		var d: Dictionary = _plant_rows[i]
		var own := i < _farm_pl.size() and _farm_pl[i] == 1
		var prev := i == 0 or (i - 1 < _farm_pl.size() and _farm_pl[i - 1] == 1)
		_fila_granja(d, own, prev, int(Cfg.PLANTAS[i]["cost"]), d["kind"],
			("%s · trabajando" % d["datos"]) if own and stock > 0 else d["datos"],
			"" if i == 0 else String(Cfg.PLANTAS[i - 1]["name"]))


func _fila_granja(d: Dictionary, own: bool, prev: bool, cost: int, kind: String, sub_txt: String, requiere: String) -> void:
	var b: Button = d["btn"]
	var cs: StyleBoxFlat = d["style"]
	var ts: StyleBoxFlat = d["tile"]
	var ic: TextureRect = d["icon"]
	var sub: Label = d["sub"]
	sub.text = sub_txt
	ts.bg_color = SURF_2
	ic.texture = Icons.get_icon(kind, 22, INK)
	if own:
		_set_action(b, "owned")
		b.text = "En marcha"
		_row_state(cs, "current")
		ts.bg_color = ORANGE
		ic.texture = Icons.get_icon(kind, 22, WHITE)
	elif prev:
		_set_action(b, "buy" if _money_v >= cost else "poor", cost)
		_row_state(cs, "")
	else:
		_set_action(b, "locked", cost)
		_row_state(cs, "dim")
		ic.texture = Icons.get_icon(kind, 22, INK_3)
		sub.text = "%s\nRequiere %s" % [sub_txt, requiere.to_lower()]


# ----------------------------------------------------- pestana mejoras ---

func _build_upgrades(col: VBoxContainer) -> void:
	# Herramienta en uso, su rama y el linaje de todo lo anterior.
	var r := _row(col)
	var h: HBoxContainer = r[2]
	# Cabecera en losa neutra: el naranja de esta pestana es la rama elegida.
	var tile := _tile(TOOL_ICONS[0])
	_up_tile = tile[1]
	_up_icon = tile[2]
	h.add_child(tile[0])
	var tv := _vbox(1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	_up_title = _lbl("", 15, INK, "Bold")
	tv.add_child(_up_title)
	_up_sub = _lbl("", 13, INK_2, "Regular")
	tv.add_child(_up_sub)
	_up_lineage = _lbl("", 13, INK_2, "Regular")
	_up_lineage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(_up_lineage)

	col.add_child(_section("Rama · una por herramienta"))
	for k in Progreso.BRANCHES.size():
		var br: Dictionary = Progreso.BRANCHES[k]
		var rr := _row(col)
		var hh: HBoxContainer = rr[2]
		var t2 := _tile(br["icon"])
		hh.add_child(t2[0])
		var tb := _text_block(br["name"], br["desc"])
		hh.add_child(tb[0])
		var b := _action_btn()
		var bid := k + 1
		b.pressed.connect(func() -> void: buy_branch.emit(_level_v, bid))
		hh.add_child(b)
		_branch_rows.append({ "btn": b, "style": rr[1], "tile": t2[1], "icon": t2[2], "kind": br["icon"],
			"sub": tb[2], "desc": br["desc"] })

	col.add_child(_section("Mango · solo aspecto"))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(grid)
	for k in Progreso.SKINS.size():
		var sid := k
		var sb := _btn("", "secondary", "", 46)
		_tsize(sb, Vector2(0, 46), Vector2(0, 56))
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		sb.add_theme_font_size_override("font_size", _fs(12))
		sb.add_theme_constant_override("line_spacing", -2)
		sb.pressed.connect(func() -> void: buy_skin.emit(sid))
		grid.add_child(sb)
		_skin_btns.append(sb)




## Pestaña del conejo: vista previa que gira y todo lo que se elige de el.
func _build_conejo(col: VBoxContainer) -> void:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(0, 230)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(svc)
	_prev_vp = SubViewport.new()
	_prev_vp.own_world_3d = true
	_prev_vp.transparent_bg = true
	_prev_vp.msaa_3d = Viewport.MSAA_4X
	_prev_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(_prev_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.92, 0.96)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 2.4
	var we := WorldEnvironment.new()
	we.environment = env
	_prev_vp.add_child(we)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.75, 0.55, 0)
	luz.light_energy = 1.25
	_prev_vp.add_child(luz)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.22, 4.6)
	cam.fov = 34.0
	_prev_vp.add_child(cam)
	cam.look_at(Vector3(0, 1.05, 0))
	_prev_pj = PersonajeScript.new()
	_prev_pj.rotation.y = PI            # de cara a la camara
	_prev_vp.add_child(_prev_pj)

	for kind: String in Progreso.TIPOS:
		col.add_child(_section(Progreso.TIPO_NOMBRE[kind]))
		var gr := GridContainer.new()
		gr.columns = 5 if kind in ["piel", "ojos"] else 3
		gr.add_theme_constant_override("h_separation", 6)
		gr.add_theme_constant_override("v_separation", 6)
		gr.mouse_filter = Control.MOUSE_FILTER_PASS
		col.add_child(gr)
		var lista: Array = Progreso.catalogo(kind)
		for k in lista.size():
			var idx := k
			var rb := _btn("", "secondary", "", 46)
			_tsize(rb, Vector2(0, 46), Vector2(0, 56))
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			rb.add_theme_font_size_override("font_size", _fs(12))
			rb.add_theme_constant_override("line_spacing", -2)
			rb.pressed.connect(func() -> void: buy_ropa.emit(kind, idx))
			gr.add_child(rb)
			_ropa_btns.append({ "btn": rb, "kind": kind, "i": k })

## Muestra de color redonda con filo, para los botones de ropa. Cacheada.
func _swatch(c: Color, vacio := false) -> ImageTexture:
	var key := "%s|%s" % [c.to_html(), vacio]
	if _swatch_cache.has(key):
		return _swatch_cache[key]
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var r := n * 0.5 - 1.0
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length()
			if d <= r:
				var px := c
				if d > r - 3.0:
					px = Color(0.10, 0.12, 0.14, 0.55)
				elif vacio and absf(float(x - y)) < 2.5:
					px = Color(0.85, 0.26, 0.21)
				img.set_pixel(x, y, px)
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(22, 22))
	_swatch_cache[key] = t
	return t


func _refresh_upgrades() -> void:
	var money := _money_v
	var level := _level_v
	var chosen := Progreso.branch_of(level)
	var herr := String(Cfg.TOOLS[level]["name"])
	_up_icon.texture = Icons.get_icon(TOOL_ICONS[level], 22, INK)
	_up_title.text = herr
	if chosen > 0:
		var br: Dictionary = Progreso.BRANCHES[chosen - 1]
		_up_sub.text = "Rama %s · %s" % [String(br["name"]).to_lower(), br["desc"]]
	else:
		_up_sub.text = "Sin rama: elige una abajo"
	_up_lineage.text = _linaje_texto(level)
	_up_lineage.visible = level > 0
	var bc := Progreso.branch_cost(level)
	for k in _branch_rows.size():
		var d: Dictionary = _branch_rows[k]
		var b: Button = d["btn"]
		var rs: StyleBoxFlat = d["style"]
		var ts: StyleBoxFlat = d["tile"]
		var ic: TextureRect = d["icon"]
		var sub: Label = d["sub"]
		sub.text = d["desc"]
		ts.bg_color = SURF_2
		ic.texture = Icons.get_icon(d["kind"], 22, INK)
		if chosen == k + 1:
			_set_action(b, "current")
			_row_state(rs, "current")
			ts.bg_color = ORANGE
			ic.texture = Icons.get_icon(d["kind"], 22, WHITE)
		elif chosen > 0:
			_set_action(b, "locked")
			_row_state(rs, "dim")
			ic.texture = Icons.get_icon(d["kind"], 22, INK_3)
			sub.text = "%s\nEsta herramienta ya lleva otra rama" % d["desc"]
		else:
			_set_action(b, "buy" if money >= bc else "poor", bc)
			_row_state(rs, "")
	for k in _skin_btns.size():
		var sb := _skin_btns[k]
		var sk: Dictionary = Progreso.SKINS[k]
		sb.tooltip_text = "Mango %s" % sk["name"]
		sb.set_meta("icon_kind", "")
		sb.icon = null
		if Progreso.is_selected(k):
			_style_btn(sb, "secondary")
			var on := sb.get_theme_stylebox("disabled").duplicate() as StyleBoxFlat
			on.bg_color = Color(ORANGE.r, ORANGE.g, ORANGE.b, 0.10)
			on.set_border_width_all(2); on.border_color = ORANGE
			sb.add_theme_stylebox_override("disabled", on)
			sb.add_theme_color_override("font_disabled_color", ORANGE_DK)
			sb.text = "%s\nen uso" % sk["name"]
			sb.disabled = true
		elif Progreso.owns(k):
			_style_btn(sb, "secondary")
			sb.text = "%s\nusar" % sk["name"]
			sb.disabled = false
		elif int(sk["cost"]) > 0:
			# Un mango es solo aspecto: blanco con su precio y la moneda. El
			# naranja relleno queda para comprar herramienta o rama.
			var ok := money >= int(sk["cost"])
			_style_btn(sb, "secondary")
			sb.icon = Icons.get_icon("coin", 14, AMBER if ok else RED)
			sb.text = "%s\n%s" % [sk["name"], Cfg.fmt_num(int(sk["cost"]))]
			sb.disabled = not ok
			if not ok:
				sb.add_theme_color_override("font_disabled_color", RED)
		else:
			_style_btn(sb, "secondary")
			sb.text = "%s\n%d variedades" % [sk["name"], int(sk["seeds_req"])]
			sb.disabled = true


func _refresh_ropa(money: int) -> void:
	for d in _ropa_btns:
		var rb: Button = d["btn"]
		var kind: String = d["kind"]
		var i: int = d["i"]
		var item: Dictionary = Progreso.catalogo(kind)[i]
		var puesto := Progreso.actual(kind) == i
		var tiene := Progreso.owns_ropa(kind, i)
		var cost := Progreso.coste(kind, i)
		var c: Color = item["color"]
		var vacio := (kind == "guante" or kind == "sombrero" or kind == "pelo") and i == 0
		rb.icon = _swatch(Progreso.piel_color() if vacio else c, vacio)
		_style_btn(rb, "secondary")
		rb.remove_theme_color_override("font_disabled_color")
		var nom := String(item["name"])
		if kind == "piel" or kind == "ojos":
			rb.text = nom
			rb.alignment = HORIZONTAL_ALIGNMENT_CENTER
			rb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rb.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		if puesto:
			var on := rb.get_theme_stylebox("disabled").duplicate() as StyleBoxFlat
			on.bg_color = Color(ORANGE.r, ORANGE.g, ORANGE.b, 0.10)
			on.set_border_width_all(2); on.border_color = ORANGE
			rb.add_theme_stylebox_override("disabled", on)
			rb.add_theme_color_override("font_disabled_color", ORANGE_DK)
			if not kind in ["piel", "ojos"]:
				rb.text = "%s\nen uso" % nom
			rb.disabled = true
		elif tiene:
			if not kind in ["piel", "ojos"]:
				rb.text = "%s\nponer" % nom
			rb.disabled = false
		else:
			var ok := money >= cost
			rb.text = "%s\n%s monedas" % [nom, Cfg.fmt_num(cost)]
			rb.disabled = not ok
			if not ok:
				rb.add_theme_color_override("font_disabled_color", RED)


## Linaje: cada herramienta que ya llevas con su rama
## ("Cepillo (alcance) › Cucharilla (sin rama)"). Abreviado parecia cortado.
func _linaje_texto(level: int) -> String:
	var partes: PackedStringArray = []
	for k in range(level):
		var nom := String(Cfg.TOOLS[k]["name"]).split(" ")[0]
		var b := Progreso.branch_of(k)
		var rama := "sin rama" if b == 0 else String(Progreso.BRANCHES[b - 1]["name"]).to_lower()
		partes.append("%s (%s)" % [nom, rama])
	return "Antes: " + " › ".join(partes)


# ---------------------------------------------------- pestana semillero ---

func _build_seeds(col: VBoxContainer) -> void:
	_seed_sub = _lbl("", 13, INK_2, "Medium")
	_seed_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_seed_sub.custom_minimum_size = Vector2(0, 28)
	col.add_child(_seed_sub)
	for i in Seeds.VARIEDADES.size():
		var vr: Dictionary = Seeds.VARIEDADES[i]
		var r := _row(col)
		var h: HBoxContainer = r[2]
		h.add_theme_constant_override("separation", 10)
		# Losa teñida del color de la rareza: se lee de un vistazo sin leer.
		var tile := _tile("semilla")
		h.add_child(tile[0])
		var dot: TextureRect = tile[2]
		dot.set_meta("tile", tile[1])
		var tbs := _text_block(Seeds.nombre(i), "%s · %s %%" % [Seeds.RARITIES[vr["rarity"]], _pct(vr["prob"])])
		h.add_child(tbs[0])
		_seed_names.append(tbs[1])
		var cnt := _lbl("×0", 14, INK, "Bold")
		cnt.custom_minimum_size = Vector2(40, 0)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(cnt)
		var vi := i
		var sell := _btn("Vender", "secondary", "", 30)
		_tsize(sell, Vector2(70, 30), Vector2(80, 48))
		sell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sell.tooltip_text = "Vende las repetidas"
		sell.pressed.connect(func() -> void: seed_sell.emit(vi))
		h.add_child(sell)
		var fuse := _btn("Fundir", "secondary", "", 30)
		_tsize(fuse, Vector2(66, 30), Vector2(76, 48))
		fuse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fuse.tooltip_text = "Funde varias en una de rareza mayor"
		fuse.pressed.connect(func() -> void: seed_fuse.emit(vi))
		h.add_child(fuse)
		_seed_rows.append({ "count": cnt, "rarity": int(vr["rarity"]), "sell": sell, "fuse": fuse, "dot": dot })


func _pct(p: float) -> String:
	return ("%.1f" % p) if p < 10.0 else ("%d" % int(p))


# ----------------------------------------------------- pestana ajustes ---

func _build_options(col: VBoxContainer) -> void:
	col.add_child(_section("Controles"))
	var minus := _btn("−", "secondary", "", 30); _tsize(minus, Vector2(30, 30), Vector2(48, 48))
	minus.alignment = HORIZONTAL_ALIGNMENT_CENTER
	minus.pressed.connect(func() -> void: _set_sens(Settings.sens - 0.1))
	_sens_lbl = _lbl("1.0", 14, INK, "Bold"); _sens_lbl.custom_minimum_size = Vector2(36, 0)
	_sens_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := _btn("+", "secondary", "", 30); _tsize(plus, Vector2(30, 30), Vector2(48, 48))
	plus.alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.pressed.connect(func() -> void: _set_sens(Settings.sens + 0.1))
	_opt_row(col, "Sensibilidad de mirada", [minus, _sens_lbl, plus])
	_opt_row(col, "Invertir eje vertical", [_switch("iy", func() -> void:
		Settings.invert_y = not Settings.invert_y; Settings.apply())])
	_opt_row(col, "Controles para zurdos", [_switch("lefty", func() -> void:
		Settings.lefty = not Settings.lefty; Settings.apply())])
	_opt_row(col, "Vista en tercera persona", [_switch("tp", func() -> void:
		vista_pressed.emit())])
	# Triangulo de recogida: cuando se ve. Ciclo: nunca / al recoger / siempre.
	_zona_btn = _btn("", "secondary", "", 30); _tsize(_zona_btn, Vector2(150, 30), Vector2(170, 48))
	_zona_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zona_btn.pressed.connect(func() -> void:
		Settings.zona = (Settings.zona + 1) % 3
		Settings.apply())
	_opt_row(col, "Zona de recogida", [_zona_btn])
	# Cultivo: cambia el aspecto, el peso y lo que paga cada pieza. Es un solo dato.
	_cul_btn = _btn("", "secondary", "", 30); _tsize(_cul_btn, Vector2(150, 30), Vector2(170, 48))
	_cul_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cul_btn.pressed.connect(func() -> void:
		Settings.cultivo = (Settings.cultivo + 1) % Cfg.CULTIVOS.size()
		Settings.apply())
	# El juego es de zanahorias: el selector queda construido pero fuera de la hoja.
	_cul_btn.visible = false
	_mus_btn = _btn("", "secondary", "", 30); _tsize(_mus_btn, Vector2(150, 30), Vector2(170, 48))
	_mus_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mus_btn.pressed.connect(func() -> void:
		Settings.musica = (Settings.musica + 1) % 4
		Settings.apply())
	_opt_row(col, "Música de fondo", [_mus_btn])
	_efe_btn = _btn("", "secondary", "", 30); _tsize(_efe_btn, Vector2(150, 30), Vector2(170, 48))
	_efe_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_efe_btn.pressed.connect(func() -> void:
		Settings.efectos = (Settings.efectos + 1) % 4
		Settings.apply()
		Sfx.coin())
	_opt_row(col, "Efectos de sonido", [_efe_btn])

	col.add_child(_section("Lectura"))
	var tx := _btn("", "secondary", "", 30); _tsize(tx, Vector2(104, 30), Vector2(116, 48))
	tx.alignment = HORIZONTAL_ALIGNMENT_CENTER
	tx.pressed.connect(func() -> void:
		var pasos := [1.0, 1.25, 1.5]
		var i := pasos.find(Settings.text_scale)
		Settings.text_scale = pasos[(i + 1) % pasos.size()]
		Settings.apply())
	_opt_btns["txt"] = tx
	_opt_row(col, "Tamaño de la interfaz", [tx])
	_opt_row(col, "Movimiento reducido", [_switch("rm", func() -> void:
		Settings.reduce_motion = not Settings.reduce_motion; Settings.apply())])
	_opt_row(col, "Paleta para daltónicos", [_switch("cb", func() -> void:
		Settings.colorblind = not Settings.colorblind; Settings.apply())])

	col.add_child(_section("Rendimiento"))
	var q := _btn("", "secondary", "", 30); _tsize(q, Vector2(104, 30), Vector2(116, 48))
	q.alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.pressed.connect(func() -> void:
		quality_cycled.emit()
		_refresh_options())
	_opt_btns["q"] = q
	_opt_row(col, "Calidad gráfica", [q])

	_help_title = _section("Teclas y mando")
	col.add_child(_help_title)
	_controls_help = _vbox(0)
	col.add_child(_controls_help)
	_refresh_controls_help()
	_refresh_options()


func _opt_row(col: VBoxContainer, title: String, ctrls: Array) -> void:
	var r := _row(col)
	var h: HBoxContainer = r[2]
	h.add_theme_constant_override("separation", 6)
	(r[1] as StyleBoxFlat).content_margin_top = 5
	(r[1] as StyleBoxFlat).content_margin_bottom = 5
	var t := _lbl(title, 14, INK, "Medium")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	for c in ctrls:
		h.add_child(c)


## Interruptor Si/No: pista con bola, naranja encendido. En modo dedo la zona
## que se puede tocar (56x48) es mayor que la pista que se ve (52x30).
func _switch(key: String, on_toggle: Callable) -> Button:
	var b := Button.new()
	_tsize(b, Vector2(44, 26), Vector2(56, 48))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.flat = true
	b.pressed.connect(on_toggle)
	var e := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(st, e)
	b.draw.connect(func() -> void:
		var on: bool = b.get_meta("on", false)
		var ts := Vector2(52, 30) if touch_mode else Vector2(44, 26)
		var o := ((b.size - ts) * 0.5).round()
		var r := ts.y * 0.5
		var rc := Rect2(o, ts)
		if on:
			_capsule(b, rc, ORANGE, r)
		else:
			# Apagado: pista hundida con filo, que se vea sobre el blanco.
			_capsule(b, rc, Color(0.749, 0.769, 0.792), r)
			_capsule(b, rc.grow(-1.0), Color(0.886, 0.898, 0.910), r - 1.0)
		var bola := o + Vector2(ts.x - r if on else r, r)
		b.draw_circle(bola + Vector2(0, 0.6), r - 3.0, Color(0, 0, 0, 0.12))
		b.draw_circle(bola, r - 3.0, WHITE)
		if b.has_focus() and _focus_on:
			b.draw_arc(o + ts * 0.5, ts.x * 0.5 + 3.0, 0, TAU, 48, ORANGE, 1.5, true))
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	_opt_btns[key] = b
	return b


func _set_switch(key: String, on: bool) -> void:
	if _opt_btns.has(key):
		var b: Button = _opt_btns[key]
		b.set_meta("on", on)
		b.tooltip_text = "Sí" if on else "No"
		b.queue_redraw()


## Chuleta de controles del modo en uso.
const AYUDA_PC := [
	["Mirar", "Ratón"], ["Moverse", "W A S D"], ["Correr", "Mayús"],
	["Recoger", "Clic izq. · E · Espacio"], ["Vaciar en el granero", "Q"],
	["Plantar granero", "F"], ["Subir / bajar de máquina", "G"], ["Taller", "Tab"], ["Pestañas", "1 2 3 4 5"], ["Vista 1.ª / 3.ª persona", "V"],
	["Soltar ratón · menú", "Esc"],
	["Mando", "Sticks · L3 correr · A/RT recoger · X vaciar · Y taller · LB/RB pestañas"],
]
const AYUDA_DEDO := [
	["Moverse", "Pulgar izquierdo: el joystick nace donde tocas"],
	["Correr", "Saca el pulgar más allá del aro"],
	["Mirar", "Arrastra en la mitad derecha"],
	["Recoger", "Mantén el disco naranja; puedes andar a la vez"],
	["Vaciar", "Aparece junto al granero"],
	["Máquinas", "Junto a una máquina: botón Subir. Pulgar = volante, avanza y cosecha"],
	["Menús", "Taller: botón arriba a la derecha · Ajustes: engranaje de la hoja"],
	["Vista", "Botón del ojo: primera o tercera persona"],
]


func _refresh_controls_help() -> void:
	if _controls_help == null:
		return
	_help_title.text = "Gestos" if touch_mode else "Teclas y mando"
	for c in _controls_help.get_children():
		c.queue_free()
	for par: Array in (AYUDA_DEDO if touch_mode else AYUDA_PC):
		var h := _hbox(12)
		h.custom_minimum_size = Vector2(0, 26)
		var a := _lbl(par[0], 13, INK_2, "Regular")
		a.custom_minimum_size = Vector2(150, 0)
		h.add_child(a)
		var b := _lbl(par[1], 13, INK, "Bold")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(b)
		_controls_help.add_child(h)


func _set_sens(v: float) -> void:
	Settings.sens = clampf(snappedf(v, 0.1), 0.3, 3.0)
	Settings.apply()


func _refresh_options() -> void:
	if _sens_lbl: _sens_lbl.text = "%.1f" % Settings.sens
	if _zona_btn: _zona_btn.text = ["Nunca", "Al recoger", "Siempre"][Settings.zona]
	if _cul_btn: _cul_btn.text = String(Cfg.cultivo()["nombre"])
	for k in _seed_names.size():
		_seed_names[k].text = Seeds.nombre(k)
	if _ic_cultivo: _ic_cultivo.texture = Icons.get_icon(String(Cfg.cultivo()["icono"]), 18, ORANGE)
	if _mus_btn: _mus_btn.text = ["Silencio", "Baja", "Normal", "Alta"][Settings.musica]
	if _efe_btn: _efe_btn.text = ["Silencio", "Bajos", "Normales", "Altos"][Settings.efectos]
	_set_switch("lefty", Settings.lefty)
	_set_switch("iy", Settings.invert_y)
	_set_switch("cb", Settings.colorblind)
	_set_switch("rm", Settings.reduce_motion)
	_set_switch("tp", Settings.tercera)
	if _opt_btns.has("txt"):
		_opt_btns["txt"].text = {1.0: "Normal", 1.25: "Grande", 1.5: "Muy grande"}.get(Settings.text_scale, "Normal")
	if _opt_btns.has("q"): _opt_btns["q"].text = Quality.tier_name()


# ------------------------------------------------- API usada por Main ---

func shop_visible() -> bool:
	return _panel.visible and (_tab == Tab.HERRAMIENTAS or _tab == Tab.MEJORAS or _tab == Tab.CONEJO or _tab == Tab.GRANJA)


func farm_visible() -> bool:
	return _panel.visible and _tab == Tab.GRANJA


## Estado de la granja para la pestana: lo que hace cada maquina, que hay
## construido y cuanto queda en el granero. Main lo manda cuatro veces por
## segundo mientras la pestana esta abierta, y al comprar.
func update_farm(info: Dictionary, maquinas: Array[bool], plantas: PackedByteArray, money: int) -> void:
	_farm_info = info
	_farm_mq = maquinas
	_farm_pl = plantas
	_money_v = money
	if farm_visible():
		_refresh_farm_rows()
		_shop_coins.text = Cfg.fmt_num(_money_v)


## Abre el Taller directamente en la pestana de la granja.
func open_farm(money: int) -> void:
	_money_v = money
	_open_tab(Tab.GRANJA)


## Abre o cierra el Taller. Tras una compra Main lo vuelve a abrir: se queda
## en la pestana en la que estaba (Herramientas o Mejoras).
func set_shop(on: bool, money: int, level: int) -> void:
	_money_v = money
	_level_v = level
	if not on:
		if shop_visible():
			_close_panel()
		return
	var t: int = _tab if shop_visible() else Tab.HERRAMIENTAS
	_open_tab(t)


func seeds_visible() -> bool:
	return _panel.visible and _tab == Tab.SEMILLERO


func set_seeds(on: bool) -> void:
	if on:
		_open_tab(Tab.SEMILLERO)
	elif seeds_visible():
		_close_panel()


func update_seeds(total: int, distintas: int, found: PackedInt32Array) -> void:
	_seed_sub.text = "%d de %d variedades · cobras ×%.2f en cada entrega\nAlbum: completa una rareza y cobras un premio; con las ocho, +10 %% para siempre" % [distintas, Seeds.VARIEDADES.size(), Seeds.pay_mult()]
	_seeds_count.text = "%s · %d/%d" % [Cfg.fmt_num(total), distintas, Seeds.VARIEDADES.size()]
	_shop_seeds.text = "%s · %d/%d" % [Cfg.fmt_num(total), distintas, Seeds.VARIEDADES.size()]
	for i in _seed_rows.size():
		var n: int = found[i] if i < found.size() else 0
		var d: Dictionary = _seed_rows[i]
		var lbl: Label = d["count"]
		lbl.text = "×%d" % n
		var rc: Color = Seeds.rarity_color(d["rarity"])
		var dot := d["dot"] as TextureRect
		dot.texture = Icons.get_icon("semilla", 22, rc.darkened(0.12) if n > 0 else INK_3)
		(dot.get_meta("tile") as StyleBoxFlat).bg_color = Color(rc.r, rc.g, rc.b, 0.16) if n > 0 else SURF_2
		lbl.add_theme_color_override("font_color", INK if n > 0 else INK_3)
		var sb: Button = d["sell"]
		var fb: Button = d["fuse"]
		sb.disabled = n <= 1
		fb.disabled = not Seeds.can_fuse(i)


func options_visible() -> bool:
	return _panel.visible and _tab == Tab.AJUSTES


func set_options(on: bool) -> void:
	if on:
		_open_tab(Tab.AJUSTES)
	elif options_visible():
		_close_panel()


## Enfoca el primer boton util de la pagina: con mando o teclado se puede
## navegar sin tener que buscarlo con el puntero.
func _focus_first(page: Control) -> void:
	if not page.is_visible_in_tree():
		return
	for n in page.find_children("*", "Button", true, false):
		var b := n as Button
		if b != null and b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus()
			return


## Anillo naranja para el foco: sin el, con mando no se sabe donde esta.
func _apply_focus_theme() -> void:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = ORANGE
	ring.set_border_width_all(2)
	ring.set_corner_radius_all(10)
	ring.expand_margin_left = 2; ring.expand_margin_right = 2
	ring.expand_margin_top = 2; ring.expand_margin_bottom = 2
	ring.anti_aliasing = true
	_focus_ring = ring
	var th := Theme.new()
	th.set_stylebox("focus", "Button", ring if _focus_on else StyleBoxEmpty.new())
	th.default_font = Cfg.fuente("Medium")
	var tip := _margins(_sb(INK, 6), 8, 4)
	th.set_stylebox("panel", "TooltipPanel", tip)
	th.set_color("font_color", "TooltipLabel", WHITE)
	th.set_font_size("font_size", "TooltipLabel", _fs(12))
	theme = th


## El aro solo cuando se navega sin puntero. Con raton, el boton que se
## acaba de pulsar se quedaba con un aro naranja que parecia "elegido".
func _set_focus_visible(on: bool) -> void:
	if on == _focus_on or theme == null:
		return
	_focus_on = on
	theme.set_stylebox("focus", "Button", _focus_ring if on else StyleBoxEmpty.new())
	for k in ["iy", "lefty", "rm", "cb"]:
		if _opt_btns.has(k):
			(_opt_btns[k] as Button).queue_redraw()
	if on and _panel.visible and get_viewport().gui_get_focus_owner() == null:
		_focus_first(_tab_pages[_tab])


## Con la hoja abierta: LB/RB del mando y 1-4 del teclado cambian de pestana.
func _unhandled_input(ev: InputEvent) -> void:
	if not _panel.visible:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = ev.physical_keycode - KEY_1
		if k >= 0 and k < N_TALLER:
			_open_tab(k)
			get_viewport().set_input_as_handled()
			return
	if ev is InputEventJoypadButton and ev.pressed:
		var d := 0
		if ev.button_index == JOY_BUTTON_LEFT_SHOULDER: d = -1
		elif ev.button_index == JOY_BUTTON_RIGHT_SHOULDER: d = 1
		if d != 0:
			_open_tab(wrapi(_tab + d, 0, N_TALLER))
			get_viewport().set_input_as_handled()


## Cambio de modo segun el ultimo aparato. _input va antes que la GUI, asi que
## el mismo toque que despierta el modo dedo ya lo recogen las zonas.
func _input(ev: InputEvent) -> void:
	var want := touch_mode
	if ev is InputEventScreenTouch and ev.pressed:
		want = true
		_set_focus_visible(false)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		want = false
		if ev.is_action("ui_up") or ev.is_action("ui_down") or ev.is_action("ui_left") or ev.is_action("ui_right"):
			_set_focus_visible(true)
	elif ev is InputEventJoypadButton and ev.pressed:
		want = false
		_set_focus_visible(true)
	elif ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.5:
		_set_focus_visible(true)
	elif ev is InputEventMouseButton and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
		want = false
		_set_focus_visible(false)
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION \
			and ev.relative.length_squared() > 16.0:
		want = false
	if want != touch_mode:
		touch_mode = want
		_apply_input_mode()


func _apply_input_mode() -> void:
	var f := Control.MOUSE_FILTER_STOP if touch_mode else Control.MOUSE_FILTER_IGNORE
	_joy_zone.mouse_filter = f
	_look_zone.mouse_filter = f
	if not touch_mode:
		_joy_touch = -1
		_look_touch = -1
		move_vec = Vector2.ZERO
		move_run = false
		_joy_zone.queue_redraw()
	for k in _keycaps:
		if is_instance_valid(k) and not k.has_meta("always"):
			k.visible = not touch_mode
	# En modo dedo las barras y Taller pasan a 48 (con la escala del movil,
	# ~44 pt). El hueco de la tecla Tab dentro del boton solo existe en teclado.
	var bh := _bh()
	_bar_l.custom_minimum_size.y = bh
	_bar_r.custom_minimum_size.y = bh
	_btn_shop.custom_minimum_size = Vector2(0.0 if touch_mode else 128.0, bh)
	_btn_shop.alignment = HORIZONTAL_ALIGNMENT_CENTER if touch_mode else HORIZONTAL_ALIGNMENT_LEFT
	_left_col.offset_top = bh + HUECO
	# Al pasar a dedo sobra el tercer aviso, y los que quedan se estrechan.
	while _feed_items.size() > _feed_max():
		var old: Array = _feed_items.pop_front()
		(old[0] as Node).queue_free()
	for it: Array in _feed_items:
		var fl := (it[0] as Control).get_child(0) as Label
		fl.custom_minimum_size.x = clampf(_ancho_texto(fl, it[2]) + 2.0, 40.0, 340.0 if touch_mode else 380.0)
	for e: Array in _tsz:
		if is_instance_valid(e[0]):
			(e[0] as Control).custom_minimum_size = e[2] if touch_mode else e[1]
	_refresh_controls_help()
	_fit()


## Alto de barras y pildoras: 40 con raton, 48 con el dedo.
func _bh() -> float:
	return 48.0 if touch_mode else BARRA_H


## Avisos a la vista: en el movil la columna tapa mas campo.
func _feed_max() -> int:
	return 2 if touch_mode else 3


## Registra un control que crece en modo dedo (objetivos de 48 px).
func _tsize(c: Control, raton: Vector2, dedo: Vector2) -> void:
	_tsz.append([c, raton, dedo])
	c.custom_minimum_size = dedo if touch_mode else raton


## Cartel "haz clic para jugar": solo en modo raton, con el puntero suelto y
## nada abierto. Sin el, tras un Alt+Tab el jugador no sabe por que no mira.
func set_click_hint(on: bool) -> void:
	if _click_hint == null:
		if not on:
			return
		_click_hint = PanelContainer.new()
		_click_hint.name = "ClicParaJugar"
		var cs := _piece(14, 0)
		_click_hint.add_theme_stylebox_override("panel", cs)
		_click_hint.custom_minimum_size = Vector2(0, BARRA_H)
		_click_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := _hbox(8)
		_click_hint.add_child(h)
		h.add_child(_ic("raton", 18, ORANGE))
		h.add_child(_lbl("Haz clic para jugar", 14, INK, "Bold"))
		h.add_child(_vsep(16))
		var kc := _keycap("Esc")
		kc.set_meta("always", true)
		kc.visible = true
		h.add_child(kc)
		h.add_child(_lbl("menú", 13, INK_2, "Medium"))
		add_child(_click_hint)
		_click_hint.anchor_left = 0.5; _click_hint.anchor_right = 0.5
		_click_hint.anchor_top = 0.5; _click_hint.anchor_bottom = 0.5
		_click_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_click_hint.offset_top = 40.0
		_click_hint.offset_bottom = 40.0 + BARRA_H
	_click_hint.visible = on


## Reacciona a un cambio de ajustes: zurdo y daltonicos.
func _on_settings() -> void:
	_refresh_options()
	_fit()
	apply_handed()
	update_seeds(Seeds.total(), Seeds.distintas(), Seeds.found)


## Coloca zonas tactiles y racimo del pulgar segun diestro/zurdo.
func apply_handed() -> void:
	var L := Settings.lefty
	_joy_zone.anchor_left = 0.54 if L else 0.0
	_joy_zone.anchor_right = 1.0 if L else 0.46
	_look_zone.anchor_left = 0.0 if L else 0.46
	_look_zone.anchor_right = 0.46 if L else 1.0
	var ins := ANILLO + 4.0
	_anclar(_btn_harvest, ins, ins, DISCO, DISCO, L)
	_anclar(_btn_salto, ins + 18.0, ins + DISCO + 14.0, 80.0, 80.0, L)
	_anclar(_btn_subir, ins + 18.0, ins + DISCO + 14.0 + 92.0, 80.0, 80.0, L)
	# Arriba tambien en espejo: la cuenta y Taller van del lado del disco (el
	# pulgar que no conduce); el trabajo y los avisos, al otro.
	var bh := _bh()
	_corner(_bar_l, L, 0.0, bh)
	_corner(_top_r, not L, 0.0, bh)
	_place(_left_col, 1.0 if L else 0.0, 0.0, Vector2(-440.0 if L else 0.0, bh + HUECO), Vector2(440, 10))
	_place(_fps, 0.0 if L else 1.0, 0.0, Vector2(0.0 if L else -240.0, bh + 4.0), Vector2(240, 16))
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if L else HORIZONTAL_ALIGNMENT_RIGHT
	var lado := Control.SIZE_SHRINK_END if L else Control.SIZE_SHRINK_BEGIN
	_heat_chip.size_flags_horizontal = lado
	for it: Array in _feed_items:
		(it[0] as Control).size_flags_horizontal = lado
	if _panel.visible:
		_fit_panel()
	# La tecla E encajada en el collar, a las diez y media (a la una y media
	# si es zurdo): del lado que mira al centro de la pantalla.
	var ks := _kc_e.get_combined_minimum_size()
	var dir := Vector2(0.7071 if L else -0.7071, -0.7071)
	_kc_e.position = Vector2(DISCO, DISCO) * 0.5 + dir * (DISCO * 0.5 + ANILLO * 0.5) - ks * 0.5
	# Vaciar y la pista, centrados sobre el disco, por encima del anillo. El
	# ancho es el que deja el centro de la pildora sobre el del disco sin
	# salirse del area segura.
	var sobre := ins + DISCO + ANILLO + 12.0
	var pw := 2.0 * (ins + DISCO * 0.5)
	_anclar(_btn_dump, 0.0, sobre, pw, _bh(), L)
	_anclar(_hint, ins, sobre, 380.0, _bh(), L)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if L else HORIZONTAL_ALIGNMENT_RIGHT


## Pieza pegada arriba a un lado; crece hacia dentro de la pantalla.
func _corner(c: Control, derecha: bool, y: float, h: float) -> void:
	_place(c, 1.0 if derecha else 0.0, 0.0, Vector2(-10.0 if derecha else 0.0, y), Vector2(10, h))
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if derecha else Control.GROW_DIRECTION_END


## Pieza en la esquina inferior; ins_x e ins_y son los huecos hasta el borde.
## Zurdo = espejo en horizontal, misma reticula.
func _anclar(c: Control, ins_x: float, ins_y: float, w: float, h: float, zurdo: bool) -> void:
	var x := ins_x if zurdo else -ins_x - w
	_place(c, 0.0 if zurdo else 1.0, 1.0, Vector2(x, -ins_y - h), Vector2(w, h))


# --------------------------------------------- registro de operaciones ---

## Los avisos se apilan bajo la barra de trabajo: el mas nuevo abajo, como un
## registro. Tres a la vista como mucho; el mas viejo se va al llegar otro.
func toast(msg: String, secs := 3.4) -> void:
	var dur := maxf(secs, 1.6 + msg.length() * 0.05)
	if not _feed_items.is_empty() and _feed_items[-1][2] == msg:
		_feed_items[-1][1] = dur
		return
	# Solo el ultimo lleva el filete naranja; los anteriores pasan a gris.
	for it: Array in _feed_items:
		((it[0] as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).border_color = HAIR
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _feed_style())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_END if Settings.lefty else Control.SIZE_SHRINK_BEGIN
	var l := _lbl(msg, 14, INK, "Medium")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tope := 340.0 if touch_mode else 380.0   # en el movil, dos lineas
	l.custom_minimum_size = Vector2(clampf(_ancho_texto(l, msg) + 2.0, 40.0, tope), 0)
	p.add_child(l)
	_feed.add_child(p)
	_feed_items.append([p, dur, msg])
	while _feed_items.size() > _feed_max():
		var old: Array = _feed_items.pop_front()
		(old[0] as Node).queue_free()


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


# ---------------------------------------------------------------- por cuadro ---

func consume_look() -> Vector2:
	var d := look_delta
	look_delta = Vector2.ZERO
	return d


func flash_reticle() -> void:
	_ret_hot = 1.0


## Texto del boton de maquinas («Subir», «Bajar»); vacio lo esconde.
func set_subir(texto: String) -> void:
	_subir_on = texto != ""
	if _subir_on:
		_btn_subir.text = texto
	_btn_subir.visible = _subir_on and not _panel.visible
	# Al volante no se recoge a mano: el disco sobra.
	_btn_harvest.visible = texto != "Bajar" and not _panel.visible


func set_can_dump(on: bool, _has_deposit: bool, load_n: int) -> void:
	if on == _near_barn and load_n == _load_now:
		return
	_near_barn = on
	_load_now = load_n
	_refresh_context()


func update_sector(name_: String, harvested: int, total: int, next_name := "") -> void:
	_sector_name.text = name_
	_sector_frac = clampf(float(harvested) / maxf(total, 1), 0.0, 1.0)
	_sector_meter.queue_redraw()
	_sector_count.text = "%d/%d" % [harvested, total]
	_sector_next.visible = next_name != ""
	_sector_next.text = "→ " + next_name


func update_field(pct: float) -> void:
	_field_pct.text = "%.1f %%" % pct


## Tirada pendiente: el boton de la ruleta se pone naranja.
func set_ruleta(disponible: bool) -> void:
	_ruleta_on = disponible
	_style_btn(_btn_ruleta, "primary" if disponible else "secondary")
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := _btn_ruleta.get_theme_stylebox(st) as StyleBoxFlat
		s.set_corner_radius_all(RADIO)
		s.shadow_color = SHADOW; s.shadow_size = 8; s.shadow_offset = Vector2(0, 2)
	_btn_ruleta.icon = Icons.get_icon("ruleta", 18, WHITE if disponible else INK)
	_btn_ruleta.text = "¡Ruleta!" if disponible else "Ruleta"


## Combo de recogida. n = 0 lo esconde. Cada salto lo hace latir.
const COMBO_COLS := [Color(1.0, 0.92, 0.55), Color(1.0, 0.70, 0.25), Color(1.0, 0.42, 0.30), Color(0.95, 0.40, 0.85), Color(0.45, 0.85, 1.0)]

func update_combo(n: int, bono := 0) -> void:
	if n <= 1:
		_combo_lbl.visible = false
		_combo_n = 0
		return
	var tier := mini(n / 25, COMBO_COLS.size() - 1)
	_combo_lbl.add_theme_color_override("font_color", COMBO_COLS[tier])
	_combo_lbl.text = "COMBO x%d" % n if bono <= 0 else "COMBO x%d  +%d" % [n, bono]
	_combo_lbl.visible = true
	if n / 5 != _combo_n / 5 or bono > 0:
		if _combo_tw:
			_combo_tw.kill()
		_combo_lbl.scale = Vector2.ONE * (1.35 if bono > 0 else 1.15)
		_combo_tw = create_tween()
		_combo_tw.tween_property(_combo_lbl, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_combo_n = n


func update_boost(secs: float) -> void:
	_boost_chip.visible = secs > 0.0
	if secs > 0.0:
		_boost_lbl.text = "Monedas x2 · %d:%02d" % [int(secs) / 60, int(secs) % 60]


func update_heat(level: int) -> void:
	_heat_chip.visible = level > 0
	_heat_lbl.text = "Vigilancia del vecino %d/%d" % [level, HEAT_MAX]
	var col := RED if level >= 3 else ORANGE_DK
	_heat_lbl.add_theme_color_override("font_color", col)
	(_heat_chip.get_theme_stylebox("panel") as StyleBoxFlat).border_color = col


func update_money(m: int) -> void:
	_money_v = m
	_money.text = Cfg.fmt_num(m)
	_shop_coins.text = Cfg.fmt_num(m)
	if _panel.visible:
		if _tab == Tab.HERRAMIENTAS:
			_refresh_tools()
		elif _tab == Tab.MEJORAS:
			_refresh_upgrades()


func update_load(now: int, cap: int) -> void:
	_load_now = now
	_load_cap = maxi(cap, 1)
	_load_txt.text = "%d/%d" % [now, cap]
	_gauge.queue_redraw()
	_refresh_context()


func update_tool(nm: String) -> void:
	for i in Cfg.TOOLS.size():
		if Cfg.TOOLS[i]["name"] == nm:
			_level_v = i
			_tool_glyph.texture = Icons.get_icon(TOOL_ICONS[i], 40, WHITE)
			_btn_harvest.tooltip_text = nm
			break


func _process(dt: float) -> void:
	if _prev_pj and _panel.visible and _tab == Tab.CONEJO:
		_prev_pj.rotation.y += dt * 0.55
		_prev_pj.call("animar", dt, 0.0, false, true, 0.0)
	_ret_hot = move_toward(_ret_hot, 0.0, dt * 3.4)
	_reticle.queue_redraw()
	# Registro: cada aviso se apaga en sus ultimas 0,4 s y luego se retira.
	for k in range(_feed_items.size() - 1, -1, -1):
		var it: Array = _feed_items[k]
		it[1] = float(it[1]) - dt
		var p := it[0] as Control
		p.modulate.a = clampf(float(it[1]) / 0.4, 0.0, 1.0)
		if float(it[1]) <= 0.0:
			p.queue_free()
			_feed_items.remove_at(k)
	_fps_t -= dt
	if _fps_t <= 0.0:
		_fps_t = 0.25
		if _fps.visible:
			_fps.text = "%d fps · %s" % [int(round(Quality.fps_smooth)), Quality.tier_name()]
