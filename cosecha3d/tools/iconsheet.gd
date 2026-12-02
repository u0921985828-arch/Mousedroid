extends SceneTree
func _init() -> void:
	var kinds := ["hand","carrot","coin","cesta","silo","brote","cog","verter",
		"equis","regla","rayo","semilla","sello","azada","cepillo","cucharilla",
		"desplantador","horca","aspirador","lsd9","check","lock","arrow","home"]
	var cell := 96; var cols := 6; var pad := 12
	var rows := int(ceil(float(kinds.size()) / cols))
	var W := cols * (cell + pad) + pad
	var H := rows * (cell + pad) + pad
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.16, 0.15, 0.13, 1.0))
	for i in kinds.size():
		var ix := i % cols; var iy := i / cols
		var t: Texture2D = Icons.get_icon(kinds[i], cell, Color.WHITE)
		var g := t.get_image()
		g.convert(Image.FORMAT_RGBA8)
		var ox := pad + ix * (cell + pad)
		var oy := pad + iy * (cell + pad)
		img.blit_rect(g, Rect2i(0, 0, cell, cell), Vector2i(ox, oy))
	img.save_png("/tmp/claude-0/-home-user-Mousedroid/1a08e7d8-cb40-5448-a62e-8d1abd4970ce/scratchpad/cosecha3d/capturas/iconos3.png")
	print("hoja de iconos guardada")
	quit()
