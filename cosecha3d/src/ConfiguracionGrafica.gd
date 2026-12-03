extends Node
## Sistema de configuración gráfica en tiempo real.

enum Calidad { BAJO, MEDIO, ALTO, ULTRA }

var calidad_actual: Calidad = Calidad.ALTO
var configuracion: Dictionary = {
	"resolucion": Vector2i(1920, 1080),
	"vsync": true,
	"antialiasing": true,
	"calidad_sombras": 2,
	"ssgi_habilitado": true,
	"sdfgi_habilitado": true,
	"reflexiones": true,
	"brillo": 1.0,
	"contraste": 1.0
}


func aplicar_calidad(nivel: Calidad) -> void:
	"""Aplicar preset de calidad."""
	calidad_actual = nivel

	match nivel:
		Calidad.BAJO:
			configuracion["calidad_sombras"] = 1
			configuracion["ssgi_habilitado"] = false
			configuracion["sdfgi_habilitado"] = false
			configuracion["reflexiones"] = false
			get_tree().root.get_viewport().msaa_3d = Viewport.MSAA_DISABLED

		Calidad.MEDIO:
			configuracion["calidad_sombras"] = 2
			configuracion["ssgi_habilitado"] = true
			configuracion["sdfgi_habilitado"] = false
			configuracion["reflexiones"] = false
			get_tree().root.get_viewport().msaa_3d = Viewport.MSAA_2X

		Calidad.ALTO:
			configuracion["calidad_sombras"] = 3
			configuracion["ssgi_habilitado"] = true
			configuracion["sdfgi_habilitado"] = true
			configuracion["reflexiones"] = true
			get_tree().root.get_viewport().msaa_3d = Viewport.MSAA_4X

		Calidad.ULTRA:
			configuracion["calidad_sombras"] = 4
			configuracion["ssgi_habilitado"] = true
			configuracion["sdfgi_habilitado"] = true
			configuracion["reflexiones"] = true
			get_tree().root.get_viewport().msaa_3d = Viewport.MSAA_8X


func establecer_brillo(valor: float) -> void:
	"""Ajustar brillo (0.5 a 1.5)."""
	configuracion["brillo"] = clampf(valor, 0.5, 1.5)


func establecer_contraste(valor: float) -> void:
	"""Ajustar contraste (0.5 a 1.5)."""
	configuracion["contraste"] = clampf(valor, 0.5, 1.5)


func habilitar_vsync(habilitado: bool) -> void:
	"""Activar/desactivar vsync."""
	configuracion["vsync"] = habilitado
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if habilitado else DisplayServer.VSYNC_DISABLED
	)


func get_fps_max() -> int:
	"""Obtener FPS máximo según configuración."""
	match calidad_actual:
		Calidad.BAJO:
			return 30
		Calidad.MEDIO:
			return 60
		Calidad.ALTO:
			return 60
		Calidad.ULTRA:
			return 120
	return 60


func get_configuracion() -> Dictionary:
	"""Obtener configuración actual."""
	return configuracion.duplicate()
