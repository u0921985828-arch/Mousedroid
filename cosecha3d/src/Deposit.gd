extends Node3D
class_name Deposit
## El Granero: edificio fijo donde se descarga la cosecha. Ya no es un arcon
## que se planta y se mueve; esta siempre en el mismo sitio (la entrada de la
## finca). Al acercarte se abren los portones y la pila de dentro crece con lo
## entregado.

const OPEN_RADIUS := 7.0
const PILE_SLOTS := 36

var door_l: Node3D
var door_r: Node3D
var _pile_mm: MultiMesh
var _open := 0.0
var _delivered := 0
var _bump := 0.0
var _wobble := 0.0                ## coletazo de los portones al recibir cosecha


func _ready() -> void:
	var A := Assets

	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.20, 0.16)
	red.roughness = 0.9
	red.normal_enabled = true
	red.normal_texture = A.ground_mat.normal_texture
	red.normal_scale = 0.5
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.93, 0.90, 0.82); trim.roughness = 0.85
	var roofm := StandardMaterial3D.new()
	roofm.albedo_color = Color(0.32, 0.22, 0.14); roofm.roughness = 0.92
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.04); dark.roughness = 1.0
	# Dibujo animado: casco con contorno de tinta; la puerta y el hueco, planos.
	A.toon(red)
	A.toon(trim, 0.0)
	A.toon(roofm)
	A.toon(dark, 0.0)

	# cuerpo (eje largo en Z; el porton mira a -Z, hacia el campo)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(3.2, 2.6, 4.4)
	body.mesh = bm; body.material_override = red
	body.position = Vector3(0, 1.3, 0)
	add_child(body)

	# listones blancos en las esquinas delanteras
	for sx in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new(); pm.size = Vector3(0.18, 2.6, 0.18)
		post.mesh = pm; post.material_override = trim
		post.position = Vector3(sx * 1.6, 1.3, -2.2)
		add_child(post)

	# tejado a dos aguas (prisma con la cumbrera en Z)
	var roof := MeshInstance3D.new()
	var pr := PrismMesh.new(); pr.size = Vector3(3.7, 1.15, 4.7)
	roof.mesh = pr; roof.material_override = roofm
	roof.position = Vector3(0, 3.15, 0)
	add_child(roof)

	# fronton triangular blanco bajo el tejado
	var gable := MeshInstance3D.new()
	var gp := PrismMesh.new(); gp.size = Vector3(3.2, 1.0, 0.1)
	gable.mesh = gp; gable.material_override = trim
	gable.position = Vector3(0, 3.1, -2.2)
	add_child(gable)

	# hueco oscuro del porton
	var hole := MeshInstance3D.new()
	var hm := BoxMesh.new(); hm.size = Vector3(2.0, 2.0, 0.1)
	hole.mesh = hm; hole.material_override = dark
	hole.position = Vector3(0, 1.0, -2.21)
	add_child(hole)

	# dos portones con bisagra en los lados
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 1.0, 1.0, -2.2)
		add_child(pivot)
		var door := MeshInstance3D.new()
		var dm := BoxMesh.new(); dm.size = Vector3(1.0, 2.0, 0.09)
		door.mesh = dm; door.material_override = red
		door.position = Vector3(-side * 0.5, 0, 0)
		pivot.add_child(door)
		var cross := MeshInstance3D.new()
		var cm := BoxMesh.new(); cm.size = Vector3(1.0, 0.14, 0.11)
		cross.mesh = cm; cross.material_override = trim
		cross.position = Vector3(-side * 0.5, 0, 0.01)
		pivot.add_child(cross)
		if side < 0.0: door_l = pivot
		else: door_r = pivot

	# pila de zanahorias entregadas, delante del porton
	_pile_mm = MultiMesh.new()
	_pile_mm.transform_format = MultiMesh.TRANSFORM_3D
	_pile_mm.mesh = Assets.carrot_mesh
	_pile_mm.instance_count = PILE_SLOTS
	_pile_mm.visible_instance_count = 0
	var pi := MultiMeshInstance3D.new()
	pi.multimesh = _pile_mm
	pi.position = Vector3(0, 0.0, -2.7)
	add_child(pi)
	var rng := RandomNumberGenerator.new(); rng.seed = 7731
	for i in PILE_SLOTS:
		var ang := rng.randf() * TAU
		var r := rng.randf() * 0.9
		var p := Vector3(cos(ang) * r, 0.12 + rng.randf() * 0.22, sin(ang) * r * 0.7)
		var b := Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.5, 0.5))
		b = b.rotated(Vector3.UP, rng.randf() * TAU)
		_pile_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.8, 1.1)), p))

	# Cuerpo fisico del granero: el jugador lo rodea, no lo atraviesa.
	var wall := StaticBody3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(3.2, 2.6, 4.4)
	var wall_col := CollisionShape3D.new()
	wall_col.shape = wall_shape
	wall_col.position = Vector3(0, 1.3, 0)
	wall.add_child(wall_col)
	add_child(wall)

	# baliza verde en la cumbrera
	var beacon := OmniLight3D.new()
	beacon.light_color = Color(0.45, 0.95, 0.55)
	beacon.light_energy = 1.4; beacon.omni_range = 8.0
	beacon.shadow_enabled = false
	beacon.position = Vector3(0, 3.6, 0)
	add_child(beacon)


func near(p: Vector3) -> bool:
	return p.distance_to(global_position) <= Cfg.DUMP_RADIUS


func receive(n: int) -> void:
	_delivered += n
	_bump = 1.0
	_wobble = 1.0
	var want := mini(PILE_SLOTS, int(ceil(_delivered / 10.0)))
	_pile_mm.visible_instance_count = want


func tick(dt: float, player_pos: Vector3) -> void:
	var want := 1.0 if player_pos.distance_to(global_position) < OPEN_RADIUS else 0.0
	_open = move_toward(_open, want, dt * 3.0)
	var e := _open * _open * (3.0 - 2.0 * _open)
	_bump = move_toward(_bump, 0.0, dt * 3.0)
	# Capa de coletazo: los dos portones vibran en contrafase al recibir y se
	# asientan. Solo sobre la apertura, no cambia el angulo de reposo.
	_wobble = move_toward(_wobble, 0.0, dt * 1.6)
	var flap := sin(_wobble * TAU * 2.5) * _wobble * 0.16
	if door_l: door_l.rotation.y = -e * 1.25 - flap
	if door_r: door_r.rotation.y = e * 1.25 + flap
	scale = Vector3.ONE * (1.0 + sin(_bump * PI) * 0.012)
