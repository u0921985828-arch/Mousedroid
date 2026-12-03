extends Node
## Generador procedural de modelos detallados.

func generar_tractor_avanzado() -> Node3D:
	"""Tractor detallado procedural."""
	var root = Node3D.new()
	root.name = "TractorAvanzado"

	# Chasis principal
	var chassis = _crear_chassis()
	root.add_child(chassis)

	# Motor (cilindro vertical)
	var motor = _crear_motor()
	root.add_child(motor)

	# 4 ruedas diferenciadas
	var rueda_grande_izq = _crear_rueda_grande()
	rueda_grande_izq.position = Vector3(-1.5, 0.9, -1.5)
	root.add_child(rueda_grande_izq)

	var rueda_grande_der = _crear_rueda_grande()
	rueda_grande_der.position = Vector3(1.5, 0.9, -1.5)
	root.add_child(rueda_grande_der)

	var rueda_pequena_izq = _crear_rueda_pequena()
	rueda_pequena_izq.position = Vector3(-1.2, 0.5, 1.5)
	root.add_child(rueda_pequena_izq)

	var rueda_pequena_der = _crear_rueda_pequena()
	rueda_pequena_der.position = Vector3(1.2, 0.5, 1.5)
	root.add_child(rueda_pequena_der)

	# Cabina
	var cabina = _crear_cabina()
	cabina.position = Vector3(0, 1.8, -0.5)
	root.add_child(cabina)

	# Brazos cosechador
	var brazos = _crear_brazos_cosechador()
	brazos.position = Vector3(0, 0.5, 2.5)
	root.add_child(brazos)

	return root


func _crear_chassis() -> Node3D:
	"""Plataforma principal."""
	var mesh = BoxMesh.new()
	mesh.size = Vector3(2.8, 0.6, 4.0)

	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.position = Vector3(0, 0.3, 0)

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.1, 0.1)
	node.material_override = mat

	return node


func _crear_motor() -> Node3D:
	"""Motor cilíndrico."""
	var mesh = CylinderMesh.new()
	mesh.radius = 0.6
	mesh.height = 1.2

	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.position = Vector3(0, 1.2, -1.2)

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.2, 0.2)
	node.material_override = mat

	return node


func _crear_rueda_grande() -> Node3D:
	"""Rueda trasera (grande)."""
	var mesh = CylinderMesh.new()
	mesh.radius = 1.0
	mesh.height = 0.5

	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.rotation.z = PI / 2

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.05)
	node.material_override = mat

	return node


func _crear_rueda_pequena() -> Node3D:
	"""Rueda delantera (pequeña)."""
	var mesh = CylinderMesh.new()
	mesh.radius = 0.5
	mesh.height = 0.4

	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.rotation.z = PI / 2

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.05)
	node.material_override = mat

	return node


func _crear_cabina() -> Node3D:
	"""Cabina del operador."""
	var root = Node3D.new()

	# Cuerpo
	var mesh = BoxMesh.new()
	mesh.size = Vector3(1.5, 1.5, 1.8)
	var cuerpo = MeshInstance3D.new()
	cuerpo.mesh = mesh

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color.RED
	cuerpo.material_override = mat
	root.add_child(cuerpo)

	# Techo
	var techo_mesh = BoxMesh.new()
	techo_mesh.size = Vector3(1.6, 0.3, 1.9)
	var techo = MeshInstance3D.new()
	techo.mesh = techo_mesh
	techo.position = Vector3(0, 0.9, 0)
	techo.material_override = mat
	root.add_child(techo)

	return root


func _crear_brazos_cosechador() -> Node3D:
	"""Brazos de cosecha."""
	var root = Node3D.new()

	# Brazo izquierdo
	var brazo_iz = BoxMesh.new()
	brazo_iz.size = Vector3(0.3, 0.3, 1.5)
	var bi = MeshInstance3D.new()
	bi.mesh = brazo_iz
	bi.position = Vector3(-1.0, 0, 0)

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.2, 0.2)
	bi.material_override = mat
	root.add_child(bi)

	# Brazo derecho
	var brazo_der = BoxMesh.new()
	brazo_der.size = Vector3(0.3, 0.3, 1.5)
	var bd = MeshInstance3D.new()
	bd.mesh = brazo_der
	bd.position = Vector3(1.0, 0, 0)
	bd.material_override = mat
	root.add_child(bd)

	# Cabeza cosechadora (cilindro)
	var cabeza = CylinderMesh.new()
	cabeza.radius = 0.4
	cabeza.height = 0.5
	var ca = MeshInstance3D.new()
	ca.mesh = cabeza
	ca.position = Vector3(0, 0, 1.5)
	ca.rotation.z = PI / 2
	ca.material_override = mat
	root.add_child(ca)

	return root


func generar_campo_cultivos(cantidad: int = 100) -> Node3D:
	"""Campo con cultivos distribuidos."""
	var root = Node3D.new()
	root.name = "CampoCultivos"

	var tipos = ["maiz", "trigo", "zanahoria"]
	var rng = RandomNumberGenerator.new()
	rng.randomize()

	for i in range(cantidad):
		var tipo = tipos[rng.randi() % tipos.size()]
		var cultivo = _crear_cultivo_avanzado(tipo)

		var x = rng.randf_range(-50, 50)
		var z = rng.randf_range(-50, 50)
		cultivo.position = Vector3(x, 0, z)

		root.add_child(cultivo)

	return root


func _crear_cultivo_avanzado(tipo: String) -> Node3D:
	"""Cultivo con detalle."""
	var root = Node3D.new()

	var color = Color.GREEN
	var altura = 0.8

	if tipo == "trigo":
		color = Color(1.0, 0.8, 0.0)
		altura = 1.2
	elif tipo == "zanahoria":
		color = Color(1.0, 0.5, 0.0)
		altura = 0.6

	# Tallo
	var tallo = CylinderMesh.new()
	tallo.radius = 0.1
	tallo.height = altura
	var t = MeshInstance3D.new()
	t.mesh = tallo
	t.position = Vector3(0, altura / 2, 0)

	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	t.material_override = mat
	root.add_child(t)

	# Hoja (pequeño plano)
	var hoja = BoxMesh.new()
	hoja.size = Vector3(0.3, altura * 0.6, 0.05)
	var h = MeshInstance3D.new()
	h.mesh = hoja
	h.position = Vector3(0.2, altura * 0.6, 0)
	h.material_override = mat
	root.add_child(h)

	return root
