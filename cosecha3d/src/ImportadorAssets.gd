extends EditorScript
## Script para importar assets automáticamente desde carpeta.
## Uso: Colocar en root del proyecto, ejecutar desde Editor > File > Run

func _run() -> void:
	var asset_path = "res://assets/models"
	var dir = DirAccess.open(asset_path)

	if dir == null:
		print("ERROR: No existe carpeta ", asset_path)
		return

	dir.list_dir_begin()
	var file_name = dir.get_next()

	while file_name != "":
		if file_name.ends_with(".glb") or file_name.ends_with(".gltf"):
			var full_path = asset_path + "/" + file_name
			print("Importando: ", full_path)

			# Cargar y crear nodo
			if ResourceLoader.exists(full_path):
				var scene = load(full_path)
				if scene:
					var node = scene.instantiate()
					print("  OK: ", node.name)

		file_name = dir.get_next()

	print("\nAssets importados en: ", asset_path)
