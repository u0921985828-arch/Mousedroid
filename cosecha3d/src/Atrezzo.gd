extends Node3D
## Atrezzo de color en la franja entre el campo y la valla: espantapajaros,
## balas de paja, carretilla, regaderas, jardineras con flores y banderines.
## Sin class_name (ver Build.gd): Main lo carga con preload.
##
## Mismo lenguaje que los edificios: cajas con chaflan (Build.caja_bisel), la
## madera de obra (wood_warm_mat) y los acabados comunes de Assets: pintura
## para lo pintado y tela para ropa, paja y saco.

const Build := preload("res://src/Build.gd")
##
## Todo va en la franja de 3 m que deja la valla (campo hasta half, valla en
## half + 3): no pisa surcos ni el patio. Lo grande lleva cuerpo fisico, para
## que se rodee como el granero.



func construir(half: float, rng: RandomNumberGenerator) -> void:
	var f := half + 1.6           # centro de la franja
	# Espantapajaros: dos por lado (sur, este, oeste), camisas de colores.
	var camisas := [Color(0.90, 0.22, 0.20), Color(0.22, 0.52, 0.90), Color(0.98, 0.70, 0.12),
		Color(0.55, 0.30, 0.78), Color(0.20, 0.68, 0.40), Color(0.96, 0.45, 0.65)]
	var sitios := [Vector3(-half * 0.5, 0, f), Vector3(half * 0.5, 0, f),
		Vector3(f, 0, half * 0.55), Vector3(f, 0, -half * 0.45),
		Vector3(-f, 0, half * 0.5), Vector3(-f, 0, -half * 0.5)]
	for i in sitios.size():
		var giro := atan2(-sitios[i].x, -sitios[i].z)   # mirando al campo
		_espantapajaros(sitios[i], giro, camisas[i % camisas.size()])

	# Balas de paja en las esquinas del sur.
	for sx in [-1.0, 1.0]:
		var base := Vector3(sx * (half + 1.0), 0, half + 1.2)
		_bala(base, 0.0)
		_bala(base + Vector3(-sx * 1.5, 0, 0.2), 0.2)
		_bala(base + Vector3(-sx * 0.75, 1.1, 0.1), 0.1)

	# Carretilla y regaderas junto a la bala del suroeste.
	_carretilla(Vector3(-half * 0.25, 0, f), PI * 0.5 + 0.3, Color(0.86, 0.20, 0.16))
	_regadera(Vector3(-half * 0.25 + 1.4, 0, f + 0.3), Color(0.22, 0.66, 0.40))
	_regadera(Vector3(half * 0.25, 0, f - 0.2), Color(0.25, 0.55, 0.92))
	_carretilla(Vector3(f, 0, half * 0.1), 0.4, Color(0.20, 0.55, 0.85))

	# Jardineras con flores a lo largo de la franja sur, este y oeste.
	var petalos := [Color(0.98, 0.25, 0.30), Color(1.0, 0.80, 0.15), Color(0.95, 0.40, 0.80),
		Color(0.45, 0.55, 1.0), Color(1.0, 0.55, 0.15), Color(0.98, 0.98, 0.98)]
	for k in 7:
		var t := -half * 0.85 + k * half * 0.283
		if absf(t + half * 0.25) < 3.0 or absf(t - half * 0.25) < 3.0 or absf(t + half * 0.5) < 2.0 or absf(t - half * 0.5) < 2.0:
			continue
		_jardinera(Vector3(t, 0, f + 0.4), 0.0, petalos, rng)
	for k in 5:
		var t := -half * 0.8 + k * half * 0.4
		if absf(t - half * 0.55) < 3.0 or absf(t + half * 0.45) < 3.0 or absf(t - half * 0.1) < 3.0:
			continue
		_jardinera(Vector3(f + 0.4, 0, t), PI * 0.5, petalos, rng)
		_jardinera(Vector3(-f - 0.4, 0, t + half * 0.2), PI * 0.5, petalos, rng)

	# Banderines de feria sobre la valla sur.
	_banderines(Vector3(-half, 0, half + 3.0), Vector3(half, 0, half + 3.0))


# ------------------------------------------------------------------ materiales ---

## c: un Color (se pinta) o un Material ya hecho (tela, madera).
func _mi(mesh: Mesh, c: Variant, pos: Vector3, rot := Vector3.ZERO, padre: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = c if c is Material else Assets.pintura(c)
	n.position = pos
	n.rotation = rot
	padre.add_child(n)
	return n


func _box(s: Vector3) -> Mesh:
	return Build.caja_bisel(s, minf(0.03, minf(s.x, minf(s.y, s.z)) * 0.3))


func _t(c: Color) -> Material:
	return Assets.tela(c)


func _madera() -> Material:
	return Assets.wood_warm_mat


func _cyl(r: float, h: float, lados := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = lados; c.rings = 1
	return c


func _cuerpo(padre: Node3D, tam: Vector3, centro: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = tam
	cs.shape = bs
	cs.position = centro
	sb.add_child(cs)
	padre.add_child(sb)


func _raiz(pos: Vector3, giro: float) -> Node3D:
	var r := Node3D.new()
	r.position = pos
	r.rotation.y = giro
	add_child(r)
	return r


# --------------------------------------------------------------------- piezas ---

const MADERA := Color(0.52, 0.34, 0.18)
const PAJA := Color(0.93, 0.78, 0.36)
const PAJA_OSC := Color(0.78, 0.60, 0.24)
const SACO := Color(0.86, 0.74, 0.52)


func _espantapajaros(pos: Vector3, giro: float, camisa: Color) -> void:
	var r := _raiz(pos, giro)
	_mi(_cyl(0.06, 2.2, 8), _madera(), Vector3(0, 1.1, 0), Vector3.ZERO, r)
	_mi(_cyl(0.05, 1.7, 8), _madera(), Vector3(0, 1.55, 0), Vector3(0, 0, PI * 0.5), r)
	# Camisa y mangas, con parches.
	_mi(_box(Vector3(0.62, 0.72, 0.30)), _t(camisa), Vector3(0, 1.40, 0), Vector3.ZERO, r)
	for sx in [-1.0, 1.0]:
		_mi(_box(Vector3(0.55, 0.20, 0.22)), _t(camisa), Vector3(sx * 0.55, 1.55, 0), Vector3.ZERO, r)
		_mi(_cyl(0.09, 0.16, 6), _t(PAJA), Vector3(sx * 0.86, 1.55, 0), Vector3(0, 0, PI * 0.5), r)
	_mi(_box(Vector3(0.16, 0.16, 0.02)), _t(camisa.lightened(0.45)), Vector3(0.14, 1.30, 0.16), Vector3(0, 0, 0.3), r)
	_mi(_box(Vector3(0.66, 0.10, 0.32)), _t(Color(0.40, 0.26, 0.14)), Vector3(0, 1.08, 0), Vector3.ZERO, r)
	# Cabeza de saco, ojos y sombrero de paja.
	var cab := SphereMesh.new(); cab.radius = 0.20; cab.height = 0.40; cab.radial_segments = 12; cab.rings = 6
	_mi(cab, _t(SACO), Vector3(0, 2.0, 0), Vector3.ZERO, r)
	for sx in [-1.0, 1.0]:
		_mi(_box(Vector3(0.06, 0.06, 0.02)), Color(0.10, 0.08, 0.06), Vector3(sx * 0.07, 2.04, 0.19), Vector3(0, 0, PI * 0.25), r)
	_mi(_box(Vector3(0.14, 0.03, 0.02)), Color(0.10, 0.08, 0.06), Vector3(0, 1.93, 0.19), Vector3.ZERO, r)
	_mi(_cyl(0.40, 0.04, 16), _t(PAJA), Vector3(0, 2.17, 0), Vector3.ZERO, r)
	var copa := CylinderMesh.new(); copa.top_radius = 0.14; copa.bottom_radius = 0.20; copa.height = 0.22; copa.radial_segments = 14
	_mi(copa, _t(PAJA), Vector3(0, 2.29, 0), Vector3.ZERO, r)
	_mi(_cyl(0.205, 0.05, 14), _t(camisa), Vector3(0, 2.22, 0), Vector3.ZERO, r)
	_cuerpo(r, Vector3(0.4, 2.2, 0.4), Vector3(0, 1.1, 0))


func _bala(pos: Vector3, giro: float) -> void:
	var r := _raiz(pos, giro)
	_mi(_box(Vector3(1.4, 1.0, 0.9)), _t(PAJA), Vector3(0, 0.5, 0), Vector3.ZERO, r)
	for sx in [-0.4, 0.4]:
		_mi(_box(Vector3(0.05, 1.02, 0.92)), _t(PAJA_OSC), Vector3(sx, 0.5, 0), Vector3.ZERO, r)
	if pos.y < 0.5:
		_cuerpo(r, Vector3(1.4, 1.0, 0.9), Vector3(0, 0.5, 0))


func _carretilla(pos: Vector3, giro: float, color: Color) -> void:
	var r := _raiz(pos, giro)
	var cubeta := CylinderMesh.new(); cubeta.top_radius = 0.48; cubeta.bottom_radius = 0.30; cubeta.height = 0.36; cubeta.radial_segments = 14
	_mi(cubeta, color, Vector3(0, 0.62, 0), Vector3.ZERO, r)
	# Unas zanahorias dentro: es una finca de zanahorias.
	for k in 4:
		_mi(_cyl(0.04, 0.22, 6), Color(0.98, 0.50, 0.12), Vector3(-0.15 + k * 0.1, 0.80, 0.05 * (k % 2)), Vector3(0.9, 0, 0.3 * k), r)
	var rueda := TorusMesh.new(); rueda.inner_radius = 0.10; rueda.outer_radius = 0.18; rueda.rings = 14; rueda.ring_segments = 8
	_mi(rueda, Color(0.12, 0.12, 0.13), Vector3(0, 0.18, -0.55), Vector3(0, 0, PI * 0.5), r)
	for sx in [-1.0, 1.0]:
		_mi(_cyl(0.025, 1.3, 6), _madera(), Vector3(sx * 0.22, 0.45, 0.05), Vector3(PI * 0.5 - 0.25, 0, 0), r)
		_mi(_cyl(0.025, 0.42, 6), Color(0.25, 0.25, 0.28), Vector3(sx * 0.20, 0.22, 0.25), Vector3.ZERO, r)
	_cuerpo(r, Vector3(0.9, 0.9, 1.4), Vector3(0, 0.45, 0))


func _regadera(pos: Vector3, color: Color) -> void:
	var r := _raiz(pos, pos.x * 0.37)
	_mi(_cyl(0.16, 0.34, 14), color, Vector3(0, 0.17, 0), Vector3.ZERO, r)
	_mi(_cyl(0.025, 0.38, 6), color, Vector3(0.24, 0.30, 0), Vector3(0, 0, -0.9), r)
	_mi(_cyl(0.05, 0.05, 8), color.darkened(0.2), Vector3(0.39, 0.42, 0), Vector3(0, 0, -0.9), r)
	var asa := TorusMesh.new(); asa.inner_radius = 0.10; asa.outer_radius = 0.13; asa.rings = 12; asa.ring_segments = 6
	_mi(asa, color, Vector3(-0.02, 0.38, 0), Vector3(PI * 0.5, 0, 0), r)


func _jardinera(pos: Vector3, giro: float, petalos: Array, rng: RandomNumberGenerator) -> void:
	var r := _raiz(pos, giro)
	_mi(Build.panel_tablas_h(1.6, 0.34, 0.42, 3, 7), _madera(), Vector3(0, 0.17, 0), Vector3.ZERO, r)
	_mi(_box(Vector3(1.52, 0.04, 0.34)), Assets.soil_ridge_mat, Vector3(0, 0.33, 0), Vector3.ZERO, r)
	var hoja := SphereMesh.new(); hoja.radius = 0.12; hoja.height = 0.16; hoja.radial_segments = 8; hoja.rings = 4
	var flor := SphereMesh.new(); flor.radius = 0.075; flor.height = 0.11; flor.radial_segments = 8; flor.rings = 4
	for k in 7:
		var x := -0.62 + k * 0.205
		_mi(hoja, Color(0.24, 0.58, 0.24), Vector3(x, 0.40, rng.randf_range(-0.06, 0.06)), Vector3.ZERO, r)
		var c: Color = petalos[rng.randi() % petalos.size()]
		_mi(flor, c, Vector3(x + rng.randf_range(-0.04, 0.04), 0.52 + rng.randf() * 0.08, rng.randf_range(-0.08, 0.08)), Vector3.ZERO, r)
	_cuerpo(r, Vector3(1.6, 0.6, 0.42), Vector3(0, 0.3, 0))


func _banderines(a: Vector3, b: Vector3) -> void:
	var cols := [Color(0.95, 0.25, 0.25), Color(1.0, 0.80, 0.15), Color(0.25, 0.65, 0.95),
		Color(0.30, 0.75, 0.40), Color(0.95, 0.50, 0.80), Color(1.0, 0.55, 0.15)]
	var tramos := 16
	var cuerda := Color(0.95, 0.95, 0.92)
	var tri := PrismMesh.new(); tri.size = Vector3(0.36, 0.42, 0.02)
	for t in tramos:
		var p0 := a.lerp(b, float(t) / tramos)
		var p1 := a.lerp(b, float(t + 1) / tramos)
		var n := 6
		for k in n:
			var u := (k + 0.5) / n
			var p := p0.lerp(p1, u)
			var comba := 1.85 - sin(u * PI) * 0.35        # cuelga entre poste y poste
			_mi(tri, cols[(t * n + k) % cols.size()], Vector3(p.x, comba - 0.22, p.z), Vector3(0, 0, PI))
		var largo := p0.distance_to(p1)
		var mid := (p0 + p1) * 0.5
		_mi(_cyl(0.012, largo, 4), cuerda, Vector3(mid.x, 1.72, mid.z), Vector3(0, 0, PI * 0.5))
