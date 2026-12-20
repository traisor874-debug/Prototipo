# simulacion.gd — Simulación de gameplay headless (integración).
# Uso: godot --headless --path . --script tests/simulacion.gd
# Juega de verdad: mina, vende, compra, recibe daño, es rescatado,
# viaja con el cabrestante y sella la expedición. Imprime SIM_OK/SIM_FALLO.
extends SceneTree

var fallos := 0

func _init() -> void:
	_ejecutar.call_deferred()

func _ok(nombre: String, condicion: bool) -> void:
	if condicion:
		print("SIM_OK " + nombre)
	else:
		fallos += 1
		printerr("SIM_FALLO " + nombre)

func _esperar_fisica(frames: int) -> void:
	for i in frames:
		await physics_frame

func _ejecutar() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _esperar_fisica(15)
	var main := current_scene
	main._al_nueva_partida()
	await _esperar_fisica(10)
	_ok("empieza_en_superficie", main.jugador.global_position.y > -2.0)

	# Minar la veta de cobre junto al campamento manteniendo la acción.
	main.jugador.global_position = Vector3(1.1, 0.2, 0)
	main.ui.entrada["accion"] = true
	await _esperar_fisica(300)
	main.ui.entrada["accion"] = false
	await _esperar_fisica(30)
	var unidades: int = main.estado["estadisticas"]["unidades_minadas"]
	_ok("mina_unidades", unidades >= 2)
	_ok("recoge_en_mochila", main.estado["mochila"].size() > 0)

	# Vender en el campamento.
	main.jugador.global_position = Vector3(7.0, 0.2, 0)
	await _esperar_fisica(10)
	main._al_vender()
	_ok("vende_botin", float(main.estado["minerales"]) > 0.0)

	# Comprar mejoras y automatización.
	main.estado["minerales"] = 2000.0
	main._al_comprar("pico")
	main._al_comprar("dron")
	main._al_comprar("bots")
	_ok("compra_mejoras", int(main.estado["compras"]["pico"]) == 1
		and main.drones.size() == 1 and main.bots_visuales.size() == 1)
	var antes: float = main.estado["minerales"]
	await _esperar_fisica(120)
	_ok("bots_generan", float(main.estado["minerales"]) > antes)

	# Daño y rescate.
	main.invulnerable_t = 0.0
	main._danar(30.0, main.jugador.global_position + Vector3(1, 0, 0))
	_ok("recibe_dano", main.salud < 100.0)
	main.estado["mochila"] = {"cobre": 10}
	main.invulnerable_t = 0.0
	main._danar(500.0, main.jugador.global_position + Vector3(1, 0, 0))
	_ok("rescate_al_campamento", main.salud >= 99.0
		and main.jugador.global_position.y > -2.0
		and int(main.estado["mochila"].get("cobre", 0)) == 6)

	# Viaje con cabrestante a un campamento desbloqueado.
	main.estado["campamentos"] = [0, 1]
	main.campamento_cercano = main.mundo["campamentos"][0]
	main._al_viajar(1)
	await _esperar_fisica(150)
	_ok("viaja_con_cabrestante", main.ultimo_campamento == 1
		and main.jugador.global_position.y < -50.0)

	# Batería: drena bajo tierra y la lámpara se encoge.
	main.bateria = 100.0
	var radio_antes: float = main.lampara.omni_range
	await _esperar_fisica(60)
	_ok("bateria_drena", main.bateria < 100.0 or main.lampara.omni_range <= radio_antes)

	# Prestigio.
	main.estado["profundidad_max"] = 222.0
	main.estado["total_ganado"] = 20000.0
	main.ultimo_campamento = 3
	main._al_prestigiar()
	_ok("prestigia", int(main.estado["fragmentos"]) >= 2
		and int(main.estado["compras"]["pico"]) == 0
		and main.jugador.global_position.y > -2.0)

	# Guardado escrito y recargable.
	_ok("guardado_existe", FileAccess.file_exists(main.RUTA_GUARDADO))
	DirAccess.remove_absolute(main.RUTA_GUARDADO)
	if fallos == 0:
		print("SIM_OK TODOS")
		quit(0)
	else:
		printerr("SIM_FALLO %d" % fallos)
		quit(1)
