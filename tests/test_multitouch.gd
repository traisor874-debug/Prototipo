# test_multitouch.gd — Verifica multitouch de ui.gd y el overlay vertical.
# Uso: xvfb-run godot --path . --resolution 1280x720 --script tests/test_multitouch.gd
# Inyecta InputEventScreenTouch con índices distintos (dos dedos a la vez),
# comprueba que izq+saltar coexisten, y guarda capturas en build/capturas/.
extends SceneTree

var _fallos := 0

func _esperar(frames: int) -> void:
	for i in frames:
		await process_frame

func _comprobar(condicion: bool, mensaje: String) -> void:
	print(("OK   " if condicion else "FALLO ") + mensaje)
	if not condicion:
		_fallos += 1

func _toque(indice: int, posicion: Vector2, presionado: bool) -> void:
	var evento := InputEventScreenTouch.new()
	evento.index = indice
	evento.position = posicion
	evento.pressed = presionado
	Input.parse_input_event(evento)

func _arrastre(indice: int, posicion: Vector2) -> void:
	var evento := InputEventScreenDrag.new()
	evento.index = indice
	evento.position = posicion
	Input.parse_input_event(evento)

func _capturar(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	var ruta := ProjectSettings.globalize_path("res://build/capturas/" + nombre)
	root.get_texture().get_image().save_png(ruta)
	print("CAPTURA ", ruta, " ", root.get_texture().get_image().get_size())

func _init() -> void:
	_ejecutar.call_deferred()

func _ejecutar() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _esperar(35)
	var main := current_scene
	main._al_nueva_partida()
	await _esperar(25)
	main.en_pausa = true # que main no oculte botones de cuerda/viaje en el test
	var ui = main.ui
	for clave in ["izq", "der", "saltar", "accion", "subir", "bajar", "viaje"]:
		var boton: Button = ui._botones_por_clave[clave]
		print("BOTON ", clave, " rect=", boton.get_global_rect())
	var centro := func(clave: String) -> Vector2:
		return (ui._botones_por_clave[clave] as Button).get_global_rect().get_center()

	# Dedo 0 mantiene ◀; dedo 1 toca Saltar: ambos a la vez.
	_toque(0, centro.call("izq"), true)
	await _esperar(3)
	_comprobar(ui.entrada["izq"] and not ui.entrada["saltar"], "dedo0: izq")
	_toque(1, centro.call("saltar"), true)
	await _esperar(3)
	_comprobar(ui.entrada["izq"] and ui.entrada["saltar"],
		"dedo0+dedo1: izq Y saltar a la vez")
	_comprobar((ui._botones_por_clave["izq"] as Button).button_pressed and
		(ui._botones_por_clave["saltar"] as Button).button_pressed,
		"ambos botones se ven presionados")
	# Soltar Saltar no suelta ◀.
	_toque(1, centro.call("saltar"), false)
	await _esperar(3)
	_comprobar(ui.entrada["izq"] and not ui.entrada["saltar"],
		"soltar saltar mantiene izq")
	# Tercer dedo en Minar mientras ◀ sigue.
	_toque(2, centro.call("accion"), true)
	await _esperar(3)
	_comprobar(ui.entrada["izq"] and ui.entrada["accion"], "izq + accion")
	# Deslizar el dedo 0 fuera de ◀ lo suelta; Minar sigue.
	_arrastre(0, Vector2(640, 200))
	await _esperar(3)
	_comprobar(not ui.entrada["izq"] and ui.entrada["accion"],
		"deslizar fuera suelta izq, accion sigue")
	_toque(0, Vector2(640, 200), false)
	_toque(2, centro.call("accion"), false)
	await _esperar(3)
	_comprobar(not ui.entrada.values().has(true), "todo soltado")

	# Cuerda: subir con un dedo; al ocultar los botones se suelta solo.
	ui.fijar_botones_cuerda(true)
	await _esperar(2)
	_toque(3, centro.call("subir"), true)
	await _esperar(3)
	_comprobar(ui.entrada["subir"], "cuerda: subir")
	ui.fijar_botones_cuerda(false)
	await _esperar(2)
	_comprobar(not ui.entrada["subir"], "ocultar cuerda suelta subir")
	_toque(3, centro.call("subir"), false)
	await _esperar(2)

	# Mouse de escritorio (tras esperar a que pase la guarda anti-emulado).
	await create_timer(0.85).timeout
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.position = centro.call("der")
	clic.pressed = true
	Input.parse_input_event(clic)
	await _esperar(3)
	_comprobar(ui.entrada["der"], "mouse: der")
	clic = InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.position = centro.call("der")
	clic.pressed = false
	Input.parse_input_event(clic)
	await _esperar(3)
	_comprobar(not ui.entrada["der"], "mouse: soltar der")

	# Captura horizontal con todo visible y ◀+Saltar presionados.
	ui.fijar_botones_cuerda(true)
	ui.fijar_boton_viaje(true)
	ui.fijar_texto_accion("⛏")
	ui.mostrar_contexto("Pulsa subir/bajar para agarrar la cuerda")
	ui.mostrar_tutorial("Acércate a una veta brillante y mantén ⛏ (o E) para minar")
	_toque(0, centro.call("izq"), true)
	_toque(1, centro.call("saltar"), true)
	await _esperar(4)
	await _capturar("fix_horizontal.png")
	_toque(0, centro.call("izq"), false)
	_toque(1, centro.call("saltar"), false)
	await _esperar(2)

	# Vertical: overlay visible, panel_abierto() true, entrada limpia.
	root.size = Vector2i(720, 1280)
	await _esperar(6)
	_comprobar(ui.en_vertical and ui._overlay_vertical.visible,
		"vertical: overlay visible")
	_comprobar(ui.panel_abierto(), "vertical: panel_abierto() pausa al jugador")
	await _capturar("fix_vertical.png")
	# De vuelta a horizontal: desaparece y no bloquea.
	root.size = Vector2i(1280, 720)
	await _esperar(6)
	_comprobar(not ui.en_vertical and not ui._overlay_vertical.visible,
		"horizontal: overlay oculto")
	_toque(0, centro.call("izq"), true)
	await _esperar(3)
	_comprobar(ui.entrada["izq"], "horizontal: los botones vuelven a responder")
	_toque(0, centro.call("izq"), false)

	print("MULTITOUCH ", "OK" if _fallos == 0 else "FALLOS=%d" % _fallos)
	quit(0 if _fallos == 0 else 1)
