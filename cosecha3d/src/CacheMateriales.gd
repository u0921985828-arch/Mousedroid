extends Node
## Caché de materiales para evitar duplicados.

var cache: Dictionary = {}
var materiales_pbr: Dictionary = {}


func crear_material_pbr(color: Color, metallic: float = 0.5, roughness: float = 0.5) -> StandardMaterial3D:
	"""Crear o obtener material PBR del caché."""
	var key = "%s_%f_%f" % [color.to_html(), metallic, roughness]

	if cache.has(key):
		return cache[key]

	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	material.normal_scale = 0.5

	cache[key] = material
	return material


func get_estadisticas() -> Dictionary:
	"""Obtener stats del caché."""
	return {
		"materiales_en_cache": cache.size(),
		"memoria_aproximada": cache.size() * 512
	}


func limpiar_cache() -> void:
	"""Limpiar caché."""
	cache.clear()
