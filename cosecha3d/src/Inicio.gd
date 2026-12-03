extends Node
## Arranque del juego: splash, titulo y carga, en el mismo lenguaje visual del
## HUD (plastico claro, naranja de acento, iconos por codigo). Todo se construye
## aqui, como el resto del proyecto: ni escenas de interfaz ni imagenes.
##
## La partida se monta por fases (ver Main.desde_inicio): entre una y otra se
## dibuja un fotograma, asi la barra de carga avanza de verdad en vez de
## congelarse mientras el movil trabaja.
##
## `--probe`, `--shots` y `--directo` se saltan todo esto y abren Main de corrido.

const SolS := preload("res://src/Sol.gd")
const MAIN_ESCENA := "res://scenes/Main.tscn"

## Paleta del HUD (copia de Hud.gd: para pintar un splash no hace falta compilar
## el HUD entero).
const SURF := Color(0.972, 0.974, 0.977)
const SURF_2 := Color(0.925, 0.932, 0.940)
const HAIR := Color(0.835, 0.851, 0.867)
const INK := Color(0.106, 0.122, 0.141)
const INK_2 := Color(0.353, 0.388, 0.427)
const ORANGE := Color(0.933, 0.388, 0.071)
const ORANGE_HI := Color(1.0, 0.545, 0.208)
const ORANGE_DK := Color(0.808, 0.345, 0.047)
const RED := Color(0.851, 0.259, 0.212)
const FONDO := Color(0.07, 0.09, 0.08)   ## el mismo de boot_splash: sin parpadeo al arrancar

## Orden de las fases de Main._ready y lo que se le cuenta al jugador de cada una.
const FASES := ["entorno", "suelo", "decorado", "campo", "jugador y granja",
	"cono, aire y ambiente", "animales", "paisaje", "parcela del vecino",
	"interfaz y guardado"]
const FASES_TXT := {
	"entorno": "Cielo y luz",
	"suelo": "Preparando el suelo",
	"decorado": "Levantando la valla y el granero",
	"campo": "Sembrando el campo",
	"jugador y granja": "Despertando al granjero",
	"cono, aire y ambiente": "Afinando las herramientas",
	"animales": "Soltando a los animales",
	"paisaje": "Pintando el paisaje",
	"parcela del vecino": "Saludando al vecino",
	"interfaz y guardado": "Abriendo el cuaderno",
}
const CONSEJOS := [
	"Mantén pulsado recoger y barre el campo: la herramienta aspira las zanahorias en cono.",
	"Cuando la carga se llena, vuelve al granero y vacíala.",
	"En el Taller mejoras velocidad, capacidad y alcance de cada herramienta.",
	"Cada día tienes una tirada en la ruleta; la racha suma premios.",
	"La planta de procesado aparta las piezas malas al entregar la cosecha.",
	"Completar sectores da monedas para seguir mejorando.",
	"Súbete a la máquina para cosechar más deprisa: avanza y vacía junto al granero.",
]

var _raiz: Control
var _escena: Escena
var _splash: Control
var _titulo: Control
var _carga: Control
var _ajustes: Control
var _barra: ProgressBar
var _txt_fase: Label
var _txt_pct: Label
var _txt_consejo: Label
var _spinner: TextureRect
var _btn_nueva: Button
var _botones: Array[Button] = []
var _confirmar_t := 0.0
var _t := 0.0
var _en_splash := true
var _cargando := false
var _consejo_i := 0
var _consejo_t := 0.0
var _auto_prev := true


func _ready() -> void:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if "--probe" in args or "--shots" in args or "--directo" in args:
		get_tree().change_scene_to_file.call_deferred(MAIN_ESCENA)
		return

	var capa := CanvasLayer.new()
	capa.name = "Inicio"
	add_child(capa)
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(_raiz)

	var base := ColorRect.new()
	base.color = FONDO
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(base)

	_escena = Escena.new()
	_escena.set_anchors_preset(Control.PRESET_FULL_RECT)
	_escena.mover = not Settings.reduce_motion
	_escena.modulate.a = 0.0
	_raiz.add_child(_escena)

	_construir_splash()
	_construir_titulo()
	_construir_carga()
	_construir_ajustes()
	_titulo.visible = false
	_carga.visible = false
	_empezar_splash()


func _process(dt: float) -> void:
	_t += dt
	if _confirmar_t > 0.0:
		_confirmar_t -= dt
		if _confirmar_t <= 0.0:
			_restaurar_nueva()
	if _carga != null and _carga.visible:
		_txt_pct.text = "%d %%" % roundi(_barra.value)
		if not Settings.reduce_motion:
			_spinner.rotation = _t * TAU / 2.4
		_consejo_t += dt
		if _consejo_t > 4.2:
			_consejo_t = 0.0
			_consejo_i = (_consejo_i + 1) % CONSEJOS.size()
			_cambiar_consejo()


func _unhandled_input(ev: InputEvent) -> void:
	if _en_splash and ((ev is InputEventScreenTouch and ev.pressed)
			or (ev is InputEventMouseButton and ev.pressed)
			or (ev is InputEventKey and ev.pressed)):
		get_viewport().set_input_as_handled()
		_a_titulo()
	elif ev.is_action_pressed("ui_cancel") and _ajustes != null and _ajustes.visible:
		get_viewport().set_input_as_handled()
		_cerrar_ajustes()


# ------------------------------------------------------------------ piezas ---

## Pieza naranja redondeada con un glifo dentro: la marca del juego.
func _insignia(lado: int, glifo_px: int, radio := 22) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiSkin.box(ORANGE, radio, ORANGE_DK)
	sb.set_content_margin_all(0)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(lado, lado)
	p.pivot_offset = Vector2(lado, lado) * 0.5
	var ic := TextureRect.new()
	ic.texture = Icons.get_icon("carrot", glifo_px, Color.WHITE)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	p.add_child(ic)
	return p


func _etiqueta(txt: String, peso: String, tam: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", Cfg.fuente(peso))
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", col)
	return l


func _tarjeta() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiSkin.box(SURF, 26, HAIR)
	sb.shadow_size = 18
	sb.shadow_color = Color(0.05, 0.07, 0.10, 0.22)
	sb.shadow_offset = Vector2(0, 6)
	sb.set_content_margin_all(30)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _boton(txt: String, glifo: String, primario: bool) -> Button:
	var b := Button.new()
	b.text = txt
	var tinta := Color.WHITE if primario else INK
	b.icon = Icons.get_icon(glifo, 26, tinta)
	b.custom_minimum_size = Vector2(340, 62)
	b.add_theme_font_override("font", Cfg.fuente("Bold"))
	b.add_theme_font_size_override("font_size", 21)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, tinta)
	if primario:
		b.add_theme_stylebox_override("normal", _caja(ORANGE, ORANGE_DK))
		b.add_theme_stylebox_override("hover", _caja(ORANGE_HI, ORANGE_DK))
		b.add_theme_stylebox_override("pressed", _caja(ORANGE_DK, ORANGE_DK, false))
	else:
		b.add_theme_stylebox_override("normal", _caja(SURF, HAIR))
		b.add_theme_stylebox_override("hover", _caja(SURF_2, HAIR))
		b.add_theme_stylebox_override("pressed", _caja(HAIR, HAIR, false))
	var foco := StyleBoxFlat.new()
	foco.bg_color = Color(0, 0, 0, 0)
	foco.set_border_width_all(3)
	foco.border_color = ORANGE_HI
	foco.set_corner_radius_all(16)
	b.add_theme_stylebox_override("focus", foco)
	return b


func _caja(bg: Color, borde: Color, elevada := true) -> StyleBoxFlat:
	var sb := UiSkin.box(bg, 16, borde, elevada)
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


## Boton de un grupo de opciones (Ajustes): crema claro, naranja el elegido.
func _estilo_seg(b: Button) -> void:
	b.add_theme_font_override("font", Cfg.fuente("Bold"))
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _caja_seg(SURF_2, HAIR))
	b.add_theme_stylebox_override("hover", _caja_seg(HAIR, HAIR))
	b.add_theme_stylebox_override("pressed", _caja_seg(ORANGE, ORANGE_DK))
	b.add_theme_stylebox_override("hover_pressed", _caja_seg(ORANGE_HI, ORANGE_DK))
	var foco := StyleBoxFlat.new()
	foco.bg_color = Color(0, 0, 0, 0)
	foco.set_border_width_all(3)
	foco.border_color = ORANGE_HI
	foco.set_corner_radius_all(12)
	b.add_theme_stylebox_override("focus", foco)


func _caja_seg(bg: Color, borde: Color) -> StyleBoxFlat:
	var sb := UiSkin.box(bg, 12, borde, false)
	sb.set_border_width_all(1)
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


# ------------------------------------------------------------------ splash ---

func _construir_splash() -> void:
	_splash = Control.new()
	_splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(_splash)
	var cen := CenterContainer.new()
	cen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash.add_child(cen)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	cen.add_child(col)

	var ins := _insignia(124, 80, 30)
	ins.name = "Insignia"
	ins.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(ins)
	var tit := _etiqueta("COSECHA 3D", "Black", 58, Color.WHITE)
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tit)
	var sub := _etiqueta("DEPARTAMENTO DE SUPERFICIE AGRÍCOLA", "Bold", 15,
		Color(1, 1, 1, 0.55))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)


func _empezar_splash() -> void:
	_splash.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_splash, "modulate:a", 1.0, 0.45)
	tw.tween_interval(0.95)
	tw.tween_callback(_a_titulo)
	if not Settings.reduce_motion:
		var ins: Control = _splash.find_child("Insignia", true, false)
		ins.scale = Vector2(0.72, 0.72)
		var tp := create_tween()
		tp.tween_property(ins, "scale", Vector2.ONE, 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _a_titulo() -> void:
	if not _en_splash:
		return
	_en_splash = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_splash, "modulate:a", 0.0, 0.35)
	tw.tween_property(_escena, "modulate:a", 1.0, 0.7)
	await tw.finished
	_splash.visible = false
	_titulo.visible = true
	_titulo.modulate.a = 0.0
	var ta := create_tween()
	ta.tween_property(_titulo, "modulate:a", 1.0, 0.4)
	var i := 0
	for b in _botones:
		b.modulate.a = 0.0
		var tb := create_tween()
		tb.tween_interval(0.12 + 0.07 * i)
		tb.tween_property(b, "modulate:a", 1.0, 0.3)
		i += 1
	if not DisplayServer.is_touchscreen_available() and not _botones.is_empty():
		_botones[0].grab_focus()


# ------------------------------------------------------------------ titulo ---

func _construir_titulo() -> void:
	_titulo = Control.new()
	_titulo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(_titulo)

	var marco := MarginContainer.new()
	marco.set_anchors_preset(Control.PRESET_FULL_RECT)
	marco.add_theme_constant_override("margin_left", 64)
	marco.add_theme_constant_override("margin_right", 64)
	marco.add_theme_constant_override("margin_top", 32)
	marco.add_theme_constant_override("margin_bottom", 32)
	_titulo.add_child(marco)

	var tarjeta := _tarjeta()
	tarjeta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tarjeta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marco.add_child(tarjeta)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	tarjeta.add_child(col)

	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 16)
	col.add_child(cab)
	cab.add_child(_insignia(78, 50, 20))
	var tb := VBoxContainer.new()
	tb.add_theme_constant_override("separation", 0)
	tb.alignment = BoxContainer.ALIGNMENT_CENTER
	cab.add_child(tb)
	tb.add_child(_etiqueta("DEPARTAMENTO DE SUPERFICIE AGRÍCOLA", "Bold", 11, ORANGE_DK))
	tb.add_child(_etiqueta("COSECHA 3D", "Black", 44, INK))

	var lema := _etiqueta("Recolección de zanahorias por sectores", "Regular", 16, INK_2)
	lema.add_theme_constant_override("line_spacing", 2)
	col.add_child(lema)
	var sep := ColorRect.new()
	sep.color = HAIR
	sep.custom_minimum_size = Vector2(0, 1)
	col.add_child(sep)

	var hay := SaveGame.exists()
	if hay:
		var bc := _boton("CONTINUAR", "arrow", true)
		bc.pressed.connect(_on_jugar)
		col.add_child(bc)
		_botones.append(bc)
		_btn_nueva = _boton("NUEVA PARTIDA", "brote", false)
		_btn_nueva.pressed.connect(_on_nueva)
		col.add_child(_btn_nueva)
		_botones.append(_btn_nueva)
	else:
		var bj := _boton("JUGAR", "arrow", true)
		bj.pressed.connect(_on_jugar)
		col.add_child(bj)
		_botones.append(bj)
	var ba := _boton("AJUSTES", "cog", false)
	ba.pressed.connect(_abrir_ajustes)
	col.add_child(ba)
	_botones.append(ba)
	if OS.has_feature("pc"):
		var bs := _boton("SALIR", "equis", false)
		bs.pressed.connect(func() -> void:
			Sfx.click()
			get_tree().quit())
		col.add_child(bs)
		_botones.append(bs)

	var ver := _etiqueta("v%s" % str(ProjectSettings.get_setting("application/config/version", "")),
		"Bold", 14, Color.WHITE)
	ver.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	ver.add_theme_constant_override("shadow_offset_y", 1)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_titulo.add_child(ver)


func _on_jugar() -> void:
	if _cargando:
		return
	Sfx.click()
	_iniciar()


## Empezar de cero borra la partida: pide una segunda pulsacion en 3,5 s.
func _on_nueva() -> void:
	if _cargando:
		return
	Sfx.click()
	if _confirmar_t > 0.0:
		SaveGame.wipe()
		_iniciar()
		return
	_confirmar_t = 3.5
	_btn_nueva.text = "¿BORRAR Y EMPEZAR? PULSA OTRA VEZ"
	_btn_nueva.icon = Icons.get_icon("equis", 26, Color.WHITE)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_btn_nueva.add_theme_color_override(c, Color.WHITE)
	_btn_nueva.add_theme_stylebox_override("normal", _caja(RED, RED))
	_btn_nueva.add_theme_stylebox_override("hover", _caja(RED.lightened(0.1), RED))
	_btn_nueva.add_theme_stylebox_override("pressed", _caja(RED.darkened(0.15), RED, false))


func _restaurar_nueva() -> void:
	_btn_nueva.text = "NUEVA PARTIDA"
	_btn_nueva.icon = Icons.get_icon("brote", 26, INK)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_btn_nueva.add_theme_color_override(c, INK)
	_btn_nueva.add_theme_stylebox_override("normal", _caja(SURF, HAIR))
	_btn_nueva.add_theme_stylebox_override("hover", _caja(SURF_2, HAIR))
	_btn_nueva.add_theme_stylebox_override("pressed", _caja(HAIR, HAIR, false))


# ----------------------------------------------------------------- ajustes ---

func _construir_ajustes() -> void:
	_ajustes = Control.new()
	_ajustes.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ajustes.visible = false
	_raiz.add_child(_ajustes)

	var velo := ColorRect.new()
	velo.color = Color(0.05, 0.07, 0.10, 0.5)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_cerrar_ajustes())
	_ajustes.add_child(velo)

	var cen := CenterContainer.new()
	cen.set_anchors_preset(Control.PRESET_FULL_RECT)
	cen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ajustes.add_child(cen)
	var panel := _tarjeta()
	cen.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	var ic := TextureRect.new()
	ic.texture = Icons.get_icon("cog", 30, INK)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	cab.add_child(ic)
	cab.add_child(_etiqueta("Ajustes", "Black", 30, INK))
	col.add_child(cab)

	col.add_child(_fila_seg("Música", ["Silencio", "Baja", "Normal", "Alta"], Settings.musica,
		func(i: int) -> void:
			Settings.musica = i
			Settings.save_s()))
	col.add_child(_fila_seg("Efectos", ["Silencio", "Baja", "Normal", "Alta"], Settings.efectos,
		func(i: int) -> void:
			Settings.efectos = i
			Settings.save_s()))
	col.add_child(_fila_seg("Reducir movimiento", ["No", "Sí"], int(Settings.reduce_motion),
		func(i: int) -> void:
			Settings.reduce_motion = i == 1
			_escena.mover = i == 0
			Settings.save_s()))
	col.add_child(_fila_seg("Controles para zurdos", ["No", "Sí"], int(Settings.lefty),
		func(i: int) -> void:
			Settings.lefty = i == 1
			Settings.save_s()))
	col.add_child(_fila_seg("Paleta para daltonismo", ["No", "Sí"], int(Settings.colorblind),
		func(i: int) -> void:
			Settings.colorblind = i == 1
			Settings.save_s()))

	var ok := _boton("LISTO", "check", true)
	ok.pressed.connect(_cerrar_ajustes)
	col.add_child(ok)


func _fila_seg(titulo: String, opciones: Array, actual: int, cb: Callable) -> Control:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var lb := _etiqueta(titulo, "Medium", 18, INK)
	lb.custom_minimum_size.x = 230
	lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(lb)
	var grupo := ButtonGroup.new()
	for i in opciones.size():
		var b := Button.new()
		b.text = opciones[i]
		b.toggle_mode = true
		b.button_group = grupo
		b.button_pressed = i == actual
		b.custom_minimum_size = Vector2(96 if opciones.size() > 2 else 64, 44)
		_estilo_seg(b)
		b.pressed.connect(func() -> void:
			Sfx.click()
			cb.call(i))
		fila.add_child(b)
	return fila


func _abrir_ajustes() -> void:
	if _cargando:
		return
	Sfx.click()
	_ajustes.modulate.a = 0.0
	_ajustes.visible = true
	create_tween().tween_property(_ajustes, "modulate:a", 1.0, 0.18)


func _cerrar_ajustes() -> void:
	_ajustes.visible = false


# ------------------------------------------------------------------- carga ---

func _construir_carga() -> void:
	_carga = Control.new()
	_carga.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(_carga)
	var cen := CenterContainer.new()
	cen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_carga.add_child(cen)
	var tarjeta := _tarjeta()
	tarjeta.custom_minimum_size = Vector2(560, 0)
	cen.add_child(tarjeta)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	tarjeta.add_child(col)

	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 14)
	col.add_child(cab)
	_spinner = TextureRect.new()
	_spinner.texture = Icons.get_icon("carrot", 40, ORANGE)
	_spinner.custom_minimum_size = Vector2(44, 44)
	_spinner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spinner.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_spinner.pivot_offset = Vector2(22, 22)
	cab.add_child(_spinner)
	var tt := _etiqueta("Preparando la finca", "Bold", 26, INK)
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cab.add_child(tt)
	_txt_pct = _etiqueta("0 %", "Bold", 22, ORANGE_DK)
	_txt_pct.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cab.add_child(_txt_pct)

	_barra = ProgressBar.new()
	_barra.min_value = 0.0
	_barra.max_value = 100.0
	_barra.show_percentage = false
	_barra.custom_minimum_size = Vector2(0, 16)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = SURF_2
	fondo.border_color = HAIR
	fondo.set_border_width_all(1)
	fondo.set_corner_radius_all(8)
	var relleno := StyleBoxFlat.new()
	relleno.bg_color = ORANGE
	relleno.set_corner_radius_all(8)
	relleno.anti_aliasing = true
	_barra.add_theme_stylebox_override("background", fondo)
	_barra.add_theme_stylebox_override("fill", relleno)
	col.add_child(_barra)

	_txt_fase = _etiqueta("", "Medium", 16, INK_2)
	col.add_child(_txt_fase)
	var sep := ColorRect.new()
	sep.color = HAIR
	sep.custom_minimum_size = Vector2(0, 1)
	col.add_child(sep)
	_txt_consejo = _etiqueta("", "Regular", 15, INK_2)
	_txt_consejo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_txt_consejo.custom_minimum_size = Vector2(500, 44)
	col.add_child(_txt_consejo)
	_cambiar_consejo()


func _cambiar_consejo() -> void:
	_txt_consejo.text = "Consejo · " + CONSEJOS[_consejo_i]


func _fijar_progreso(pct: float, texto: String) -> void:
	create_tween().tween_property(_barra, "value", pct, 0.22)
	_txt_fase.text = texto


## Del titulo a la carga, y de ahi a montar la partida.
func _iniciar() -> void:
	_cargando = true
	_cerrar_ajustes()
	_consejo_i = randi() % CONSEJOS.size()
	_cambiar_consejo()
	_barra.value = 0.0
	_txt_fase.text = FASES_TXT[FASES[0]]
	_carga.modulate.a = 0.0
	_carga.visible = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_titulo, "modulate:a", 0.0, 0.25)
	tw.tween_property(_carga, "modulate:a", 1.0, 0.25)
	await tw.finished
	_titulo.visible = false
	# Dos fotogramas con la tarjeta ya pintada antes de que Main se ponga a trabajar.
	await get_tree().process_frame
	await get_tree().process_frame

	var main: Node = (load(MAIN_ESCENA) as PackedScene).instantiate()
	main.set("desde_inicio", true)
	main.connect("fase_lista", _on_fase)
	main.connect("construido", _on_construido.bind(main), CONNECT_ONE_SHOT)
	# Sin 3D mientras se monta: no se dibuja un mundo a medias debajo de la
	# tarjeta, y los fotogramas lentos de la carga no los mide el regulador.
	_auto_prev = Quality.auto
	Quality.auto = false
	get_viewport().disable_3d = true
	get_tree().root.add_child(main)


func _on_fase(_nombre: String, hechas: int, total: int) -> void:
	var siguiente := FASES_TXT.get(FASES[mini(hechas, FASES.size() - 1)], "") as String
	if hechas >= total:
		siguiente = "Últimos retoques"
	_fijar_progreso(minf(float(hechas) / float(total) * 100.0, 96.0), siguiente)


func _on_construido(main: Node) -> void:
	get_viewport().disable_3d = false
	Quality.reiniciar_ventana()
	Quality.auto = _auto_prev
	get_tree().current_scene = main
	_fijar_progreso(100.0, "¡Listo!")
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(_raiz, "modulate:a", 0.0, 0.5)
	await tw.finished
	queue_free()


# ------------------------------------------------------------------ fondo ---

## El campo de la portada: cielo con la paleta del juego, nubes, lomas y surcos
## en perspectiva con matas que avanzan, como si fueras en la maquina. Se dibuja
## entero con primitivas: cero imagenes.
class Escena extends Control:
	const SolS := preload("res://src/Sol.gd")
	const HORA := 10.5
	var t := 0.0
	var mover := true
	var _nubes: Array[Vector3] = []
	var _matas: Array[Vector3] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for i in 7:
			_nubes.append(Vector3(r.randf(), r.randf_range(0.05, 0.30), r.randf_range(0.7, 1.4)))
		for i in 150:
			_matas.append(Vector3(r.randi_range(-8, 8), r.randf_range(0.04, 1.0), r.randf()))

	func _process(dt: float) -> void:
		if mover and is_visible_in_tree():
			t += dt
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var hor := h * 0.58
		var cima := SolS.color_cielo_alto(HORA)
		var bajo := SolS.color_cielo_horizonte(HORA)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0),
			Vector2(w, hor + 2), Vector2(0, hor + 2)]),
			PackedColorArray([cima, cima, bajo, bajo]))

		var sol := Vector2(w * 0.80, hor * 0.40)
		for i in 14:
			draw_circle(sol, 180.0 - i * 11.0, Color(1.0, 0.95, 0.80, 0.03))
		draw_circle(sol, 36.0, Color(1.0, 0.97, 0.88, 0.95))

		for n in _nubes:
			var ancho := w * 1.4
			var x := fposmod(n.x * ancho + t * (7.0 + 9.0 * n.z), ancho) - w * 0.2
			var y := n.y * hor
			var s := 36.0 * n.z
			var blanco := Color(1, 1, 1, 0.9)
			draw_circle(Vector2(x, y), s, blanco)
			draw_circle(Vector2(x + s * 0.95, y - s * 0.32), s * 0.82, blanco)
			draw_circle(Vector2(x - s * 1.0, y + s * 0.12), s * 0.7, blanco)
			draw_circle(Vector2(x + s * 1.8, y + s * 0.16), s * 0.62, blanco)
			for j in 6:
				draw_circle(Vector2(x - s * 1.0 + j * s * 0.56, y + s * 0.42), s * 0.52, blanco)

		_lomas(w, hor, 30.0, 0.0040, 1.0, 22.0, Color(0.62, 0.76, 0.74))
		_lomas(w, hor, 12.0, 0.0062, 2.2, 14.0, Color(0.47, 0.66, 0.42))

		var vp := Vector2(w * 0.60, hor - 4.0)
		var verde_a := Color(0.45, 0.65, 0.30)
		var verde_b := Color(0.30, 0.50, 0.20)
		draw_polygon(PackedVector2Array([Vector2(0, hor), Vector2(w, hor),
			Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([verde_a, verde_a, verde_b, verde_b]))

		var sp := w / 5.5
		var tierra := Color(0.50, 0.33, 0.20)
		for k in range(-10, 11):
			draw_polygon(PackedVector2Array([vp,
				Vector2(vp.x + (k - 0.30) * sp, h + 4.0),
				Vector2(vp.x + (k + 0.30) * sp, h + 4.0)]),
				PackedColorArray([tierra, tierra, tierra]))

		var vel := 0.035
		for m in _matas:
			var v := fposmod(m.y + t * vel, 1.0)
			if v < 0.03:
				continue
			var y := vp.y + (h - vp.y) * v
			var x := vp.x + m.x * sp * v
			var sc := 0.10 + v * 1.15
			var bal := sin(t * 1.6 + m.z * TAU) * 0.18 * sc
			var tallo := Color(0.30, 0.62, 0.24).lerp(Color(0.42, 0.74, 0.30), m.z)
			for a in [-0.45, 0.0, 0.45]:
				draw_line(Vector2(x, y), Vector2(x + (a * 9.0 + bal * 9.0) * sc, y - 16.0 * sc),
					tallo, maxf(1.0, 2.2 * sc))
			draw_circle(Vector2(x, y), 2.6 * sc, Color(0.93, 0.45, 0.12))

		var bruma := Color(bajo.r, bajo.g, bajo.b, 0.6)
		var claro := Color(bajo.r, bajo.g, bajo.b, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, hor - 46.0), Vector2(w, hor - 46.0),
			Vector2(w, hor), Vector2(0, hor)]),
			PackedColorArray([claro, claro, bruma, bruma]))
		draw_polygon(PackedVector2Array([Vector2(0, hor), Vector2(w, hor),
			Vector2(w, hor + h * 0.16), Vector2(0, hor + h * 0.16)]),
			PackedColorArray([bruma, bruma, claro, claro]))

	func _lomas(w: float, hor: float, base: float, fr: float, fase: float,
			amp: float, col: Color) -> void:
		var pts := PackedVector2Array()
		var x := 0.0
		while x <= w + 24.0:
			pts.append(Vector2(x, hor - base - amp * sin(x * fr + fase)
				- amp * 0.45 * sin(x * fr * 2.7 + fase * 1.7)))
			x += 24.0
		pts.append(Vector2(w + 24.0, hor + 70.0))
		pts.append(Vector2(0, hor + 70.0))
		draw_colored_polygon(pts, col)
