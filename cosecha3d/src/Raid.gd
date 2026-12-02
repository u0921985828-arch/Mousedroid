extends Node3D
class_name Raid
## Parcela del vecino, justo al lado de la finca. Se roba manteniendo RECOGER
## cerca de ella. Cada robo sube la vigilancia: el botin cae y la parcela tarda
## en rehacerse. La vigilancia baja sola con el tiempo.

signal raided(gain: int)
signal heat_changed(level: int)

const HOLD_SECS := 1.2        ## segundos manteniendo RECOGER para cerrar un robo
const COOLDOWN := 8.0         ## segundos hasta que la parcela vuelve a tener zanahorias
const DECAY_EVERY := 10.0     ## cada cuantos segundos baja un nivel de vigilancia
const MAX_HEAT := 5
const RANGE := 8.0            ## metros desde el centro de la parcela
const BASE_GAIN := 60

var heat := 0
var _hold := 0.0
var _cool := 0.0
var _decay := 0.0
var _empty := false
var _mm: MultiMeshInstance3D


## Botin de un robo con esa vigilancia: 60 monedas, -12 % por nivel, minimo 10.
static func payout(h: int) -> int:
	return maxi(10, roundi(BASE_GAIN * (1.0 - 0.12 * clampi(h, 0, MAX_HEAT))))


static func near(p: Vector3, plot: Vector3) -> bool:
	return Vector2(p.x - plot.x, p.z - plot.z).length() <= RANGE


func _ready() -> void:
	_build()


func tick(dt: float, player_pos: Vector3, using: bool) -> void:
	if _empty and _cool <= 0.0:
		_empty = false
		_set_visible(true)
	_cool = maxf(_cool - dt, 0.0)
	if heat > 0:
		_decay += dt
		if _decay >= DECAY_EVERY:
			_decay = 0.0
			heat -= 1
			heat_changed.emit(heat)
	if _cool > 0.0 or not using or not near(player_pos, global_position):
		_hold = 0.0
		return
	_hold += dt
	if _hold < HOLD_SECS:
		return
	_hold = 0.0
	var gain := payout(heat)
	heat = mini(heat + 1, MAX_HEAT)
	heat_changed.emit(heat)
	raided.emit(gain)
	_cool = COOLDOWN
	_empty = true
	_set_visible(false)


func _set_visible(on: bool) -> void:
	if _mm != null:
		_mm.multimesh.visible_instance_count = -1 if on else 0


func _build() -> void:
	# Tierra removida, mas oscura que el campo: se nota de lejos que es ajena.
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.21, 0.15, 0.08)
	soil.roughness = 1.0
	Assets.acabado(soil)
	var soil_mi := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(8.0, 0.06, 8.0)
	soil_mi.mesh = sm
	soil_mi.material_override = soil
	soil_mi.position = Vector3(0, 0.03, 0)
	add_child(soil_mi)

	# Valla de madera pintada de rojo apagado: cuatro lados, dos rieles cada uno.
	var fence := StandardMaterial3D.new()
	fence.albedo_color = Color(0.52, 0.26, 0.18)
	fence.roughness = 0.9
	Assets.acabado(fence)
	var post := BoxMesh.new()
	post.size = Vector3(0.14, 1.0, 0.14)
	var rail := BoxMesh.new()
	rail.size = Vector3(8.0, 0.1, 0.08)
	var half := 4.0
	for i in 4:
		var ang := PI * 0.5 * i
		var side := Node3D.new()
		side.rotation.y = ang
		add_child(side)
		for k in 5:
			var p := MeshInstance3D.new()
			p.mesh = post
			p.material_override = fence
			p.position = Vector3(-half + k * (2.0 * half / 4.0), 0.5, -half)
			side.add_child(p)
		for y in [0.35, 0.8]:
			var r := MeshInstance3D.new()
			r.mesh = rail
			r.material_override = fence
			r.position = Vector3(0, y, -half)
			side.add_child(r)

	# Zanahorias del vecino: un MultiMesh de 24, mismo modelo que el campo.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Assets.carrot_mesh
	mm.instance_count = 24
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 24:
		var x := rng.randf_range(-3.2, 3.2)
		var z := rng.randf_range(-3.2, 3.2)
		var b := Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 0.9)
		mm.set_instance_transform(i, Transform3D(b, Vector3(x, 0.08, z)))
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	add_child(_mm)
