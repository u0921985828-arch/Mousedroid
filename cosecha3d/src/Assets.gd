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

const Build := preload("res://src/Build.gd")

var carrot_mesh: ArrayMesh
var _cultivo_aplicado := 0
var carrot_loose_mesh: ArrayMesh   ## la misma raiz sin hojas en pie: para pilas
## La plantada, pero barata, para los sectores que estan de lejos. El campo son
## 11 340 piezas: a 162 triangulos cada una eran 1,94 M por cuadro, y a mas de
## 26 m lo unico que se lee es la mancha verde del penacho.
var carrot_far_mesh: ArrayMesh
var hole_mesh: Mesh
var ridge_mesh: Mesh               ## lomo del surco, unitario (ver Build.lomo)
var ground_mat: StandardMaterial3D
var meadow_mat: StandardMaterial3D
var frame_mat_assigned: StandardMaterial3D
var frame_mat_done: StandardMaterial3D
var frame_mat_locked: StandardMaterial3D
var deposit_body_mat: StandardMaterial3D
var metal_mat: StandardMaterial3D
var plastic_mat: StandardMaterial3D
var brush_mat: StandardMaterial3D
var plastic_light_mat: StandardMaterial3D

## Materiales de obra: los que usan Build, el granero, las maquinas y las
## plantas de procesado. Todos leen el color del vertice, porque las piezas de
## Build traen su variacion de tono dentro de la malla.
var wood_mat: StandardMaterial3D        ## tabla pintada de blanco roto
var wood_warm_mat: StandardMaterial3D   ## madera natural: cajones y estantes
var concrete_mat: StandardMaterial3D    ## zocalo y solera
var galv_mat: StandardMaterial3D        ## chapa galvanizada del tejado
var steel_dark_mat: StandardMaterial3D  ## perfiles, carriles y herrajes
var rubber_mat: StandardMaterial3D      ## goma de cintas y ruedas
var soil_ridge_mat: StandardMaterial3D
var tela_normal: NoiseTexture2D          ## trama fina comun: ropa, paja, saco
var _pinturas := {}  ## tierra removida del caballon

const C_ROOT := Color(0.886, 0.404, 0.102)
const C_ROOT_DARK := Color(0.541, 0.235, 0.055)
const C_LEAF := Color(0.33, 0.60, 0.18)
const C_SOIL := Color(0.247, 0.192, 0.137)


func _ready() -> void:
	_build_materials()
	carrot_mesh = _build_carrot(true)
	carrot_loose_mesh = _build_carrot(false)
	carrot_far_mesh = _build_carrot(true, true)
	hole_mesh = _build_hole()
	ridge_mesh = Build.lomo()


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
	# Estilo limpio de superficie trabajada (referencia: Moon Sweepers): tierra
	# clara y uniforme, poco contraste en el albedo y el relieve en el normal
	# fino, para que lo que dibuje la luz sean las sombras largas y nitidas del
	# sol bajo, no manchas de camuflaje en la textura.
	ground_mat = StandardMaterial3D.new()
	# Marron ocre (tono ~34 grados), no terracota: con el rojo tan por encima
	# del verde, el ACES y la niebla azulada lo dejaban rosa salmon al fondo.
	# 1024 px por cada 8 m (128 px/m): a 512 la tierra a los pies se veia
	# borrosa. La frecuencia va a la mitad para que el dibujo sea el mismo.
	ground_mat.albedo_texture = _albedo_tex(0.0045, 11, Color(0.40, 0.30, 0.18), Color(0.50, 0.385, 0.235), 1024)
	ground_mat.normal_enabled = true
	ground_mat.normal_texture = _normal_tex(0.0275, 23, 5.0, 1024)
	ground_mat.normal_scale = 0.7
	ground_mat.roughness = 0.96
	ground_mat.uv1_scale = Vector3(26, 26, 1)
	ground_mat.metallic = 0.0

	# Pradera de fuera de la valla: verde vivo con manchas de sol y sombra.
	# Contrasta con la tierra trabajada y enmarca la finca.
	meadow_mat = StandardMaterial3D.new()
	meadow_mat.albedo_texture = _albedo_tex(0.011, 41, Color(0.20, 0.42, 0.10), Color(0.46, 0.68, 0.20))
	meadow_mat.normal_enabled = true
	meadow_mat.normal_texture = ground_mat.normal_texture
	meadow_mat.normal_scale = 0.35
	meadow_mat.roughness = 0.9
	meadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	meadow_mat.uv1_triplanar = true
	meadow_mat.uv1_world_triplanar = true
	meadow_mat.uv1_scale = Vector3.ONE * 0.045
	acabado(meadow_mat)

	# Marcos de sector. Sin luz: son balizas, no superficies.
	frame_mat_assigned = _unshaded(Color(1.0, 0.70, 0.18), 0.85)
	frame_mat_done = _unshaded(Color(0.36, 0.90, 0.42), 0.70)
	frame_mat_locked = _unshaded(Color(0.70, 0.26, 0.22), 0.42)

	# Acero cepillado claro: refleja el cielo, no se queda gris muerto.
	metal_mat = StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.78, 0.80, 0.83)
	metal_mat.metallic = 0.40
	metal_mat.metallic_specular = 0.5
	metal_mat.roughness = 0.42
	metal_mat.normal_enabled = true
	metal_mat.normal_texture = _normal_tex(0.09, 71, 2.0, 256)
	metal_mat.normal_scale = 0.20

	# Carcasa: plastico blanco de equipo, el color base de toda la maquinaria.
	plastic_mat = StandardMaterial3D.new()
	plastic_mat.albedo_color = Color(0.80, 0.81, 0.82)
	plastic_mat.roughness = 0.38
	plastic_mat.metallic = 0.0
	plastic_mat.clearcoat_enabled = true
	plastic_mat.clearcoat = 0.4
	plastic_mat.clearcoat_roughness = 0.3

	# Acento: el naranja de seguridad que marca lo que se agarra.
	plastic_light_mat = StandardMaterial3D.new()
	plastic_light_mat.albedo_color = Color(0.96, 0.45, 0.10)
	plastic_light_mat.roughness = 0.40
	plastic_light_mat.metallic = 0.0

	brush_mat = StandardMaterial3D.new()
	brush_mat.albedo_color = Color(0.94, 0.95, 0.93)
	brush_mat.roughness = 0.80

	deposit_body_mat = StandardMaterial3D.new()
	deposit_body_mat.albedo_color = Color(0.90, 0.91, 0.92)
	deposit_body_mat.metallic = 0.0
	deposit_body_mat.roughness = 0.45

	_build_obra()

	for m: StandardMaterial3D in [ground_mat, metal_mat, plastic_mat, plastic_light_mat, brush_mat, deposit_body_mat]:
		acabado(m)


## Materiales de obra. Un edificio convence cuando cada pieza tiene el acabado
## que le toca: la tabla pintada reseca, la chapa con brillo largo y frio, el
## hormigon mate y sucio, el herraje oscuro. Si todo lleva el mismo plastico
## blanco, por muchas piezas que tenga parece una maqueta de un solo material.
func _build_obra() -> void:
	wood_mat = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.82, 0.80, 0.76)
	wood_mat.vertex_color_use_as_albedo = true
	wood_mat.roughness = 0.78
	wood_mat.metallic_specular = 0.25
	wood_mat.metallic = 0.0
	wood_mat.normal_enabled = true
	# Veta fina y alargada: la misma textura del suelo estirada en una direccion.
	wood_mat.normal_texture = _normal_tex(0.20, 41, 1.4, 256)
	wood_mat.normal_scale = 0.28
	wood_mat.uv1_scale = Vector3(1, 7, 1)

	wood_warm_mat = StandardMaterial3D.new()
	wood_warm_mat.albedo_color = Color(0.705, 0.555, 0.360)
	wood_warm_mat.vertex_color_use_as_albedo = true
	wood_warm_mat.roughness = 0.84
	wood_warm_mat.normal_enabled = true
	wood_warm_mat.normal_texture = wood_mat.normal_texture
	wood_warm_mat.normal_scale = 0.35
	wood_warm_mat.uv1_scale = Vector3(1, 7, 1)

	concrete_mat = StandardMaterial3D.new()
	concrete_mat.albedo_color = Color(0.47, 0.44, 0.40)
	concrete_mat.vertex_color_use_as_albedo = true
	concrete_mat.roughness = 0.92
	# Sin esto el suelo de dentro refleja el cielo a ras y sale lila.
	concrete_mat.metallic_specular = 0.12
	concrete_mat.normal_enabled = true
	concrete_mat.normal_texture = _normal_tex(0.14, 53, 2.2, 256)
	concrete_mat.normal_scale = 0.45

	# Chapa: metalica de verdad, pero rugosa. Con roughness bajo el tejado se
	# volvia un espejo del cielo y el granero flotaba.
	galv_mat = StandardMaterial3D.new()
	galv_mat.albedo_color = Color(0.370, 0.400, 0.450)
	galv_mat.vertex_color_use_as_albedo = true
	galv_mat.metallic = 0.65
	galv_mat.metallic_specular = 0.55
	galv_mat.roughness = 0.46
	galv_mat.normal_enabled = true
	galv_mat.normal_texture = _normal_tex(0.30, 67, 1.2, 256)
	galv_mat.normal_scale = 0.18

	steel_dark_mat = StandardMaterial3D.new()
	steel_dark_mat.albedo_color = Color(0.205, 0.220, 0.245)
	steel_dark_mat.vertex_color_use_as_albedo = true
	steel_dark_mat.metallic = 0.55
	steel_dark_mat.roughness = 0.62

	rubber_mat = StandardMaterial3D.new()
	rubber_mat.albedo_color = Color(0.115, 0.120, 0.130)
	rubber_mat.vertex_color_use_as_albedo = true
	rubber_mat.roughness = 0.95
	rubber_mat.metallic = 0.0

	# Tierra del caballon: la misma del campo pero mas oscura y saturada, que es
	# como se ve la tierra recien removida al lado de la seca.
	soil_ridge_mat = StandardMaterial3D.new()
	soil_ridge_mat.albedo_texture = ground_mat.albedo_texture
	soil_ridge_mat.albedo_color = Color(0.86, 0.70, 0.55)
	soil_ridge_mat.vertex_color_use_as_albedo = true
	soil_ridge_mat.normal_enabled = true
	soil_ridge_mat.normal_texture = ground_mat.normal_texture
	soil_ridge_mat.normal_scale = 0.9
	soil_ridge_mat.roughness = 0.97
	# Mapeo en coordenadas de mundo: el lomo no tiene UV y asi la tierra del
	# caballon casa con la del suelo de al lado (8 m por repeticion, como el).
	soil_ridge_mat.uv1_triplanar = true
	soil_ridge_mat.uv1_world_triplanar = true
	soil_ridge_mat.uv1_scale = Vector3.ONE * 0.124

	for m: StandardMaterial3D in [wood_mat, wood_warm_mat, concrete_mat, galv_mat, steel_dark_mat, rubber_mat, soil_ridge_mat]:
		acabado(m)


## Acabado limpio: luz suave (Burley) y brillo GGX, sin escalones ni contorno
## de tinta. Las piezas se separan por la luz y la sombra, no por una raya.
## Conserva el normal map si lo hay: el relieve fino es parte del estilo.
func acabado(m: StandardMaterial3D) -> StandardMaterial3D:
	# Filtrado anisotropo (nivel en project.godot): el suelo se mira siempre a
	# ras, y sin esto los surcos lejanos se emborronaban en rayas.
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.next_pass = null
	return m


var _mota: GradientTexture2D

## Punto redondo de borde suave para motas y polen (antes eran quads lisos:
## cuadrados).
func mota_tex() -> GradientTexture2D:
	if _mota == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_mota = GradientTexture2D.new()
		_mota.gradient = g
		_mota.fill = GradientTexture2D.FILL_RADIAL
		_mota.fill_from = Vector2(0.5, 0.5)
		_mota.fill_to = Vector2(1.0, 0.5)
		_mota.width = 32
		_mota.height = 32
	return _mota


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

## Cambia el cultivo en vivo: las dos mallas se rehacen EN SITIO, asi cada
## MultiMesh (campo, pilas, palots, vuelos) que ya las tiene las ve cambiar sin
## que nadie tenga que volver a asignarlas.
func aplicar_cultivo(i: int) -> void:
	if i == _cultivo_aplicado or carrot_mesh == null:
		return
	_cultivo_aplicado = i
	var c: Dictionary = Cfg.CULTIVOS[clampi(i, 0, Cfg.CULTIVOS.size() - 1)]
	_volcar(carrot_mesh, _forma_cultivo(c, true))
	_volcar(carrot_loose_mesh, _forma_cultivo(c, false))
	_volcar(carrot_far_mesh, _forma_lejos(c))


func _forma_cultivo(c: Dictionary, en_pie: bool) -> ArrayMesh:
	if String(c["forma"]) == "raiz":
		return _build_carrot(en_pie)
	return (preload("res://src/Cultivos.gd") as GDScript).construir(c, en_pie)


## La version de lejos. Las formas de `Cultivos.gd` no tienen una propia, asi
## que se les da la cosechada, que ya es la barata de las dos.
func _forma_lejos(c: Dictionary) -> ArrayMesh:
	if String(c["forma"]) == "raiz":
		return _build_carrot(true, true)
	return (preload("res://src/Cultivos.gd") as GDScript).construir(c, false)


func _volcar(dest: ArrayMesh, src: ArrayMesh) -> void:
	dest.clear_surfaces()
	for k in src.get_surface_count():
		dest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(k))
		dest.surface_set_material(k, src.surface_get_material(k))


## Zanahoria. Raiz conica con gajos y anillos de crecimiento, y un penacho de
## hojas curvadas. Una sola malla con dos superficies, porque el MultiMesh
## dibuja todas las superficies de la malla que le des.
##
## `en_pie` manda en el penacho: la que esta plantada lleva las hojas enteras
## (es lo unico que se ve de ella desde lejos, asi que es donde hay que gastar
## los triangulos), y la cosechada lleva el penacho cortado a dos dedos, como
## sale de verdad del campo. Por eso hay dos mallas y no una.
func _build_carrot(en_pie := true, lejos := false) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()

	# --- superficie 0: la raiz
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# La suelta va a cientos en el granero: menos caras, que a esa distancia y
	# tumbada en un monton nadie las cuenta.
	var segs := 8 if en_pie else 6
	var rings := 7 if en_pie else 4
	if lejos:
		# Un prisma de cinco caras y dos anillos: 25 triangulos de raiz contra
		# 120. El contorno aguanta porque `_raiz` sigue dando el perfil.
		segs = 5
		rings = 2
	var h := 0.26
	for r in rings:
		var t0 := float(r) / rings
		var t1 := float(r + 1) / rings
		var y0 := h * (1.0 - t0)
		var y1 := h * (1.0 - t1)
		for s in segs:
			var a0 := TAU * s / segs
			var a1 := TAU * (s + 1) / segs
			var p00 := _raiz(a0, t0)
			var p10 := _raiz(a1, t0)
			var p01 := _raiz(a0, t1)
			var p11 := _raiz(a1, t1)
			p00.y = y0; p10.y = y0; p01.y = y1; p11.y = y1
			# Mas oscura hacia la punta y con un anillo tenue cada dos filas:
			# los cercos transversales son lo que la hace una raiz y no un cono.
			var cerco := 0.06 * (1.0 if r % 2 == 0 else 0.0)
			var shade := C_ROOT.lerp(C_ROOT_DARK, t0 * 0.75).darkened(cerco)
			_tri(st, p00, p01, p11, shade, Vector2(float(s) / segs, t0))
			_tri(st, p00, p11, p10, shade, Vector2(float(s) / segs, t0))
	# Hombro: tapa ligeramente abombada con el corazon mas claro.
	var top := Vector3(0, h + 0.012, 0)
	for s in segs:
		var a0 := TAU * s / segs
		var a1 := TAU * (s + 1) / segs
		var q0 := _raiz(a0, 0.0); q0.y = h
		var q1 := _raiz(a1, 0.0); q1.y = h
		_tri(st, top, q1, q0, C_ROOT.lightened(0.12), Vector2(0.5, 0.0))
	st.generate_normals()
	st.generate_tangents()
	mesh = st.commit()

	# --- superficie 1: el penacho
	var sl := SurfaceTool.new()
	sl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var briznas := 7 if en_pie else 5
	var largo := 0.30 if en_pie else 0.055
	if lejos:
		briznas = 4
	for i in briznas:
		var a := TAU * i / briznas + 0.4
		var dir := Vector3(cos(a), 0, sin(a))
		# Abanico: cada brizna sale mas abierta que la anterior y se arquea.
		var abre := 0.22 + 0.30 * float(i % 3) / 2.0
		var ancho := 0.026 if en_pie else 0.020
		# Mas ancha y de un tramo: de lejos cuenta el area verde, no la curva.
		if lejos:
			ancho = 0.040
		var cl := C_LEAF.lerp(Color(0.26, 0.50, 0.14), float(i % 3) / 2.0)
		var prev_l := Vector3(0, h - 0.01, 0) + dir.rotated(Vector3.UP, 0.55) * ancho
		var prev_r := Vector3(0, h - 0.01, 0) + dir.rotated(Vector3.UP, -0.55) * ancho
		var tramos := 3 if en_pie else 1
		if lejos:
			tramos = 1
		for k in tramos:
			var t1 := float(k + 1) / tramos
			# Arco: sube y se va abriendo, y estrecha hacia la punta.
			var curva := dir * abre * t1 * t1 * largo
			var centro := Vector3(0, h - 0.01 + largo * sin(t1 * PI * 0.5), 0) + curva
			var w := ancho * (1.0 - 0.78 * t1)
			var nl := centro + dir.rotated(Vector3.UP, 0.55) * w
			var nr := centro + dir.rotated(Vector3.UP, -0.55) * w
			var c0 := cl.darkened(0.20 * (1.0 - t1))
			var c1 := cl.lightened(0.10 * t1)
			_tri(sl, prev_l, nl, nr, c0, Vector2(0, 0))
			_tri(sl, prev_l, nr, prev_r, c1, Vector2(0, 0))
			prev_l = nl
			prev_r = nr
	sl.generate_normals()
	sl.commit(mesh)

	var root_m := StandardMaterial3D.new()
	root_m.vertex_color_use_as_albedo = true
	root_m.roughness = 0.55
	# De lejos el mapa de normales no se ve y es una muestra de textura por
	# pixel en 11 000 piezas.
	root_m.normal_enabled = not lejos
	if not lejos:
		root_m.normal_texture = _normal_tex(0.35, 7, 1.8, 256)
		root_m.normal_scale = 0.55
	acabado(root_m)
	mesh.surface_set_material(0, root_m)

	var leaf_m := StandardMaterial3D.new()
	leaf_m.vertex_color_use_as_albedo = true
	leaf_m.roughness = 0.62
	leaf_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	acabado(leaf_m)
	mesh.surface_set_material(1, leaf_m)
	return mesh


## Un punto del perfil de la raiz. `t` va de 0 (hombro) a 1 (punta).
## Separado porque lo usan la pared y la tapa, y porque el perfil es lo que
## distingue una zanahoria de un cono naranja: hombro ancho, barriga, punta
## fina, seis gajos a lo largo y una torcedura leve.
func _raiz(a: float, t: float) -> Vector3:
	var rad := 0.042 * pow(1.0 - t, 0.55) * (1.0 + 0.12 * sin(t * PI))
	var gajo := 1.0 + 0.055 * cos(a * 3.0)
	var tuerce := Vector3(0.030, 0.0, 0.012) * t * t
	return Vector3(cos(a) * rad * gajo, 0.0, sin(a) * rad * gajo) + tuerce


## Hueco que deja la recoleccion. No un disco negro pegado al suelo, sino un
## cuenco: un reborde de tierra levantada alrededor y el fondo hundido y en
## sombra. El progreso del sector se lee de un vistazo sin mirar el porcentaje,
## y de cerca parece lo que es, tierra removida.
func _build_hole() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	var fondo := Color(0.115, 0.086, 0.055)
	var pared := Color(0.225, 0.172, 0.118)
	var borde := Color(0.455, 0.355, 0.235)
	var r_in := 0.052
	var r_out := 0.098
	for s in segs:
		var a0 := TAU * s / segs
		var a1 := TAU * (s + 1) / segs
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		# Reborde irregular: la tierra no sale de la pala en circulo perfecto.
		var k0 := 1.0 + 0.16 * sin(a0 * 3.0 + 1.1)
		var k1 := 1.0 + 0.16 * sin(a1 * 3.0 + 1.1)
		var hondo := Vector3(0, -0.038, 0)
		var alto0 := Vector3(0, 0.020 * k0, 0)
		var alto1 := Vector3(0, 0.020 * k1, 0)
		# Fondo del cuenco.
		_tri(st, hondo, d0 * r_in + hondo * 0.55, d1 * r_in + hondo * 0.55, fondo, Vector2(0.5, 0.5))
		# Pared interior, del fondo al labio.
		_tri(st, d0 * r_in + hondo * 0.55, d0 * r_out * k0 + alto0, d1 * r_out * k1 + alto1, pared, Vector2(0.5, 0.5))
		_tri(st, d0 * r_in + hondo * 0.55, d1 * r_out * k1 + alto1, d1 * r_in + hondo * 0.55, pared, Vector2(0.5, 0.5))
		# Caballete de tierra sacada, del labio hacia fuera hasta el suelo.
		_tri(st, d0 * r_out * k0 + alto0, d0 * r_out * 1.42 * k0, d1 * r_out * 1.42 * k1, borde, Vector2(0.5, 0.5))
		_tri(st, d0 * r_out * k0 + alto0, d1 * r_out * 1.42 * k1, d1 * r_out * k1 + alto1, borde, Vector2(0.5, 0.5))
	st.generate_normals()
	st.generate_tangents()
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.normal_enabled = true
	mat.normal_texture = _normal_tex(0.5, 29, 2.4, 128)
	mat.normal_scale = 0.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	acabado(mat)
	m.surface_set_material(0, mat)
	return m


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uv: Vector2) -> void:
	for v: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_uv(uv)
		st.add_vertex(v)


# --------------------------------------------------------- acabados comunes ---
# Un mismo lenguaje para todo lo que no es edificio: lo pintado (carretillas,
# regaderas, jardineras) comparte el grano fino del metal, y lo textil (mangas,
# guantes, ropa del espantapajaros, paja) comparte una trama. Antes cada pieza
# era un color liso sin superficie y no casaba con la madera y la chapa.

## Superficie pintada de un color. Cacheada por color: piezas iguales, un material.
func pintura(c: Color, rough := 0.55) -> StandardMaterial3D:
	var key := "%s|%s" % [c.to_html(), rough]
	if not _pinturas.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.vertex_color_use_as_albedo = true
		m.roughness = rough
		m.normal_enabled = true
		m.normal_texture = metal_mat.normal_texture
		m.normal_scale = 0.18
		_pinturas[key] = acabado(m)
	return _pinturas[key]


## Tejido o fibra. propio = material nuevo (para recolorearlo en vivo, como la
## ropa del personaje); si no, cacheado por color.
func tela(c: Color, propio := false) -> StandardMaterial3D:
	var key := "tela|%s" % c.to_html()
	if not propio and _pinturas.has(key):
		return _pinturas[key]
	if tela_normal == null:
		tela_normal = _normal_tex(0.42, 57, 1.8, 256)
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.92
	m.normal_enabled = true
	m.normal_texture = tela_normal
	m.normal_scale = 0.32
	m.uv1_scale = Vector3(3, 3, 1)
	acabado(m)
	if not propio:
		_pinturas[key] = m
	return m
