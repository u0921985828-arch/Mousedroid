extends Node3D
## Coordinador del juego. Máquinas, HUD, cámara, entrada, optimización.

const Maquina := preload("res://src/Maquina.gd")
const HUDManager := preload("res://src/HUDManager.gd")

var maquina: Maquina
var hud_manager: HUDManager
var camara_principal: Camera3D
var optimizacion: Node3D
var object_pool: Node


func _ready() -> void:
	# Crear máquina
	maquina = Maquina.new()
	add_child(maquina)

	# Crear gestor HUD
	hud_manager = HUDManager.new()
	add_child(hud_manager)

	# Cámara inicial
	camara_principal = Camera3D.new()
	camara_principal.position = Vector3(0, 20, 20)
	camara_principal.look_at(Vector3(0, 0, 0), Vector3.UP)
	add_child(camara_principal)
	camara_principal.current = true

	# Optimización rendering
	optimizacion = Node3D.new()
	var OptimizacionRendering = load("res://src/OptimizacionRendering.gd")
	var opt_script = OptimizacionRendering.new()
	optimizacion.set_script(OptimizacionRendering)
	add_child(optimizacion)

	# Object pooling
	object_pool = Node.new()
	var ObjectPool = load("res://src/ObjectPool.gd")
	object_pool.set_script(ObjectPool)
	add_child(object_pool)


func _process(_dt: float) -> void:
	# Actualizar HUD con datos de máquina
	var estado = maquina.get_estado()
	hud_manager.set_machine_data(
		estado["rpm"],
		estado["velocidad"],
		estado["temperatura"],
		estado["combustible"],
		estado["marcha"]
	)

	# Input
	if Input.is_action_just_pressed("ui_accept"):
		if not maquina.en_cabina:
			maquina.entrar_cabina()
		else:
			maquina.salir_cabina()

	if Input.is_action_just_pressed("ui_text_delete"):
		hud_manager.hud_state.toggle_visibility()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_H:
				hud_manager.hud_state.cycle_mode()
			KEY_D:
				if hud_manager.hud_script:
					var script = hud_manager.hud_script
					if script.has_method("toggle_debug"):
						script.toggle_debug()
