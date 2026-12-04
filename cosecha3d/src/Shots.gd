extends Node
const SolScript := preload("res://src/Sol.gd")
## Capturas. Se arranca con --shots.
##
## El equivalente de tools/render en el otro proyecto de la casa: el
## compilador no ve que dos radios no encajen, ni que la herramienta tape
## media pantalla. Esto dibuja con el renderer de verdad y deja PNG.

var m: Node3D
var dir_out := "user://shots"


func run(main: Node3D) -> void:
	m = main
	print("  [hud] ventana=%s raiz=%s" % [main.get_viewport().get_visible_rect().size, main.hud.size])
	_go()


func _shot(name_: String, frames := 3) -> void:
	for i in frames:
		await RenderingServer.frame_post_draw
	var img := m.get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [dir_out, name_]
	img.save_png(path)
	print("  [captura] %-26s %dx%d" % [name_, img.get_width(), img.get_height()])


func _aim(pos: Vector3, yaw: float, pitch: float) -> void:
	m.player.position = pos
	m.player.rotation.y = yaw
	m.player._yaw = yaw
	m.player.cam.rotation.x = pitch
	# Player._look reescribe la camara con _pitch en cada fisica: sin esto, la
	# vista alta del campo salia mirando al horizonte.
	m.player._pitch = pitch


## Avanza la simulacion sin esperar cuadros reales: aqui se dibuja por
## software a 18 fps y esperar tiempo real seria eterno.
func _sim(secs: float, holding := false) -> void:
	m.player.holding = holding
	var dt := 1.0 / 60.0
	var n := int(secs / dt)
	for i in n:
		m.player._harvest(dt)
		m.player.tool_view.tick(dt, 0.0, holding, true)
		m.deposit.tick(dt, m.player.position)
		m.farm.tick(dt)
	m.player.holding = holding


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_out))
	print("\n================ COSECHA 3D · capturas ================")
	# Las capturas juzgan el aspecto, no el rendimiento: calidad fija arriba.
	# La hora congelada: si el sol se mueve, dos capturas del mismo sitio salen
	# con luz distinta y no se pueden comparar.
	m.hora_corre = false
	Quality.auto = false
	Quality.set_tier(4)
	var s: int = m.current_sector
	var c := Cfg.sector_center(s)
	if OS.has_environment("SHOTS_BIAS"):
		await _bias(c)
		m.get_tree().quit()
		return
	if OS.has_environment("SHOTS_SESGO"):
		await _sesgo(c)
		m.get_tree().quit()
		return
	if OS.has_environment("SHOTS_SOL"):
		await _sol(c)
		m.get_tree().quit()
		return
	if OS.has_environment("SHOTS_NUEVO"):
		await _nuevas(c)
		m.get_tree().quit()
		return
	if OS.has_environment("SHOTS_CAMPO"):
		await _campo()
		m.get_tree().quit()
		return
	if OS.has_environment("SHOTS_MAQUINAS"):
		await _maquinas(c)
		m.get_tree().quit()
		return

	# 1. Lo primero que ve el jugador: sector asignado, marco ambar, campo.
	_aim(c + Vector3(0, 0, Cfg.SECTOR_SIZE * 0.42), PI, -0.16)
	m.hud.toast("Departamento de Superficie Agricola: sector %s asignado. De momento, a mano. Suerte." % Cfg.sector_name(s), 9.0)
	await _shot("01-inicio")
	# 1b. PC con el raton suelto: el cartel dice como volver a jugar.
	m.hud.set_click_hint(true)
	await _shot("01b-clic-para-jugar")
	m.hud.set_click_hint(false)

	# 2. Recolectando: huella del cono, mira encendida, zanahorias volando.
	_aim(c + Vector3(0, 0, 3.0), PI, -0.44)
	m.player.set_tool(2, false)
	m._rebuild_cone()
	_sim(0.9, true)
	m.hud.flash_reticle()
	m.puff.emitting = true
	m.puff.global_position = m.player.position + Vector3(0, 0.06, -2.4)
	await _shot("02-recolectando")

	# 3. El hueco en la tierra: el progreso se ve sin leer el porcentaje.
	_sim(6.0, true)
	_aim(c + Vector3(0, 0, 1.0), PI, -0.72)
	await _shot("03-huecos")

	# 4. Deposito con la tapa abierta y la pila dentro.
	# Con carga y dentro del radio de vaciado: tiene que aparecer "Vaciar".
	m.player.load_now = 12
	m.player.load_changed.emit(m.player.load_now, m.player.capacity())
	m.farm.add_stock(420)
	m.deposit.receive(320)
	var g: Vector3 = m.deposit.global_position
	_aim(g + Vector3(-2.5, 0, 8.5), -0.22, -0.02)
	_sim(2.5)
	await _shot("04-deposito")
	# 4b. Dentro del granero: monton de recepcion, palots, cerchas y luz.
	m.farm.add_stock(600)
	m.player.load_now = 0
	m.player.load_changed.emit(0, m.player.capacity())
	_aim(g + Vector3(1.2, 0, 1.2), 0.18, -0.16)
	_sim(2.5)
	await _shot("04b-granero-dentro")

	# 5. La tienda abierta, con el dinero suficiente para la siguiente.
	m.money = 2400
	m.money = 900
	Progreso.set_branch(m.player.tool_level, 1)
	Progreso.unlock_skin(1)
	m.hud.set_shop(true, m.money, m.player.tool_level)
	m.hud.update_money(m.money)
	await _shot("05-tienda")
	m.hud._open_tab(1)
	await _shot("05b-mejoras")
	m.hud.set_shop(false, m.money, m.player.tool_level)

	# 5b. El semillero con variedades encontradas.
	Seeds.drop(240)
	m.hud.update_seeds(Seeds.total(), Seeds.distintas(), Seeds.found)
	m.hud.set_seeds(true)
	await _shot("09-semillero")
	m.hud.set_seeds(false)

	# 5c. Ajustes y modo zurdo.
	m.hud.set_options(true)
	await _shot("10-ajustes")
	m.hud.set_options(false)
	Settings.lefty = true
	m.hud.apply_handed()
	await _shot("11-zurdo")
	Settings.lefty = false
	m.hud.apply_handed()

	# 5d. Modo dedo en un movil de 6": la interfaz crece hasta medir lo que un
	# pulgar y desaparecen las teclas dibujadas.
	m.hud.touch_mode = true
	m.hud.ui_k_force = 1.45
	m.hud._apply_input_mode()
	await _shot("12-movil")
	m.hud.set_shop(true, m.money, m.player.tool_level)
	await _shot("12b-movil-taller")
	m.hud.set_shop(false, m.money, m.player.tool_level)
	m.hud.set_options(true)
	await _shot("12c-movil-ajustes")
	m.hud.set_options(false)
	m.hud.touch_mode = false
	m.hud.ui_k_force = 0.0
	m.hud._apply_input_mode()

	# 6. Las seis herramientas en la mano, mismo encuadre.
	for lv in Cfg.TOOLS.size():
		m.player.set_tool(lv, false)
		m._rebuild_cone()
		_aim(c + Vector3(0, 0, 2.0), PI, -0.30)
		_sim(0.45, true)
		await _shot("06-herramienta-%d" % lv)

	# 7. Sector completado: marco verde y vecinos abiertos en ambar.
	m.player.set_tool(5, false)
	var f: Field = m.field
	for i in Cfg.CROPS_PER_SECTOR:
		f.reap(s * Cfg.CROPS_PER_SECTOR + i)
	_aim(c + Vector3(0, 0, Cfg.SECTOR_SIZE * 0.52), PI, -0.22)
	_sim(0.5)
	await _shot("07-sector-completo")

	# 8. Vista alta del campo: los tres colores de marco a la vez.
	_aim(Vector3(0, 0, 54), 0.0, -0.50)
	m.player.position.y = 26.0
	_sim(0.3)
	await _shot("08-campo")

	# 9. La parcela del vecino tras un robo: suelo oscuro, valla, vigilancia en el marcador.
	var rp: Vector3 = m.raid.global_position
	_aim(rp + Vector3(0, 7.0, 13.0), 0.0, -0.42)
	m.raid.heat = 2
	m.hud.update_heat(2)
	_sim(0.3)
	await _shot("20-parcela-vecino")

	# 13. Los surcos a ras de suelo: filas, caballones y la luz rasante.
	var c2 := Cfg.sector_center(21)
	_aim(c2 + Vector3(-11.0, 0, -6.3), -PI * 0.5 + 0.35, -0.2)
	_sim(0.2)
	await _shot("13-surcos")

	# 13b. Cartel de parcela libre: el nombre y el precio caben en la placa y
	# los postes quedan detras. La mas larga es la que manda.
	var larga := 0
	for i in Cfg.PLANTAS.size():
		if String(Cfg.PLANTAS[i]["name"]).length() > String(Cfg.PLANTAS[larga]["name"]).length():
			larga = i
	var pc: Vector3 = Cfg.PARCELAS[larga]
	_aim(pc + Vector3(0.6, 0, 8.6), 0.0, -0.05)
	m.player.position.y = 0.2
	await _shot("13b-cartel-parcela", 6)

	# 14. Maquinas y plantas: se compra todo y se deja trabajar un rato.
	m.money = 99999
	for i in Cfg.MAQUINAS.size():
		m._do_machine(i)
	for i in Cfg.PLANTAS.size():
		m._do_planta(i)
	m.hud.set_shop(false, m.money, m.player.tool_level)
	for k in 40:
		_sim(1.0)
	var big: Node3D = m.farm.maquinas[3]
	var fw := Vector3(-sin(big.rotation.y), 0, -cos(big.rotation.y))
	_aim(big.position - fw * 11.0 + Vector3(fw.z, 0, -fw.x) * 7.0, atan2(fw.x, fw.z) + PI - 0.55, -0.22)
	m.player.position.y = 1.5
	await _shot("14-maquina-trabajando")
	var mid: Node3D = m.farm.maquinas[1]
	var fw2 := Vector3(-sin(mid.rotation.y), 0, -cos(mid.rotation.y))
	_aim(mid.position + fw2 * 9.0 + Vector3(fw2.z, 0, -fw2.x) * 5.0, atan2(fw2.x, fw2.z) - 0.5, -0.2)
	await _shot("14b-arrastrada")

	# 15. El patio desde lo alto de la portera.
	_aim(Vector3(Cfg.GATE_X + 4.0, 0, -56.0), PI + 0.12, -0.42)
	m.player.position.y = 14.0
	_sim(0.3)
	await _shot("15-patio")
	_aim(Vector3(-16.0, 0, -66.0), PI * 0.5 + 0.55, -0.2)
	m.player.position.y = 3.0
	await _shot("15b-plantas")
	_aim(Vector3(6.0, 0, -80.0), -0.35, -0.18)
	m.player.position.y = 2.2
	await _shot("15c-zumos-deshidratadora")

	# 16. La pestana Granja con maquinas y plantas en marcha.
	m._refresh_farm()
	m.hud.open_farm(m.money)
	m._refresh_farm()
	await _shot("16-taller-granja")
	m.hud.set_shop(false, m.money, m.player.tool_level)

	# 17. Pestaña Conejo con su vista previa, y la ropa abajo.
	Progreso.unlock_ropa("guante", 3); Progreso.set_ropa("guante", 3)
	Progreso.set_ropa("ojos", 2)
	m.player.tool_view.refresh_skin()
	m.hud.set_shop(true, m.money, m.player.tool_level)
	m.hud._open_tab(2)
	await _shot("17-conejo", 10)
	m.hud._tab_pages[2].scroll_vertical = 100000
	await _shot("17b-conejo-ropa", 6)
	m.hud.set_shop(false, m.money, m.player.tool_level)

	# 17c. Tercera persona: quieto, recogiendo, con otro sombrero y andando.
	m.player.set_tool(2, false)
	m.player.set_tercera(true)
	_aim(Vector3(-20.0, 0, 30.0), PI * 0.80, -0.22)
	await _shot("17c-tercera-quieto", 40)
	m.player.holding = true
	await _shot("17d-tercera-recogiendo", 40)
	m.player.holding = false
	Progreso.unlock_ropa("sombrero", 4); Progreso.set_ropa("sombrero", 4)
	Progreso.unlock_ropa("camiseta", 4); Progreso.set_ropa("camiseta", 4)
	Progreso.unlock_ropa("botas", 2); Progreso.set_ropa("botas", 2)
	Progreso.set_ropa("piel", 1); Progreso.set_ropa("pelo", 3)
	m.hud.move_vec = Vector2(0, 1)          # Main copia el del HUD cada fotograma
	for k in 30:
		await get_tree().physics_frame
	await _shot("17e-tercera-andando", 4)
	m.hud.move_vec = Vector2.ZERO
	m.player.set_tercera(false)
	for k in 40:
		await get_tree().process_frame

	# 18. Atrezzo en la franja sur, con la mano enguantada en primer plano.
	m.player.set_tool(2, false)
	_aim(Vector3(-24.0, 0, 52.0), PI + 0.25, -0.10)
	m.hud.update_combo(37, 12)
	await _shot("18-atrezzo-combo", 8)
	m.hud.update_combo(0)
	_aim(Vector3(48.0, 0, 50.0), PI * 0.75, -0.08)
	await _shot("18b-atrezzo-esquina", 6)

	# 18c. Gallinas del patio y moscas de la pila, en tercera persona.
	m.player.set_tercera(true)
	var gc := Cfg.GRANERO_POS + Vector3(7.0, 0, 6.0)
	_aim(gc + Vector3(0.0, 0, 6.5), 0.0, -0.30)
	await _shot("18c-gallinas", 60)
	m.player.set_tercera(false)
	for k in 30:
		await get_tree().process_frame

	# 19. Ruleta diaria: cerrada (boton naranja), abierta y girando.
	Progreso.spin_day = -1
	Progreso.tirada_extra = false
	m._refresh_all()
	await _shot("19-ruleta-boton")
	m._abrir_ruleta()
	await _shot("19b-ruleta", 6)
	m.ruleta._girar()
	for k in 50:
		await get_tree().process_frame
	await _shot("19c-ruleta-girando", 2)
	for k in 300:
		await get_tree().process_frame
	await _shot("19d-ruleta-premio", 4)
	m.ruleta.cerrar()

	print("  carpeta: %s" % ProjectSettings.globalize_path(dir_out))
	print("======================================================\n")
	await get_tree().process_frame
	m.get_tree().quit(0)


## Camara suelta para ver lo que queda fuera de la valla (el jugador no sale).
func _vista(desde: Vector3, hacia: Vector3, nombre: String) -> void:
	var cam := Camera3D.new()
	cam.far = 900.0
	cam.fov = 70.0
	m.add_child(cam)
	cam.global_position = desde
	cam.look_at(hacia, Vector3.UP)
	cam.make_current()
	await _shot(nombre)
	m.player.cam.make_current()
	cam.queue_free()


## Lo ultimo que se ha pedido: paisaje, animales, herramientas, transporte.
## La mano sola, sobre fondo neutro y con luz de estudio, desde cuatro lados.
func _mano_aparte() -> void:
	var tv := load("res://src/ToolView.gd").new() as Node3D
	var vistas := [
		["dorso", Vector3(0.0, 0.20, -0.06), Vector3(0.0, -0.01, -0.06)],
		["palma", Vector3(0.0, -0.20, -0.06), Vector3(0.0, -0.01, -0.06)],
		["lado", Vector3(0.20, 0.03, -0.05), Vector3(0.0, -0.01, -0.05)],
		["frente", Vector3(0.0, 0.05, -0.22), Vector3(0.0, -0.01, -0.05)],
	]
	for v in vistas:
		var sv := SubViewport.new()
		sv.size = Vector2i(900, 700)
		sv.own_world_3d = true
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		m.add_child(sv)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.22, 0.24, 0.27)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.75, 0.75, 0.8)
		e.ambient_light_energy = 0.7
		env.environment = e
		sv.add_child(env)
		var sol := DirectionalLight3D.new()
		sol.rotation = Vector3(-0.9, 0.5, 0.0)
		sol.light_energy = 0.9
		sv.add_child(sol)
		var modelo: Node3D = tv.call("_build_model", 0, false)
		sv.add_child(modelo)
		var cam := Camera3D.new()
		cam.fov = 40.0
		sv.add_child(cam)
		cam.look_at_from_position(v[1], v[2], Vector3.FORWARD if v[0] != "frente" else Vector3.UP)
		if v[0] == "dorso" or v[0] == "palma":
			cam.look_at_from_position(v[1], v[2], Vector3(0, 0, -1))
		for _i in 5:
			await RenderingServer.frame_post_draw
		sv.get_texture().get_image().save_png("%s/47-mano-%s.png" % [dir_out, v[0]])
		print("  [captura] 47-mano-%s" % v[0])
		sv.queue_free()


## El campo entero visto desde arriba y desde sus bordes: que la valla, el
## patio y el relieve sigan cuadrando con el tamano nuevo. SHOTS_CAMPO=1.
func _campo() -> void:
	var half := Cfg.FIELD_SIZE * 0.5
	_aim(Vector3(0, 0, 0), 0.0, -1.5)
	m.player.position.y = 330.0
	await _shot("30-campo-desde-arriba", 8)
	_aim(Vector3(0, 0, -half - 60.0), 0.0, -0.9)
	m.player.position.y = 170.0
	await _shot("31-patio-y-campo", 8)
	_aim(Vector3(-half + 4.0, 0, half - 4.0), PI * 0.5 + 0.2, -0.05)
	m.player.position.y = 2.0
	await _shot("32-esquina-noroeste", 6)
	_aim(Vector3(half - 4.0, 0, half - 4.0), -PI * 0.5 - 0.3, -0.05)
	m.player.position.y = 2.0
	await _shot("33-esquina-noreste", 6)
	_aim(Vector3(0, 0, -half + 6.0), 0.0, -0.1)
	m.player.position.y = 2.0
	await _shot("34-borde-sur-hacia-el-campo", 6)


## Las cuatro maquinas en fila, para ver la escalera: plegadas en la cochera y
## abiertas en el campo, mirando de frente al cabezal. SHOTS_MAQUINAS=1.
func _maquinas(c: Vector3) -> void:
	m.money = 99999
	for i in Cfg.MAQUINAS.size():
		m._do_machine(i)
	# Sin tick: se quedan donde se las pone.
	_aim(Vector3(14.0, 0, -72.0 + Cfg.PATIO_DZ + 30.0), 0.0, -0.1)
	m.player.position.y = 3.0
	await _shot("20-cochera-plegadas", 6)
	for i in Cfg.MAQUINAS.size():
		var mq: Node3D = m.farm.maquinas[i]
		mq.position = Vector3(c.x - 14.0, 0, c.z - 36.0 + i * 24.0)
		mq._yaw = -PI * 0.5
		mq.rotation.y = mq._yaw
		mq._pliegue = 0.0
		mq._aplicar_pliegue()
	_aim(Vector3(c.x + 30.0, 0, c.z + 0.0), PI * 0.5, -0.1)
	m.player.position.y = 6.0
	await _shot("21-escalera-abiertas", 6)
	m.player.set_tool(5, false)
	m._rebuild_cone()
	_aim(Vector3(c.x + 14.0, 0, c.z + 62.0), PI * 0.5 + 0.8, -0.12)
	m.player.position.y = 5.0
	await _shot("22-escalera-lateral", 6)
	m.farm.changed.emit()
	m._refresh_farm()
	m.hud.open_farm(m.money)
	m._refresh_farm()
	await _shot("23-taller-granja", 6)
	m.hud.set_shop(true, m.money, 5)
	m.hud._open_tab(0)
	await _shot("24-taller-herramientas", 6)


func _nuevas(c: Vector3) -> void:
	await _mano_aparte()
	var half := Cfg.FIELD_SIZE * 0.5
	# Panel de metas: encargos, siguiente compra, reto semanal y un evento.
	Metas.reset_total()
	Metas.asegurar_encargos(1)
	Metas.preparar_semana(1)
	Metas.sumar_semana(420)
	Metas.encargos[0]["prog"] = int(Metas.encargos[0]["meta"]) / 2
	Metas.lanzar("lluvia")
	m.money = 480
	m.delivered = 9000
	m._refresh_metas()
	await _shot("39-metas")
	await get_tree().create_timer(2.6).timeout
	await _shot("39-lluvia")
	Metas.lanzar("feria")
	await get_tree().create_timer(3.2).timeout
	await _shot("39-feria")
	Metas.lanzar("plaga")
	await get_tree().create_timer(2.6).timeout
	await _shot("39-plaga")
	Metas.evento = ""
	Metas.reset_total()
	const T := preload("res://src/Terreno.gd")
	await _vista(Vector3(-half - 6.0, 2.2, Cfg.PORT_Z), Vector3(-half - 150.0, 20.0, 50.0), "37-portillo-ladera")
	var cx := T.CERRO.x + 40.0
	await _vista(Vector3(cx, T.altura(cx, T.CERRO.y) + 2.2, T.CERRO.y), Vector3(0, 0, 0), "38-desde-el-cerro")
	await _vista(Vector3(-half - 60.0, 40.0, -60.0), Vector3(T.CERRO.x, 25.0, T.CERRO.y), "36-cerro-lejos")
	await _vista(Vector3(-20, 1.7, 10), Vector3(-20, 0.4, -6), "35-surcos-verdes")
	await _vista(Vector3(-half + 12.0, 2.0, 20.0), Vector3(-half - 160.0, 22.0, 40.0), "34-monte-desde-valla")
	# Lo arreglado este turno: el triangulo de recogida ya no pinta por encima
	# de la mano, y el filo del caballon con el sol de costado.
	Settings.zona = 2
	m.player.tool_level = 0
	m.player.tool_view.set_level(0, false)
	m.player.tool_view.set_tercera(false)
	_aim(Cfg.sector_center(0) + Vector3(0, 0, 5.0), PI, -0.62)
	_sim(0.9, true)
	await _shot("54-cono-y-mano")
	_aim(Cfg.sector_center(0) + Vector3(-7.0, 0, 3.0), PI * 0.5, -0.12)
	_sim(0.3, false)
	await _shot("55-caballon-sol-rasante")
	Settings.zona = 1
	# Gallinas pegadas al muro del granero: ya no lo atraviesan.
	await _vista(Cfg.GRANERO_POS + Vector3(13.0, 2.0, 9.0), Cfg.GRANERO_POS + Vector3(5.0, 0.4, 4.0), "56-gallinas-muro")
	await _vista(Vector3(0, 5, 70), Vector3(0, 30, -350), "40-montanas-norte")
	await _vista(Vector3(-30, 5, 30), Vector3(-320, 28, 40), "41-montanas-oeste")
	await _vista(Vector3(30, 5, 0), Vector3(340, 4, 190), "42-valle")
	await _vista(Vector3(-half - 22.0, 2.4, 32.0), Vector3(-half - 46.0, 1.0, 24.0), "43-vacas")
	await _vista(Vector3(half + 26.0, 2.4, -20.0), Vector3(half + 50.0, 1.0, -28.0), "44-caballos")
	await _vista(Vector3(0, 40, half + 40.0), Vector3(0, 0, 0), "45-campo-grande")
	# La mano a pelo (nivel 0), de cerca y a pantalla completa.
	_aim(c + Vector3(0, 0, 3.0), PI, -0.55)
	m.player.set_tool(0, false)
	m._rebuild_cone()
	_sim(0.5, true)
	await _shot("46-herramienta-0")
	# Primer plano: la misma mano, tres veces mas grande y al centro.
	var tv: Node3D = m.player.tool_view
	var pos0 := tv.position
	var esc0 := tv.scale
	print("  tool_view pos ", pos0, " scale ", esc0)
	tv.scale = esc0 * 3.2
	tv.position = pos0 * 0.55 + Vector3(0.10, 0.0, 0.0)
	for _i in 4:
		await get_tree().process_frame
	await _shot("46-mano-primer-plano")
	# Dorso de frente, y palma de frente: asi se juzgan dedos y pulgar.
	tv.rotation.x = -1.15
	for _i in 4:
		await get_tree().process_frame
	await _shot("46-mano-dorso")
	tv.rotation.x = 1.15
	tv.rotation.z = PI
	for _i in 4:
		await get_tree().process_frame
	await _shot("46-mano-palma")
	tv.rotation = Vector3.ZERO
	tv.scale = esc0
	tv.position = pos0
	# Herramientas, una a una, en primera persona sobre el campo.
	for lv in range(1, Cfg.TOOLS.size()):
		_aim(c + Vector3(0, 0, 3.0), PI, -0.40)
		m.player.set_tool(lv, false)
		m._rebuild_cone()
		_sim(0.5, true)
		await _shot("46-herramienta-%d" % lv)
	# Triangulo de recogida siempre visible, y salto (cuerpo en el aire).
	Settings.zona = 2
	_aim(c + Vector3(0, 0, 3.0), PI, -0.40)
	m.player.set_tool(3, false)
	m._rebuild_cone()
	await _shot("47-triangulo")
	Settings.zona = 1
	m.player.velocity.y = 4.0
	m.player.position.y = 0.6
	await _shot("48-salto")
	# Zanahorias en vuelo hacia el granero.
	var g: Vector3 = m.deposit.global_position
	_aim(g + Vector3(-3.0, 0, 9.0), -0.2, -0.05)
	m.player.load_now = 60
	m.player.load_changed.emit(60, m.player.capacity())
	m._do_dump()
	m.acarreo._process(0.5)
	await _shot("49-acarreo")
	m.hud.set_options(true)
	await _shot("50-ajustes-juego")
	m.hud.set_options(false)
	m.hud.set_shop(true, 900, m.player.tool_level)
	await _shot("51-taller")
	m.hud.set_shop(false, 900, m.player.tool_level)
	# Cada cultivo, en primera persona sobre el campo y su carga en el granero.
	for i in range(1, Cfg.CULTIVOS.size()):
		Settings.cultivo = i
		Settings.apply()
		_aim(c + Vector3(0, 0, 3.0), PI, -0.40)
		m.player.set_tool(2, false)
		m._rebuild_cone()
		_sim(0.8, true)
		await _shot("55-cultivo-%s" % Cfg.CULTIVOS[i]["id"])
	Settings.cultivo = 0
	Settings.apply()
	# Al volante en cada maquina con cabina: 1P y 3P.
	for t in [0, 1, 2, 3]:
		m.farm.add_machine(t)
		var mq: Node3D = m.farm.maquinas[t]
		mq.position = c + Vector3(-9.0, 0, 6.0 + 11.0 * t)
		mq._yaw = -PI * 0.5
		mq.rotation.y = mq._yaw
		m.player.position = mq.position + Vector3(4.0, 0.05, 0)
		m.player.menu_open = false
		m._do_subir()
		for k in 120:
			mq.conducir(Vector2(0, 1))
			mq.tick(1.0 / 60.0)
		m.player.position = mq.asiento()
		Settings.tercera = false
		m.player.set_tercera(false)
		await _shot("52-t%d-cabina" % t)
		Settings.tercera = true
		m.player.set_tercera(true)
		await _shot("53-t%d-tercera" % t)
		m.player.menu_open = false
		m._do_subir()


## Recorrido del sol: el mundo primero sin sombra (solo luz), y luego el sol
## subiendo y bajando de 6 a 20 h con sombras de verdad, desde tres vistas.
func _sol(c: Vector3) -> void:
	var sun: DirectionalLight3D = m.sun
	var vistas := {
		"campo": [c + Vector3(0, 9.0, 16.0), PI, -0.45],
		"suelo": [c + Vector3(0, 1.7, -9.0), 0.0, -0.10],
		"granja": [Vector3(0, 26.0, 54.0), 0.0, -0.50],
	}
	sun.shadow_enabled = false
	for v in vistas:
		_aim(vistas[v][0], vistas[v][1], vistas[v][2])
		await _shot("sol-00-sin-sombra-%s" % v, 4)
	sun.shadow_enabled = true
	var horas: PackedFloat32Array = [6.5, 9.5, 13.0, 16.5, 19.5]
	for h: float in horas:
		SolScript.aplicar(h, sun, m.env, m.cielo_mat, m.clima)
		for v in vistas:
			_aim(vistas[v][0], vistas[v][1], vistas[v][2])
			await _shot("sol-%04.1f-%s" % [h, v], 4)
		print("  [sol] %.1f h · elevacion %.1f · azimut %.1f"
			% [h, SolScript.elevacion(h), SolScript.azimut(h)])


## A/B del sesgo de sombra. Las bandas oscuras del surco apenas cambiaban entre
## el sol a 6 grados y a 68, que es lo que no hace una sombra proyectada de
## verdad: esto aisla que las produce.
func _sesgo(c: Vector3) -> void:
	var sun: DirectionalLight3D = m.sun
	var pos := c + Vector3(0, 3.0, 11.0)
	var sesgos: PackedFloat32Array = [0.0, 0.3, 1.0, 2.2]
	var elevaciones: PackedFloat32Array = [8.0, 68.0]
	for el: float in elevaciones:
		sun.rotation = Vector3(deg_to_rad(-el), deg_to_rad(-38.0), 0.0)
		sun.shadow_enabled = false
		_aim(pos, PI, -0.22)
		await _shot("sesgo-el%02d-sin-sombra" % int(el), 4)
		sun.shadow_enabled = true
		for nb: float in sesgos:
			sun.shadow_normal_bias = nb
			_aim(pos, PI, -0.22)
			await _shot("sesgo-el%02d-nb%03d" % [int(el), int(nb * 100.0)], 4)
		print("  [sesgo] elevacion %.0f listo" % el)
	sun.shadow_normal_bias = 2.2


## Con normal_bias a 0 las sombras son correctas pero el caballon se dentea con
## el sol alto; con 2.2 no hay dentado pero tampoco sombras. La palanca buena es
## shadow_bias: esto busca el valor que quita el dentado sin borrar la sombra.
func _bias(c: Vector3) -> void:
	var sun: DirectionalLight3D = m.sun
	var pos := c + Vector3(0, 3.0, 11.0)
	var biases: PackedFloat32Array = [0.03, 0.08, 0.15, 0.25]
	var elevaciones: PackedFloat32Array = [8.0, 68.0]
	sun.shadow_normal_bias = 0.05
	for el: float in elevaciones:
		sun.rotation = Vector3(deg_to_rad(-el), deg_to_rad(-38.0), 0.0)
		for sb: float in biases:
			sun.shadow_bias = sb
			_aim(pos, PI, -0.22)
			await _shot("bias-el%02d-sb%03d" % [int(el), int(sb * 100.0)], 4)
		print("  [bias] elevacion %.0f listo" % el)
