extends SceneTree
## Recorre splash, titulo, ajustes, carga y partida con el renderer de verdad y
## deja PNG en user://shots_inicio. Se lanza con la ventana al tamano a probar:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     -s tools/capturas_inicio.gd -- <modo>
## Modos: fresco (jugar), continuar (pulsa CONTINUAR), nueva (NUEVA PARTIDA, dos pulsaciones).
## Con `fresco` deja ademas una partida guardada con 777 monedas para los otros modos.

var _modo := "fresco"
var _t := 0.0
var _paso := 0
var _ini: Node
var _main: Node
var _dir := "user://shots_inicio"
var _sufijo := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_modo = args[0]
	var v := DisplayServer.window_get_size()
	_sufijo = "%s-%dx%d" % [_modo, v.x, v.y]
	DirAccess.make_dir_recursive_absolute(_dir)
	_ini = (load("res://scenes/Inicio.tscn") as PackedScene).instantiate()
	root.add_child(_ini)
	current_scene = _ini


func _guardar(nombre: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s-%s.png" % [_dir, nombre, _sufijo])
	print("  [captura] %s-%s %s" % [nombre, _sufijo, img.get_size()])


func _process(dt: float) -> bool:
	_t += dt
	match _paso:
		0:
			if _t > 0.9:
				_guardar("1-splash")
				_paso = 1
		1:
			if _t > 3.4:
				_guardar("2-titulo")
				_paso = 2 if _modo == "fresco" else 5
		2:
			_ini._abrir_ajustes()
			_paso = 3
			_t = 0.0
		3:
			if _t > 0.6:
				_guardar("3-ajustes")
				_ini._cerrar_ajustes()
				_paso = 4
		4:
			_ini._on_jugar()
			_paso = 6
		5:
			match _modo:
				"continuar":
					_ini._on_jugar()
					_paso = 6
				"nueva":
					_ini._on_nueva()
					_paso = 7
					_t = 0.0
		7:
			if _t > 0.3:
				_guardar("3-confirmar")
				_ini._on_nueva()
				_paso = 6
		6:
			if is_instance_valid(_ini) and _ini._barra.value > 30.0 and not FileAccess.file_exists("%s/4-carga-%s.png" % [_dir, _sufijo]):
				_guardar("4-carga")
			if current_scene != _ini and current_scene != null:
				_main = current_scene
				_paso = 8
				_t = 0.0
		8:
			if _t > 2.5:
				_guardar("5-partida")
				print("  [estado] dinero=%d" % _main.money)
				if _modo == "fresco":
					_main.money = 777
					_main._save()
					print("  [estado] guardada partida con 777")
				return true
	return false
