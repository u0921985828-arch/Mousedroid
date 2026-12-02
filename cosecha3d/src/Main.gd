extends Node3D
## Script principal. Coordina SombraGI, Terreno, Cabina, Maquinas.

var sombra_gi: Node3D
var terreno: Node3D


func _ready() -> void:
	sombra_gi = get_node("SombraGI")
	terreno = get_node("Terreno")

	# Cambiar a cámara de terreno inicialmente
	var cam = Camera3D.new()
	cam.position = Vector3(0, 20, 20)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
	add_child(cam)
	cam.current = true


func _process(_dt: float) -> void:
	pass
