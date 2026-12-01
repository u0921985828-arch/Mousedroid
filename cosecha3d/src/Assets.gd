extends Node
## Mallas, texturas y materiales generados en codigo. Autoload.
##
## Regla heredada del proyecto HTML: cero recursos externos. Aqui eso significa
## que no hay .glb ni .png en el proyecto; todo sale de SurfaceTool y de
## FastNoiseLite, y se cachea una sola vez.
##
## El punto 1 de la auditoria (texturas sin relieve, normal plano) se resuelve
## aqui: las normales son mapas de verdad hechos con NoiseTexture2D en modo
## as_normal_map, no flatNormal.

var carrot_mesh: ArrayMesh
var hole_mesh: Mesh
var ground_mat: StandardMaterial3D
var frame_mat_assigned: StandardMaterial3D
var frame_mat_done: StandardMaterial3D
var frame_mat_locked: StandardMaterial3D
var deposit_body_mat: StandardMaterial3D
var metal_mat: StandardMaterial3D
var plastic_mat: StandardMaterial3D
var brush_mat: StandardMaterial3D
var plastic_light_mat: StandardMaterial3D

const C_ROOT := Color(0.886, 0.404, 0.102)
const C_ROOT_DARK := Color(0.541, 0.235, 0.055)
const C_LEAF := Color(0.33, 0.60, 0.18)
const C_SOIL := Color(0.247, 0.192, 0.137)


func _ready() -> void:
	_build_materials()
	carrot_mesh = _build_carrot()
	hole_mesh = _build_hole()


# ---------------------------------------------------------------- texturas ---

## Ruido con relieve de verdad. bump_strength alto en el suelo para que los
## surcos se vean a ras de camara, que es donde mira el jugador.
func _noise(freq: float, seed_v: int, fractal := 4) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = fractal
	n.fractal_lacunarity = 2.1
	n.fractal_gain = 0.48
	return n


func _normal_tex(freq: float, seed_v: int, strength: float, size := 512) -> NoiseTexture2D:
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = strength
	t.generate_mipmaps = true
	t.noise = _noise(freq, seed_v)
	return t


func _albedo_tex(freq: float, seed_v: int, a: Color, b: Color, size := 512) -> NoiseTexture2D:
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = _noise(freq, seed_v)
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	g.add_point(0.45, a.lerp(b, 0.35))
	t.color_ramp = g
	return t


# --------------------------------------------------------------- materiales ---

func _build_materials() -> void:
	# Suelo: albedo de tierra con surcos y normal con relieve fuerte. Dos
	# escalas de ruido para que no se lea el patron desde arriba.
	ground_mat = StandardMaterial3D.new()
	ground_mat.albedo_texture = _albedo_tex(0.013, 11, Color(0.24, 0.155, 0.085), Color(0.44, 0.30, 0.165))
	ground_mat.normal_enabled = true
	ground_mat.normal_texture = _normal_tex(0.021, 23, 10.0)
	ground_mat.normal_scale = 1.35
	ground_mat.roughness = 0.94
	ground_mat.uv1_scale = Vector3(26, 26, 1)
	ground_mat.metallic = 0.0

	# Marcos de sector. Sin luz: son balizas, no superficies.
	frame_mat_assigned = _unshaded(Color(1.0, 0.70, 0.18), 0.85)
	frame_mat_done = _unshaded(Color(0.36, 0.90, 0.42), 0.70)
	frame_mat_locked = _unshaded(Color(0.70, 0.26, 0.22), 0.42)

	metal_mat = StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.62, 0.64, 0.67)
	metal_mat.metallic = 0.85
	metal_mat.metallic_specular = 0.6
	metal_mat.roughness = 0.34
	metal_mat.normal_enabled = true
	metal_mat.normal_texture = _normal_tex(0.09, 71, 2.0, 256)
	metal_mat.normal_scale = 0.35

	plastic_mat = StandardMaterial3D.new()
	plastic_mat.albedo_color = Color(0.16, 0.18, 0.20)
	plastic_mat.roughness = 0.52
	plastic_mat.metallic = 0.05
	plastic_mat.normal_enabled = true
	plastic_mat.normal_texture = _normal_tex(0.18, 97, 1.4, 256)
	plastic_mat.normal_scale = 0.28

	# Mango del cepillo: un cepillo de dientes negro no se lee como tal.
	plastic_light_mat = StandardMaterial3D.new()
	plastic_light_mat.albedo_color = Color(0.36, 0.68, 0.76)
	plastic_light_mat.roughness = 0.40
	plastic_light_mat.metallic = 0.0

	brush_mat = StandardMaterial3D.new()
	brush_mat.albedo_color = Color(0.92, 0.93, 0.90)
	brush_mat.roughness = 0.80

	deposit_body_mat = StandardMaterial3D.new()
	deposit_body_mat.albedo_color = Color(0.26, 0.30, 0.25)
	deposit_body_mat.metallic = 0.45
	deposit_body_mat.roughness = 0.46
	deposit_body_mat.normal_enabled = true
	deposit_body_mat.normal_texture = _normal_tex(0.07, 53, 3.0, 256)
	deposit_body_mat.normal_scale = 0.6

	# Dibujo animado: sombreado en escalones y contorno de tinta en lo que se
	# coge con la mano. El suelo y el cultivo solo cambian de sombreado.
	ground_mat.normal_enabled = false
	toon(ground_mat, 0.0)
	toon(metal_mat)
	toon(plastic_mat)
	toon(plastic_light_mat)
	toon(brush_mat)
	toon(deposit_body_mat)


## Acabado de dibujo animado: sombreado en escalones (sin degradado de luz) y,
## si outline > 0, contorno de tinta por casco invertido como next_pass.
func toon(m: StandardMaterial3D, outline := 0.022) -> StandardMaterial3D:
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.normal_enabled = false
	m.metallic = minf(m.metallic, 0.1)
	m.roughness = clampf(m.roughness, 0.6, 1.0)
	if outline > 0.0:
		var o := StandardMaterial3D.new()
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.albedo_color = Color(0.13, 0.08, 0.05)
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = outline
		m.next_pass = o
	return m


func _unshaded(c: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m


# ------------------------------------------------------------------ mallas ---

## Zanahoria: raiz conica con seis gajos (que es lo que le da silueta al
## girar) y tres hojas. Una sola malla con dos superficies, porque el
## MultiMesh dibuja todas las superficies de la malla que le des.
func _build_carrot() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()

	# --- superficie 0: la raiz
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 8
	var rings := 5
	var h := 0.26
	for r in rings:
		var t0 := float(r) / rings
		var t1 := float(r + 1) / rings
		var y0 := h * (1.0 - t0)
		var y1 := h * (1.0 - t1)
		# Perfil: gordo arriba, punta abajo, con un poco de barriga.
		var rad0 := 0.040 * pow(1.0 - t0, 0.58) * (1.0 + 0.10 * sin(t0 * PI))
		var rad1 := 0.040 * pow(1.0 - t1, 0.58) * (1.0 + 0.10 * sin(t1 * PI))
		for s in segs:
			var a0 := TAU * s / segs
			var a1 := TAU * (s + 1) / segs
			# Gajos: modula el radio por segmento para que no sea un cono liso.
			var g0 := 1.0 + 0.055 * cos(a0 * 3.0)
			var g1 := 1.0 + 0.055 * cos(a1 * 3.0)
			var p00 := Vector3(cos(a0) * rad0 * g0, y0, sin(a0) * rad0 * g0)
			var p10 := Vector3(cos(a1) * rad0 * g1, y0, sin(a1) * rad0 * g1)
			var p01 := Vector3(cos(a0) * rad1 * g0, y1, sin(a0) * rad1 * g0)
			var p11 := Vector3(cos(a1) * rad1 * g1, y1, sin(a1) * rad1 * g1)
			var shade := C_ROOT.lerp(C_ROOT_DARK, t0 * 0.75)
			_tri(st, p00, p01, p11, shade, Vector2(float(s) / segs, t0))
			_tri(st, p00, p11, p10, shade, Vector2(float(s) / segs, t0))
	# Tapa de arriba, plana.
	var top := Vector3(0, h, 0)
	for s in segs:
		var a0 := TAU * s / segs
		var a1 := TAU * (s + 1) / segs
		var rr := 0.040
		_tri(st, top,
			Vector3(cos(a1) * rr, h, sin(a1) * rr),
			Vector3(cos(a0) * rr, h, sin(a0) * rr),
			C_ROOT_DARK.darkened(0.30), Vector2(0.5, 0.0))
	st.generate_normals()
	st.generate_tangents()
	mesh = st.commit()

	# --- superficie 1: las hojas
	var sl := SurfaceTool.new()
	sl.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var dir := Vector3(cos(a), 0, sin(a))
		var tip := Vector3(0, h, 0) + dir * 0.075 + Vector3(0, 0.255, 0)
		var base_l := Vector3(0, h - 0.01, 0) + dir.rotated(Vector3.UP, 0.5) * 0.022
		var base_r := Vector3(0, h - 0.01, 0) + dir.rotated(Vector3.UP, -0.5) * 0.022
		var mid := (tip + Vector3(0, h, 0)) * 0.5 + dir * 0.03
		var cl := C_LEAF.lerp(Color(0.34, 0.56, 0.18), float(i) / 4.0)
		_tri(sl, base_l, mid, base_r, cl.darkened(0.15), Vector2(0, 0))
		_tri(sl, base_l, tip, mid, cl, Vector2(0, 0))
		_tri(sl, mid, tip, base_r, cl, Vector2(0, 0))
	sl.generate_normals()
	sl.commit(mesh)

	var root_m := StandardMaterial3D.new()
	root_m.vertex_color_use_as_albedo = true
	root_m.roughness = 0.70
	root_m.normal_enabled = true
	root_m.normal_texture = _normal_tex(0.35, 7, 1.8, 256)
	root_m.normal_scale = 0.55
	toon(root_m, 0.0)
	mesh.surface_set_material(0, root_m)

	var leaf_m := StandardMaterial3D.new()
	leaf_m.vertex_color_use_as_albedo = true
	leaf_m.roughness = 0.62
	leaf_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	toon(leaf_m, 0.0)
	mesh.surface_set_material(1, leaf_m)
	return mesh


## Hueco que queda al arrancar una zanahoria. Un disco plano, oscuro: lo que
## hace visible el progreso del sector sin tener que mirar el porcentaje.
func _build_hole() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	var c := Vector3(0, 0, 0)
	for s in segs:
		var a0 := TAU * s / segs
		var a1 := TAU * (s + 1) / segs
		var r := 0.085
		_tri(st, c,
			Vector3(cos(a0) * r, 0, sin(a0) * r),
			Vector3(cos(a1) * r, 0, sin(a1) * r),
			Color(0.09, 0.07, 0.05), Vector2(0.5, 0.5))
	st.generate_normals()
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.surface_set_material(0, mat)
	return m


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uv: Vector2) -> void:
	for v: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_uv(uv)
		st.add_vertex(v)
