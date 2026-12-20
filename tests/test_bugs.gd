# test_bugs.gd — Regresión de los 5 bugs reportados por Angel (2026-12-20).
# Uso: godot --headless --path . --script tests/test_bugs.gd
extends SceneTree

var fallos := 0

func _init() -> void:
	_ejecutar.call_deferred()

func _ok(nombre: String, condicion: bool) -> void:
	if condicion:
		print("BUG_OK " + nombre)
	else:
		fallos += 1
		printerr("BUG_FALLO " + nombre)

func _esperar(frames: int) -> void:
	for i in frames:
		await physics_frame

func _ejecutar() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _esperar(15)
	var main := current_scene
	main._al_nueva_partida()
	Engine.time_scale = 2.5
	await _esperar(10)

	# 1) Cámara: correr a ambos extremos, el jugador nunca sale de cuadro.
	for destino_x in [-13.0, 13.5]:
		main.jugador.global_position = Vector3(destino_x, 0.2, 0)
		main.jugador.velocity = Vector3.ZERO
		await _esperar(90)
		var dx: float = absf(main.jugador.global_position.x - main.camara.position.x)
		var dy: float = absf(main.jugador.global_position.y - main.camara.position.y)
		_ok("camara_sigue_x_%d" % int(destino_x), dx < 6.2 and dy < 3.8)

	# Cámara descendiendo: teletransporte profundo, sigue en cuadro.
	main.jugador.global_position = Vector3(-8.0, -150.0, 0)
	await _esperar(90)
	_ok("camara_sigue_profundo",
		absf(main.jugador.global_position.x - main.camara.position.x) < 6.2
		and absf(main.jugador.global_position.y - main.camara.position.y) < 3.8)

	# 3) Cada cuerda: subir completa -> de pie en la repisa superior;
	#    bajar completa -> de pie en la repisa inferior.
	# Neutralizar peligros: esta prueba es de geometría de cuerdas.
	main.geiseres.clear()
	main.mundo["lava"] = []
	main.roca_t = 99999.0
	for barrera in main.mundo["barreras"]:
		barrera["abierta"] = true
		for hijo in (barrera["cuerpo"] as StaticBody3D).get_children():
			if hijo is CollisionShape3D:
				(hijo as CollisionShape3D).disabled = true
	var cuerdas: Array = main.mundo["cuerdas"]
	var subidas_ok := 0
	var bajadas_ok := 0
	for cuerda in cuerdas:
		main.invulnerable_t = 9999.0
		main.salud = 100.0
		main.bateria = 9999.0
		main.jugador.global_position = Vector3(float(cuerda["x"]),
			float(cuerda["y_abajo"]) + 0.15, 0)
		main.jugador.velocity = Vector3.ZERO
		main.trepando = cuerda
		main.ui.entrada["subir"] = true
		var t := 0
		while not main.trepando.is_empty() and t < 400:
			await physics_frame
			t += 1
		main.ui.entrada["subir"] = false
		await _esperar(45)
		if main.jugador.is_on_floor() \
				and absf(main.jugador.global_position.y - float(cuerda["y_arriba"])) < 0.8:
			subidas_ok += 1
		else:
			print("FALLO_SUBIDA x=%.1f arriba=%.1f pos=%s suelo=%s" % [cuerda["x"], cuerda["y_arriba"], main.jugador.global_position, main.jugador.is_on_floor()])
		# Bajar la misma cuerda.
		main.jugador.global_position = Vector3(float(cuerda["x"]),
			float(cuerda["y_arriba"]) - 0.15, 0)
		main.jugador.velocity = Vector3.ZERO
		main.trepando = cuerda
		main.ui.entrada["bajar"] = true
		t = 0
		while not main.trepando.is_empty() and t < 400:
			await physics_frame
			t += 1
		main.ui.entrada["bajar"] = false
		await _esperar(45)
		if main.jugador.is_on_floor() \
				and absf(main.jugador.global_position.y - float(cuerda["y_abajo"])) < 0.8:
			bajadas_ok += 1
		else:
			print("FALLO_BAJADA x=%.1f abajo=%.1f pos=%s suelo=%s" % [cuerda["x"], cuerda["y_abajo"], main.jugador.global_position, main.jugador.is_on_floor()])
	print("cuerdas total=%d subidas_ok=%d bajadas_ok=%d" % [cuerdas.size(), subidas_ok, bajadas_ok])
	_ok("cuerdas_subida_todas", subidas_ok == cuerdas.size())
	_ok("cuerdas_bajada_todas", bajadas_ok == cuerdas.size())

	# 2) Red de seguridad: caer bajo el mundo devuelve a la repisa segura.
	main.ultima_pos_segura = Vector3(5.0, 0.2, 0)
	main.jugador.global_position = Vector3(0.0, -240.0, 0)
	await _esperar(10)
	_ok("red_seguridad_caida", main.jugador.global_position.y > -5.0)

	print("BUGS_FALLOS=%d" % fallos)
	quit(1 if fallos > 0 else 0)
