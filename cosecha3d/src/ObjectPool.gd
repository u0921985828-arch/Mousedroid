extends Node
## Object Pooling - reutilizar objetos en lugar de crear/destruir.

class Pool:
	var objeto_clase: Callable
	var pool_disponible: Array = []
	var pool_activo: Array = []
	var tamaño_inicial: int = 10


var pools: Dictionary = {}


func crear_pool(nombre: String, objeto_clase: Callable, tamaño: int = 10) -> void:
	"""Crear pool para un tipo de objeto."""
	var pool = Pool.new()
	pool.objeto_clase = objeto_clase
	pool.tamaño_inicial = tamaño

	for i in range(tamaño):
		var obj = objeto_clase.call()
		obj.visible = false
		pool.pool_disponible.append(obj)

	pools[nombre] = pool


func obtener_objeto(nombre: String) -> Node:
	"""Obtener objeto del pool."""
	if not pools.has(nombre):
		return null

	var pool = pools[nombre]

	if pool.pool_disponible.is_empty():
		# Expandir pool
		var obj = pool.objeto_clase.call()
		obj.visible = false
		pool.pool_disponible.append(obj)

	var obj = pool.pool_disponible.pop_back()
	obj.visible = true
	pool.pool_activo.append(obj)

	return obj


func devolver_objeto(nombre: String, objeto: Node) -> void:
	"""Devolver objeto al pool."""
	if not pools.has(nombre):
		return

	var pool = pools[nombre]

	if objeto in pool.pool_activo:
		pool.pool_activo.erase(objeto)
		objeto.visible = false
		pool.pool_disponible.append(objeto)


func limpiar_pool(nombre: String) -> void:
	"""Limpiar pool específico."""
	if pools.has(nombre):
		var pool = pools[nombre]
		for obj in pool.pool_disponible:
			obj.queue_free()
		for obj in pool.pool_activo:
			obj.queue_free()
		pools.erase(nombre)


func get_estadisticas(nombre: String) -> Dictionary:
	"""Obtener stats del pool."""
	if not pools.has(nombre):
		return {}

	var pool = pools[nombre]
	return {
		"disponibles": pool.pool_disponible.size(),
		"activos": pool.pool_activo.size(),
		"total": pool.pool_disponible.size() + pool.pool_activo.size()
	}
