extends Node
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
	m.player.holding = holding


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_out))
	print("\n================ COSECHA 3D · capturas ================")
	var s: int = m.current_sector
	var c := Cfg.sector_center(s)

	# 1. Lo primero que ve el jugador: sector asignado, marco ambar, campo.
	_aim(c + Vector3(0, 0, Cfg.SECTOR_SIZE * 0.42), PI, -0.16)
	m.hud.toast("Departamento de Superficie Agricola: sector %s asignado. Tienes un cepillo de dientes. Suerte." % Cfg.sector_name(s), 9.0)
	await _shot("01-inicio")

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
	m.player.load_now = 0
	m.deposit.receive(320)
	var g: Vector3 = m.deposit.global_position
	_aim(g + Vector3(0.0, 0, -6.5), PI, -0.05)
	_sim(1.6)
	await _shot("04-deposito")

	# 5. La tienda abierta, con el dinero suficiente para la siguiente.
	m.money = 2400
	m.money = 900
	Progreso.set_branch(m.player.tool_level, 1)
	Progreso.unlock_skin(1)
	m.hud.set_shop(true, m.money, m.player.tool_level)
	m.hud.update_money(m.money)
	await _shot("05-tienda")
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
	_aim(Vector3(0, 0, 54), PI, -0.50)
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

	print("  carpeta: %s" % ProjectSettings.globalize_path(dir_out))
	print("======================================================\n")
	await get_tree().process_frame
	m.get_tree().quit(0)
