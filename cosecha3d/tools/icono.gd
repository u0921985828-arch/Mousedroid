extends SceneTree
## Rasteriza los iconos de lanzador desde sus SVG. Uso: godot --headless --script tools/icono.gd
func _init() -> void:
	var dir := ProjectSettings.globalize_path("res://iconos")
	_svg_to_png(dir + "/icono.svg", 512, dir + "/icono-512.png")
	_svg_to_png(dir + "/icono.svg", 192, dir + "/main_192x192.png")
	_svg_to_png(dir + "/frente.svg", 432, dir + "/adaptive_foreground_432x432.png")
	_svg_to_png(dir + "/fondo.svg", 432, dir + "/adaptive_background_432x432.png")
	quit()

func _svg_to_png(src: String, px: int, out: String) -> void:
	var svg := FileAccess.get_file_as_string(src)
	var img := Image.new()
	var base := 108.0 if src.ends_with("frente.svg") or src.ends_with("fondo.svg") else 128.0
	img.load_svg_from_string(svg, float(px) / base)
	img.save_png(out)
	print("%s %dx%d" % [out.get_file(), img.get_width(), img.get_height()])
