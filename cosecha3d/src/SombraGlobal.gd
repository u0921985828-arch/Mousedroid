extends Node3D
## Sombra global del campo: una malla semitransparente oscura que cubre todo,
## sin desvanecerse por sector. Se oscurece y aclara con la hora.

const SolScript := preload("res://src/Sol.gd")

var mi: MeshInstance3D
var mat: StandardMaterial3D
var main: Node3D


func _ready() -> void:
	main = get_parent()
	var malla = PlaneMesh.new()
	# Un poco mas grande que el campo para no dejar huecos en las orillas.
	malla.size = Vector2(Cfg.GRID * Cfg.SECTOR_SIZE, Cfg.GRID * Cfg.SECTOR_SIZE) * 1.1

	mi = MeshInstance3D.new()
	mi.mesh = malla

	mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0, 0, 0, 0.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparent_texture_enabled = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.set_surface_override_material(0, mat)

	# Justo encima del suelo, para no z-fight.
	mi.position.y = 0.02
	add_child(mi)


func _process(_dt: float) -> void:
	# La sombra se oscurece cuando el sol esta bajo (rasancia alta).
	# De dia (sol alto) es casi transparente; al amanecer/atardecer es mas oscura.
	var rasancia = SolScript.rasancia(main.hora)

	# 5% de base + 15% mas cuando el sol esta bajo.
	var alfa = 0.05 + rasancia * 0.15

	mat.albedo_color.a = alfa
