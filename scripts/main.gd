extends Node3D
## Descenso Infinito v0 — escena principal.
## Construye el nivel desde data/level.json, reutiliza el entorno de Blender
## (assets/entorno.glb.b64) y coordina jugador, cristales, HUD, extracción y guardado.
## La lógica de balance vive en data/balance.json para portar fácil a Unity.

const SaveData := preload("res://scripts/save_data.gd")
const PlayerScript := preload("res://scripts/player.gd")
const CrystalScript := preload("res://scripts/crystal.gd")
const Materials := preload("res://scripts/materials.gd")
const Modelos := preload("res://scripts/cargador_modelos.gd")

var balance: Dictionary
var nivel: Dictionary
var guardado: Dictionary

var jugador: CharacterBody3D
var camara: Camera3D
var cristales: Array = []

var mochila_cristales := 0
var bateria := 1.0
var profundidad_max_expedicion := 0.0
var jugando := true

var etiqueta_hud: Label
var etiqueta_objetivo: Label
var etiqueta_aviso: Label
var panel_resultados: PanelContainer
var etiqueta_resultados: Label
var boton_accion: Button
var boton_salto: Button

func _ready() -> void:
	_registrar_controles()
	balance = _leer_json("res://data/balance.json")
	nivel = _leer_json("res://data/level.json")
	guardado = SaveData.cargar()
	_crear_ambiente()
	_crear_entorno()
	_crear_colisiones()
	_crear_jugador()
	_crear_cristales()
	_crear_hud()
	_nueva_expedicion(false)
	var args := OS.get_cmdline_user_args()
	if "test" in args:
		_ejecutar_prueba()
	elif "screenshot" in args:
		_tomar_captura()

func _leer_json(ruta: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	return parsed if parsed is Dictionary else {}

func _registrar_controles() -> void:
	# Teclas definidas por código para que el proyecto sea legible sin abrir el editor.
	var teclas := {
		"mover_izquierda": [KEY_A, KEY_LEFT],
		"mover_derecha": [KEY_D, KEY_RIGHT],
		"saltar": [KEY_SPACE, KEY_W, KEY_UP],
		"bajar": [KEY_S, KEY_DOWN],
		"accion": [KEY_E, KEY_ENTER],
	}
	for accion in teclas:
		if not InputMap.has_action(accion):
			InputMap.add_action(accion)
		for tecla in teclas[accion]:
			var evento := InputEventKey.new()
			evento.physical_keycode = tecla
			InputMap.action_add_event(accion, evento)

func _crear_ambiente() -> void:
	var entorno := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.07, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.48, 0.58)
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.12, 0.16)
	env.fog_density = 0.012
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	entorno.environment = env
	add_child(entorno)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(0.75, 0.85, 1.0)
	sol.light_energy = 0.4
	sol.rotation_degrees = Vector3(-38.0, -24.0, 0.0)
	sol.shadow_enabled = false
	add_child(sol)
	# Luz ámbar del campamento.
	var luz_camp := OmniLight3D.new()
	luz_camp.position = Vector3(6.6, 2.4, 1.6)
	luz_camp.light_color = Color(1.0, 0.68, 0.32)
	luz_camp.light_energy = 1.5
	luz_camp.omni_range = 7.0
	luz_camp.shadow_enabled = false
	add_child(luz_camp)
	camara = Camera3D.new()
	camara.fov = 42.0
	camara.position = Vector3(2.0, 1.4, 17.5)
	add_child(camara)

func _crear_entorno() -> void:
	# Entorno completo de la escena de prueba de Blender, sin explorador.
	var entorno := Modelos.cargar("res://assets/entorno.glb.b64")
	entorno.name = "EntornoBlender"
	add_child(entorno)
	Materials.aplicar(entorno)

func _caja_colision(centro: Vector3, tamano: Vector3, giro_z := 0.0) -> void:
	var cuerpo := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = tamano
	forma.shape = caja
	cuerpo.add_child(forma)
	cuerpo.position = centro
	cuerpo.rotation.z = giro_z
	add_child(cuerpo)

func _crear_colisiones() -> void:
	for plataforma in nivel["plataformas"]:
		var c: Array = plataforma["centro"]
		var t: Array = plataforma["tamano"]
		_caja_colision(Vector3(c[0], c[1], 0), Vector3(t[0], t[1], 3.0))
	# Puente: cajas rotadas siguiendo la catenaria de tablones.
	for segmento in nivel["puente_segmentos"]:
		var a := Vector2(segmento[0][0], segmento[0][1])
		var b := Vector2(segmento[1][0], segmento[1][1])
		var centro := (a + b) * 0.5
		var largo := a.distance_to(b) + 0.25
		_caja_colision(Vector3(centro.x, centro.y - 0.12, 0), Vector3(largo, 0.24, 2.2), (b - a).angle())
	# Paredes invisibles para no salir del nivel de prueba.
	_caja_colision(Vector3(-12.2, 0, 0), Vector3(0.5, 16, 3))
	_caja_colision(Vector3(12.4, 0, 0), Vector3(0.5, 16, 3))

func _crear_jugador() -> void:
	jugador = CharacterBody3D.new()
	jugador.set_script(PlayerScript)
	jugador.name = "Explorador"
	add_child(jugador)
	jugador.configurar(balance, nivel["cuerda"])

func _crear_cristales() -> void:
	for pos in nivel["cristales"]:
		var cristal := Area3D.new()
		cristal.set_script(CrystalScript)
		cristal.position = Vector3(pos[0], pos[1], 0)
		add_child(cristal)
		cristal.recogido.connect(_on_cristal_recogido)
		cristales.append(cristal)

func _nueva_expedicion(contar := true) -> void:
	mochila_cristales = 0
	bateria = 1.0
	profundidad_max_expedicion = 0.0
	jugando = true
	for cristal in cristales:
		cristal.reiniciar()
	var spawn: Array = nivel["spawn"]
	jugador.global_position = Vector3(spawn[0], spawn[1], 0)
	jugador.velocity = Vector3.ZERO
	jugador.en_cuerda = false
	if contar:
		guardado["expediciones"] = int(guardado["expediciones"]) + 1
		SaveData.guardar(guardado)
	panel_resultados.visible = false
	_actualizar_hud()

func _process(delta: float) -> void:
	if jugando:
		bateria = maxf(0.0, bateria - delta / float(balance["lampara"]["bateria_segundos"]))
		jugador.ajustar_lampara(bateria)
		var profundidad := _profundidad_actual()
		profundidad_max_expedicion = maxf(profundidad_max_expedicion, profundidad)
		if bateria <= 0.0:
			_rescate()
		if Input.is_action_just_pressed("accion"):
			_accion_contextual()
	_actualizar_camara(delta)
	_actualizar_hud()
	_actualizar_aviso()

func _profundidad_actual() -> float:
	var spawn_y: float = nivel["spawn"][1]
	return maxf(0.0, spawn_y - jugador.global_position.y) * float(balance["profundidad"]["metros_por_unidad"])

func _actualizar_camara(delta: float) -> void:
	var objetivo := Vector3(
		clampf(jugador.global_position.x * 0.72, -4.2, 5.2),
		clampf(jugador.global_position.y * 0.75 + 0.9, -2.0, 1.7),
		17.5)
	camara.position = camara.position.lerp(objetivo, minf(1.0, delta * 3.5))
	camara.look_at(Vector3(camara.position.x, camara.position.y - 0.25, 0), Vector3.UP)

func _en_campamento() -> bool:
	var camp: Dictionary = nivel["campamento"]
	return jugador.global_position.x >= camp["x_min"] and jugador.global_position.x <= camp["x_max"] and absf(jugador.global_position.y - camp["y"]) < 1.2

func _accion_contextual() -> void:
	if not jugando:
		return
	if _en_campamento() and mochila_cristales > 0:
		_extraer()

func _on_cristal_recogido(cristal: Area3D) -> void:
	if not jugando:
		return
	if mochila_cristales >= int(balance["mochila"]["capacidad_cristales"]):
		etiqueta_aviso.text = "Mochila llena: vuelve al campamento a extraer"
		return
	mochila_cristales += 1
	cristal.consumir()
	_actualizar_hud()

func _extraer() -> void:
	var valor := mochila_cristales * int(balance["mochila"]["valor_por_cristal"])
	guardado["asegurado"] = int(guardado["asegurado"]) + valor
	guardado["mejor_profundidad"] = maxf(float(guardado["mejor_profundidad"]), profundidad_max_expedicion)
	SaveData.guardar(guardado)
	jugando = false
	etiqueta_resultados.text = "¡Extracción segura!\n\nCristales: %d  (+%d minerales)\nProfundidad máxima: %.0f m\nTotal asegurado: %d minerales\nMejor profundidad: %.0f m" % [
		mochila_cristales, valor, profundidad_max_expedicion,
		int(guardado["asegurado"]), float(guardado["mejor_profundidad"])]
	panel_resultados.visible = true

func _rescate() -> void:
	# Sin luz te rescatan: pierdes parte del botín no asegurado.
	var perdidos := int(floor(mochila_cristales * float(balance["rescate"]["fraccion_botin_perdido"])))
	mochila_cristales -= perdidos
	bateria = float(balance["lampara"]["bateria_rescate"]) / 100.0
	var spawn: Array = nivel["spawn"]
	jugador.global_position = Vector3(spawn[0], spawn[1], 0)
	jugador.velocity = Vector3.ZERO
	jugador.en_cuerda = false
	etiqueta_aviso.text = "Sin luz: te rescataron y perdiste %d cristales" % perdidos

# --- HUD y controles táctiles -------------------------------------------------

func _estilo_panel() -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.02, 0.1, 0.14, 0.82)
	estilo.corner_radius_top_left = 14
	estilo.corner_radius_top_right = 14
	estilo.corner_radius_bottom_left = 14
	estilo.corner_radius_bottom_right = 14
	estilo.content_margin_left = 16
	estilo.content_margin_right = 16
	estilo.content_margin_top = 10
	estilo.content_margin_bottom = 10
	return estilo

func _crear_hud() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _estilo_panel())
	panel.position = Vector2(16, 14)
	capa.add_child(panel)
	etiqueta_hud = Label.new()
	etiqueta_hud.add_theme_font_size_override("font_size", 24)
	etiqueta_hud.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	panel.add_child(etiqueta_hud)
	etiqueta_objetivo = Label.new()
	etiqueta_objetivo.text = "Baja por la cuerda, recoge cristales y extrae en el campamento"
	etiqueta_objetivo.add_theme_font_size_override("font_size", 22)
	etiqueta_objetivo.add_theme_color_override("font_color", Color(1.0, 0.9, 0.65))
	etiqueta_objetivo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	etiqueta_objetivo.position = Vector2(-330, 66)
	etiqueta_objetivo.size = Vector2(660, 34)
	etiqueta_objetivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	capa.add_child(etiqueta_objetivo)
	etiqueta_aviso = Label.new()
	etiqueta_aviso.add_theme_font_size_override("font_size", 24)
	etiqueta_aviso.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))
	etiqueta_aviso.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	etiqueta_aviso.position = Vector2(-360, -118)
	etiqueta_aviso.size = Vector2(720, 36)
	etiqueta_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	capa.add_child(etiqueta_aviso)
	# Botones táctiles grandes: izquierda/derecha abajo a la izquierda,
	# salto y acción abajo a la derecha.
	_boton_tactil(capa, "◀", Vector2(24, -124), Control.PRESET_BOTTOM_LEFT,
		func(pulsado: bool) -> void: jugador.tactil_izquierda = pulsado)
	_boton_tactil(capa, "▶", Vector2(148, -124), Control.PRESET_BOTTOM_LEFT,
		func(pulsado: bool) -> void: jugador.tactil_derecha = pulsado)
	boton_salto = _boton_tactil(capa, "SALTO", Vector2(-264, -124), Control.PRESET_BOTTOM_RIGHT,
		func(pulsado: bool) -> void: jugador.tactil_salto = pulsado)
	boton_accion = _boton_tactil(capa, "ACCIÓN", Vector2(-132, -124), Control.PRESET_BOTTOM_RIGHT,
		func(pulsado: bool) -> void:
			jugador.tactil_abajo = pulsado
			if pulsado:
				_accion_contextual())
	# Panel de resultados de extracción.
	panel_resultados = PanelContainer.new()
	panel_resultados.add_theme_stylebox_override("panel", _estilo_panel())
	panel_resultados.set_anchors_preset(Control.PRESET_CENTER)
	panel_resultados.position = Vector2(-260, -190)
	panel_resultados.size = Vector2(520, 380)
	capa.add_child(panel_resultados)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 22)
	panel_resultados.add_child(caja)
	etiqueta_resultados = Label.new()
	etiqueta_resultados.add_theme_font_size_override("font_size", 27)
	etiqueta_resultados.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	etiqueta_resultados.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(etiqueta_resultados)
	var boton_nueva := Button.new()
	boton_nueva.text = "Nueva expedición"
	boton_nueva.custom_minimum_size = Vector2(0, 72)
	boton_nueva.add_theme_font_size_override("font_size", 28)
	boton_nueva.pressed.connect(func() -> void: _nueva_expedicion(true))
	caja.add_child(boton_nueva)
	panel_resultados.visible = false

func _boton_tactil(capa: CanvasLayer, texto: String, desplazamiento: Vector2, ancla: int, al_cambiar: Callable) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.add_theme_font_size_override("font_size", 26)
	boton.set_anchors_preset(ancla)
	boton.position = desplazamiento
	boton.size = Vector2(112, 100)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.05, 0.16, 0.22, 0.72)
	estilo.corner_radius_top_left = 20
	estilo.corner_radius_top_right = 20
	estilo.corner_radius_bottom_left = 20
	estilo.corner_radius_bottom_right = 20
	estilo.border_color = Color(0.55, 0.8, 0.9, 0.8)
	estilo.set_border_width_all(2)
	boton.add_theme_stylebox_override("normal", estilo)
	boton.add_theme_stylebox_override("hover", estilo)
	boton.add_theme_stylebox_override("pressed", estilo)
	boton.button_down.connect(func() -> void: al_cambiar.call(true))
	boton.button_up.connect(func() -> void: al_cambiar.call(false))
	capa.add_child(boton)
	return boton

func _actualizar_hud() -> void:
	if not etiqueta_hud:
		return
	var capacidad := int(balance["mochila"]["capacidad_cristales"])
	var valor := mochila_cristales * int(balance["mochila"]["valor_por_cristal"])
	etiqueta_hud.text = "Mochila %d/%d (%d min)  ·  Prof. %.0f m  ·  Luz %d%%  ·  Asegurado %d" % [
		mochila_cristales, capacidad, valor, _profundidad_actual(),
		int(round(bateria * 100.0)), int(guardado["asegurado"])]

func _actualizar_aviso() -> void:
	if not jugando:
		etiqueta_aviso.text = ""
		return
	if jugador.en_cuerda:
		etiqueta_aviso.text = "En la cuerda: SALTO sube · ACCIÓN baja"
		boton_salto.text = "SUBIR"
		boton_accion.text = "BAJAR"
	else:
		boton_salto.text = "SALTO"
		boton_accion.text = "ACCIÓN"
		if _en_campamento() and mochila_cristales > 0:
			etiqueta_aviso.text = "Campamento: pulsa ACCIÓN (E) para extraer"
		elif jugador.cerca_de_cuerda():
			etiqueta_aviso.text = "Cuerda: pulsa ACCIÓN (S) para bajar"
		elif etiqueta_aviso.text.begins_with("Campamento") or etiqueta_aviso.text.begins_with("Cuerda") or etiqueta_aviso.text.begins_with("En la cuerda"):
			etiqueta_aviso.text = ""

# --- Prueba automática y captura (verificación sin PC) ------------------------

func _ejecutar_prueba() -> void:
	# Prueba de humo: caer al suelo, caminar, recoger, bajar, extraer, reiniciar.
	await get_tree().create_timer(0.6).timeout
	assert(jugador.is_on_floor(), "El jugador debería estar sobre el campamento")
	var x0 := jugador.global_position.x
	Input.action_press("mover_izquierda")
	await get_tree().create_timer(0.8).timeout
	Input.action_release("mover_izquierda")
	assert(jugador.global_position.x < x0 - 0.8, "El jugador debería caminar a la izquierda")
	# Recoger un cristal teletransportándose junto a él (valida Area3D + mochila).
	jugador.global_position = cristales[3].global_position + Vector3(0, 0.2, 0)
	await get_tree().create_timer(0.5).timeout
	assert(mochila_cristales >= 1, "Debería recoger al menos 1 cristal")
	assert(_profundidad_actual() > 8.0, "La repisa baja debería marcar profundidad")
	# Extraer en el campamento y comprobar guardado.
	var asegurado_antes := int(guardado["asegurado"])
	var valor_esperado := mochila_cristales * int(balance["mochila"]["valor_por_cristal"])
	jugador.global_position = Vector3(6.2, 1.05, 0)
	await get_tree().create_timer(0.4).timeout
	_accion_contextual()
	assert(not jugando and panel_resultados.visible, "Debería mostrar resultados")
	assert(int(guardado["asegurado"]) == asegurado_antes + valor_esperado, "Debería asegurar el valor de la mochila")
	_nueva_expedicion(true)
	assert(jugando and mochila_cristales == 0 and bateria == 1.0, "Nueva expedición debería reiniciar")
	print("TEST_OK movimiento+recoleccion+profundidad+extraccion+reinicio")
	get_tree().quit(0)

func _tomar_captura() -> void:
	await get_tree().create_timer(1.2).timeout
	var imagen := get_viewport().get_texture().get_image()
	imagen.save_png("res://build/screenshot.png")
	print("SCREENSHOT_OK ", imagen.get_width(), "x", imagen.get_height())
	get_tree().quit(0)
