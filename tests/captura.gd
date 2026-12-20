# captura.gd — Capturas de verificación visual (no es un test).
# Uso: xvfb-run godot --path . --resolution 1280x720 --script tests/captura.gd
# Guarda PNGs en /tmp/descenso_*.png: título, superficie, zonas 2-4 y tienda.
extends SceneTree

func _init() -> void:
	_ejecutar.call_deferred()

func _esperar(frames: int) -> void:
	for i in frames:
		await process_frame

func _capturar(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	var imagen := root.get_texture().get_image()
	imagen.save_png("/tmp/descenso_%s.png" % nombre)
	print("CAPTURA ", nombre, " ", imagen.get_size())

func _ejecutar() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _esperar(35)
	await _capturar("titulo")
	var main := current_scene
	main._al_nueva_partida()
	await _esperar(25)
	await _capturar("superficie")
	# Dar recursos y equipo para ver drones/bots y abrir zonas en las capturas.
	main.estado["minerales"] = 5000.0
	main.estado["compras"]["lampara"] = 4
	main.estado["compras"]["arnes"] = 2
	main.estado["compras"]["botas"] = 2
	main.estado["compras"]["dron"] = 2
	main.estado["compras"]["bots"] = 3
	main.estado["campamentos"] = [0, 1, 2, 3]
	main._actualizar_barreras(false)
	main._sincronizar_automatizacion()
	main.bateria = 999.0
	for sitio in [[1, "cristal"], [2, "rio"], [3, "magma"]]:
		main._teletransportar_a_campamento(int(sitio[0]))
		main.jugador.global_position.x += 3.0
		await _esperar(25)
		await _capturar(str(sitio[1]))
	main._teletransportar_a_campamento(0)
	await _esperar(15)
	main.ui.abrir_tienda(main.estado)
	await _esperar(15)
	await _capturar("tienda")
	print("CAPTURAS_OK")
	quit(0)
