extends Node3D
## Acarreo: las zanahorias que se mueven de un sitio a otro (carga del jugador
## y tolva de cada maquina, hasta el granero). Un lote sale del origen, describe
## un arco y cuenta al llegar la ultima. Lo que vuela aun no esta ni en la carga
## ni en el almacen, asi que lo que se ve es lo que cuenta.

const MAX_VIS := 160          ## zanahorias dibujadas a la vez, entre todos los lotes
const RACIMO := 10            ## zanahorias que se ven de cada lote (el resto cuenta igual)
const SALTO := 0.06           ## segundos entre una zanahoria del racimo y la siguiente

var _mm: MultiMesh
var _viajes: Array = []       ## {desde, hasta, n, t, dur, cb}


func _ready() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = Assets.carrot_loose_mesh
	_mm.instance_count = MAX_VIS
	_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	add_child(mi)


## Manda n zanahorias de desde a hasta en dur segundos. Al llegar la ultima
## llama una sola vez a cb(n).
func enviar(desde: Vector3, hasta: Vector3, n: int, dur: float, cb: Callable) -> void:
	if n <= 0:
		_avisar(cb, 0)
		return
	_viajes.append({ "desde": desde, "hasta": hasta, "n": n, "t": 0.0, "dur": maxf(dur, 0.2), "cb": cb })


## Termina ya todos los viajes: antes de guardar, nada se queda en el aire.
func completar_todo() -> void:
	var v := _viajes
	_viajes = []
	for x in v:
		_avisar(x["cb"], int(x["n"]))


## Descarta lo que vuela sin contarlo (partida nueva o carga).
func vaciar() -> void:
	_viajes.clear()
	_mm.visible_instance_count = 0


func en_vuelo() -> int:
	var k := 0
	for x in _viajes:
		k += int(x["n"])
	return k


func _avisar(cb: Callable, n: int) -> void:
	if cb.is_valid():
		cb.call(n)


func _process(dt: float) -> void:
	if _viajes.is_empty():
		_mm.visible_instance_count = 0
		return
	var vivos := 0
	var siguen: Array = []
	var hechos: Array = []
	for x in _viajes:
		x["t"] = float(x["t"]) + dt / float(x["dur"])
		var t: float = x["t"]
		var desde: Vector3 = x["desde"]
		var hasta: Vector3 = x["hasta"]
		# Punto de control alto: se lee el arco, no una recta.
		var ctrl := (desde + hasta) * 0.5 + Vector3(0, 0.8 + desde.distance_to(hasta) * 0.12, 0)
		var racimo := mini(int(x["n"]), RACIMO)
		for k in racimo:
			var u := clampf(t - k * SALTO, 0.0, 1.0)
			if u <= 0.0 or vivos >= MAX_VIS:
				continue
			var v := 1.0 - u
			var p := desde * (v * v) + ctrl * (2.0 * v * u) + hasta * (u * u)
			p += Vector3(sin(k * 2.4), cos(k * 1.7) * 0.5, cos(k * 2.4)) * 0.12
			var b := Basis.from_euler(Vector3(u * 5.0 + k, u * 3.0, k * 0.7))
			_mm.set_instance_transform(vivos, Transform3D(b, p))
			vivos += 1
		if t >= 1.0 + racimo * SALTO:
			hechos.append(x)
		else:
			siguen.append(x)
	_viajes = siguen
	_mm.visible_instance_count = vivos
	for x in hechos:
		_avisar(x["cb"], int(x["n"]))
