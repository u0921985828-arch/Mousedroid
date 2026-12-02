extends RefCounted
## Mano de una sola malla. Palma, cuatro dedos y pulgar son tubos lofteados
## (anillos elipticos a lo largo de una curva) con el radio cambiando poco a
## poco: no hay bolas ni capsulas pegadas, y las normales salen del propio
## anillo, asi que el sombreado es continuo. Los dedos se doblan moviendo la
## curva, y la malla se reescribe en sitio: unos cientos de vertices.
##
## Convenio de la mano abierta: el dedo largo apunta a -Z, la palma mira
## abajo (-Y), el pulgar queda a la izquierda (-X).

const SEG := 12                         ## lados de cada anillo
const SUB := 3                          ## anillos por falange

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


# ---------------------------------------------------------------- tubos ---

static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## est: [[pos, rx, ry], ...]. Se resuelve a anillos de forma suave (Catmull-Rom)
## y se cierran los extremos con media esfera.
func tubo(est: Array, ref: Vector3, c0: Color, c1: Color, sub := SUB, tapa_ini := false) -> void:
	var pts: Array = []
	var m := est.size()
	for k in m - 1:
		var p0: Vector3 = est[maxi(k - 1, 0)][0]
		var p1: Vector3 = est[k][0]
		var p2: Vector3 = est[k + 1][0]
		var p3: Vector3 = est[mini(k + 2, m - 1)][0]
		for s in sub:
			var t := float(s) / sub
			var rx := lerpf(float(est[k][1]), float(est[k + 1][1]), t)
			var ry := lerpf(float(est[k][2]), float(est[k + 1][2]), t)
			pts.append([_cr(p0, p1, p2, p3, t), rx, ry])
	pts.append([est[m - 1][0], est[m - 1][1], est[m - 1][2]])
	# Tapa del final: media esfera en cuatro pasos, hacia donde apunta la curva.
	var n := pts.size()
	var tf: Vector3 = ((pts[n - 1][0] as Vector3) - (pts[n - 2][0] as Vector3)).normalized()
	var rf: float = (float(pts[n - 1][1]) + float(pts[n - 1][2])) * 0.5
	for a in [0.50, 0.95, 1.30, 1.50]:
		pts.append([(pts[n - 1][0] as Vector3) + tf * rf * sin(a), float(pts[n - 1][1]) * cos(a), float(pts[n - 1][2]) * cos(a)])
	if tapa_ini:
		var ti: Vector3 = ((pts[0][0] as Vector3) - (pts[1][0] as Vector3)).normalized()
		var ri: float = (float(pts[0][1]) + float(pts[0][2])) * 0.5
		for a in [0.50, 0.95, 1.30, 1.50]:
			pts.push_front([(pts[0][0] as Vector3) + ti * ri * sin(a), float(pts[0][1]) * cos(a), float(pts[0][2]) * cos(a)])
		# push_front los puso del reves: del exterior hacia dentro; se reordenan.
		var cab: Array = pts.slice(0, 4)
		cab.reverse()
		for q in 4:
			pts[q] = cab[q]
	var total := pts.size()
	var base := _v.size()
	for r in total:
		var p: Vector3 = pts[r][0]
		var t: Vector3
		if r == 0:
			t = ((pts[1][0] as Vector3) - p)
		elif r == total - 1:
			t = (p - (pts[r - 1][0] as Vector3))
		else:
			t = ((pts[r + 1][0] as Vector3) - (pts[r - 1][0] as Vector3))
		t = t.normalized()
		var v := (ref - t * ref.dot(t))
		if v.length() < 0.05:
			v = (Vector3.RIGHT - t * Vector3.RIGHT.dot(t))
		v = v.normalized()
		var u := v.cross(t).normalized()
		var rx: float = maxf(float(pts[r][1]), 0.0006)
		var ry: float = maxf(float(pts[r][2]), 0.0006)
		var col := c0.lerp(c1, float(r) / (total - 1))
		for k in SEG:
			var th := TAU * k / SEG
			var cu := cos(th)
			var sv := sin(th)
			_v.append(p + u * (cu * rx) + v * (sv * ry))
			_n.append((u * (cu / rx) + v * (sv / ry)).normalized())
			_c.append(col)
	for r in total - 1:
		for k in SEG:
			var a := base + r * SEG + k
			var b := base + r * SEG + (k + 1) % SEG
			var c := base + (r + 1) * SEG + k
			var d := base + (r + 1) * SEG + (k + 1) % SEG
			_i.append_array([a, c, b, b, c, d])


# ----------------------------------------------------------- mano abierta ---

## curl 0 = relajada y abierta, 1 = dedos cerrados sobre la palma.
static func abierta(malla: ArrayMesh, curl: float) -> void:
	var m = load("res://src/Mano.gd").new()
	m._abierta(curl)
	m._volcar(malla)


func _volcar(malla: ArrayMesh) -> void:
	malla.clear_surfaces()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_INDEX] = _i
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


func _abierta(curl: float) -> void:
	var blanco := Color(1, 1, 1)
	var yema := Color(1.0, 0.93, 0.92)
	# Palma: del puño de la muñeca a los nudillos, mas ancha y plana al final.
	tubo([
		[Vector3(0.002, -0.001, 0.012), 0.0255, 0.0125],
		[Vector3(0.002, -0.001, -0.014), 0.0330, 0.0138],
		[Vector3(0.002, -0.001, -0.040), 0.0395, 0.0132],
		[Vector3(0.002, -0.001, -0.064), 0.0432, 0.0122],
		[Vector3(0.002, -0.001, -0.080), 0.0442, 0.0110],
	], Vector3.UP, blanco, blanco, 2, true)
	# Dedos: indice, corazon, anular, menique.
	var xs := [-0.0318, -0.0106, 0.0106, 0.0318]
	var zs := [-0.080, -0.083, -0.080, -0.075]
	var largo := [[0.040, 0.024, 0.020], [0.044, 0.027, 0.021], [0.041, 0.025, 0.020], [0.032, 0.019, 0.017]]
	var abre := [-0.17, -0.05, 0.07, 0.22]
	var curva := [0.13, 0.15, 0.18, 0.22]            # postura relajada (rad por falange)
	var radios := [[0.0100, 0.0092], [0.0089, 0.0083], [0.0079, 0.0073], [0.0069, 0.0063]]
	for f in 4:
		var k := Vector3(xs[f], -0.002, zs[f])
		var ang := 0.10                                # el nudillo ya baja un poco
		var est: Array = []
		var dir0 := Vector3(sin(float(abre[f])), 0.0, -cos(float(abre[f])))
		est.append([k - dir0 * 0.016, float(radios[0][0]) * 1.04, float(radios[0][1]) * 1.04])
		est.append([k, float(radios[0][0]), float(radios[0][1])])
		var p := k
		for j in 3:
			# Cada falange dobla mas que la anterior; curl cierra el puño.
			ang += float(curva[f]) * (0.8 + 0.5 * j) + curl * (0.55 + 0.45 * j) * (1.0 + 0.15 * f)
			var d := Vector3(sin(float(abre[f])) * cos(ang), -sin(ang), -cos(float(abre[f])) * cos(ang)).normalized()
			p += d * float(largo[f][j])
			est.append([p, float(radios[j + 1][0]), float(radios[j + 1][1])])
		tubo(est, Vector3.UP, blanco, yema, 3)
	# Pulgar: de la base de la palma, hacia fuera y delante, con su almohadilla.
	var g := curl * 0.55
	var pul := [
		[Vector3(-0.018, -0.006, 0.000), 0.0165, 0.0130],
		[Vector3(-0.033, -0.011, -0.014), 0.0138, 0.0116],
		[Vector3(-0.047 + g * 0.02, -0.014, -0.034 + g * 0.01), 0.0118, 0.0102],
		[Vector3(-0.056 + g * 0.05, -0.017 - g * 0.004, -0.054 + g * 0.02), 0.0104, 0.0092],
		[Vector3(-0.060 + g * 0.09, -0.021 - g * 0.010, -0.070 + g * 0.04), 0.0094, 0.0084],
		[Vector3(-0.060 + g * 0.12, -0.026 - g * 0.014, -0.081 + g * 0.06), 0.0086, 0.0078],
	]
	tubo(pul, Vector3.UP, blanco, yema, 3, true)


# ------------------------------------------------------------------- puno ---

## Puño cerrado sobre un mango que corre por Z, centrado en el origen. Misma
## geometria que antes (dedos por la izquierda, pulgar desde la derecha) pero
## en tubos continuos.
static func puno(malla: ArrayMesh) -> void:
	var m = load("res://src/Mano.gd").new()
	m._puno()
	m._volcar(malla)


func _puno() -> void:
	var blanco := Color(1, 1, 1)
	var yema := Color(1.0, 0.93, 0.92)
	for f in 4:
		var z := -0.027 + f * 0.018
		var r0 := 0.0098 - 0.0004 * f
		tubo([
			[Vector3(-0.010, 0.036, z), r0 * 1.04, r0 * 1.04],
			[Vector3(-0.016, 0.034, z), r0, r0],
			[Vector3(-0.032, 0.008, z), r0 * 0.90, r0 * 0.90],
			[Vector3(-0.020, -0.020, z + 0.002), r0 * 0.80, r0 * 0.80],
			[Vector3(0.002, -0.027, z + 0.002), r0 * 0.70, r0 * 0.70],
		], Vector3(0, 0, 1), blanco, yema, 3)
	# Dorso de la mano, sobre el mango.
	tubo([
		[Vector3(0.012, 0.034, -0.040), 0.0180, 0.0120],
		[Vector3(0.008, 0.034, -0.014), 0.0220, 0.0132],
		[Vector3(0.006, 0.032, 0.020), 0.0230, 0.0128],
		[Vector3(0.008, 0.032, 0.044), 0.0200, 0.0115],
	], Vector3(0, 1, 0), blanco, blanco, 2, true)
	tubo([
		[Vector3(0.026, 0.020, 0.036), 0.0125, 0.0125],
		[Vector3(0.030, 0.006, 0.020), 0.0115, 0.0115],
		[Vector3(0.020, -0.012, 0.000), 0.0105, 0.0105],
		[Vector3(0.006, -0.023, -0.016), 0.0092, 0.0092],
	], Vector3(0, 0, 1), blanco, yema, 3)
