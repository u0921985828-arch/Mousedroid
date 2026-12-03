extends Node3D
## Coordinador principal del HUD. Input, lógica, actualización.

const HUD_Scene := preload("res://src/HUD.gd")
const HUDStateClass := preload("res://src/HUDState.gd")

var hud: CanvasLayer
var hud_script: Node
var hud_state: HUDStateClass

var machine_rpm: float = 0.0
var machine_speed: float = 0.0
var machine_temp: float = 60.0
var machine_fuel: float = 100.0
var machine_gear: int = 0


func _ready() -> void:
	# Crear HUD como CanvasLayer
	hud = CanvasLayer.new()
	add_child(hud)

	# Crear script HUD
	hud_script = HUD_Scene.new()
	hud.add_child(hud_script)

	# Crear gestor de estado
	hud_state = HUDStateClass.new()
	add_child(hud_state)

	# Conectar señales
	hud_state.mode_changed.connect(_on_hud_mode_changed)
	hud_state.visibility_changed.connect(_on_hud_visibility_changed)


func _process(_dt: float) -> void:
	# Actualizar HUD con datos de máquina
	if hud_script:
		hud_script.actualizar(machine_rpm, machine_speed, machine_temp, machine_fuel, machine_gear)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_H:
				# Cambiar modo HUD
				hud_state.cycle_mode()
				get_tree().root.set_input_as_handled()
			KEY_TAB:
				# Mostrar/ocultar HUD
				hud_state.toggle_visibility()
				get_tree().root.set_input_as_handled()


func set_machine_data(rpm: float, speed: float, temp: float, fuel: float, gear: int) -> void:
	"""Actualizar datos de la máquina."""
	machine_rpm = rpm
	machine_speed = speed
	machine_temp = clampi(temp, -40, 150)
	machine_fuel = clampi(fuel, 0, 100)
	machine_gear = gear


func get_current_mode() -> int:
	"""Obtener modo actual."""
	return hud_state.current_mode


func _on_hud_mode_changed(mode: int) -> void:
	"""Callback cuando cambia modo."""
	if hud_script:
		hud_script.cambiar_modo(mode)


func _on_hud_visibility_changed(visible: bool) -> void:
	"""Callback cuando se muestra/oculta."""
	if hud:
		hud.visible = visible
