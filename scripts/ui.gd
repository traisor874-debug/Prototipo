# ui.gd — Interfaz de Descenso Infinito v1 (táctil primero, 1280x720).
# HUD limpio, un solo objetivo visible, paneles redondeados sin saturación.
# Main escucha las señales y llama a los métodos de actualización.
extends CanvasLayer
class_name InterfazJuego

signal comprar(mejora: String)
signal vender
signal viajar(campamento: int)
signal prestigiar
signal nueva_partida
signal continuar
signal reiniciar_guardado
signal volumen_cambiado(valor: float)
signal silencio_cambiado(valor: bool)
signal pausa_cambiada(en_pausa: bool)
signal viaje_solicitado

const EconomiaScript := preload("res://scripts/economia.gd")

# Estado de botones táctiles que main lee cada frame.
var entrada := {"izq": false, "der": false, "saltar": false,
	"accion": false, "subir": false, "bajar": false}

const COLOR_PANEL := Color(0.05, 0.11, 0.14, 0.82)
const COLOR_PANEL_HUD := Color(0.04, 0.09, 0.12, 0.62)
const COLOR_BORDE := Color(0.35, 0.75, 0.8, 0.38)
const COLOR_BORDE_HUD := Color(0.35, 0.75, 0.8, 0.32)
const COLOR_AMBAR := Color(1.0, 0.78, 0.42)
const COLOR_TEXTO := Color(0.94, 0.97, 0.98)
const COLOR_SUAVE := Color(0.72, 0.83, 0.86)

var _hud: Control
var _etiqueta_minerales: Label
var _etiqueta_por_segundo: Label
var _etiqueta_fragmentos: Label
var _etiqueta_objetivo: Label
var _etiqueta_profundidad: Label
var _etiqueta_zona: Label
var _etiqueta_mochila: Label
var _barra_bateria: ProgressBar
var _barra_salud: ProgressBar
var _etiqueta_contexto: Label
var _etiqueta_toast: Label
var _toast_t := 0.0
var _etiqueta_tutorial: Label
var _botones_cuerda: Array[Button] = []
var _boton_accion: Button
var _boton_viaje: Button

var _titulo: Control
var _boton_continuar: Button
var _ayuda: Control
var _panel_tienda: Control
var _tarjetas: Dictionary = {}
var _etiqueta_tienda_minerales: Label
var _panel_viaje: Control
var _lista_viaje: VBoxContainer
var _panel_logros: Control
var _lista_logros: VBoxContainer
var _panel_pausa: Control
var _slider_volumen: HSlider
var _check_silencio: CheckBox
var _dialogo_confirmar: ConfirmationDialog
var _panel_offline: Control
var _etiqueta_offline: Label
var _estado_ref: Dictionary = {}

func _ready() -> void:
	layer = 10
	_construir_hud()
	_construir_titulo()
	_construir_tienda()
	_construir_viaje()
	_construir_logros()
	_construir_pausa()
	_construir_offline()
	_dialogo_confirmar = ConfirmationDialog.new()
	_dialogo_confirmar.title = "¿Borrar la partida?"
	_dialogo_confirmar.dialog_text = "Se perderán minerales, mejoras, reliquias y logros.\nEsta acción no se puede deshacer."
	_dialogo_confirmar.ok_button_text = "Sí, borrar todo"
	_dialogo_confirmar.cancel_button_text = "Cancelar"
	_dialogo_confirmar.confirmed.connect(func() -> void: reiniciar_guardado.emit())
	add_child(_dialogo_confirmar)

func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt
		_etiqueta_toast.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)
		if _toast_t <= 0.0:
			_etiqueta_toast.visible = false

# ---------------------------------------------------------------- piezas base
func _estilo_panel(hud: bool = false) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = COLOR_PANEL_HUD if hud else COLOR_PANEL
	estilo.border_color = COLOR_BORDE_HUD if hud else COLOR_BORDE
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(12 if hud else 14)
	estilo.set_content_margin_all(7 if hud else 14)
	estilo.shadow_color = Color(0, 0, 0, 0.30)
	estilo.shadow_size = 4 if hud else 6
	return estilo

func _panel(padre: Control, anclas: Rect2, hud: bool = false) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _estilo_panel(hud))
	panel.anchor_left = anclas.position.x
	panel.anchor_top = anclas.position.y
	panel.anchor_right = anclas.position.x + anclas.size.x
	panel.anchor_bottom = anclas.position.y + anclas.size.y
	panel.offset_left = 0
	panel.offset_top = 0
	panel.offset_right = 0
	panel.offset_bottom = 0
	padre.add_child(panel)
	return panel

func _etiqueta(texto: String, tamano: int = 17, color: Color = COLOR_TEXTO,
		alineacion: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	etiqueta.add_theme_constant_override("shadow_offset_x", 1)
	etiqueta.add_theme_constant_override("shadow_offset_y", 1)
	etiqueta.horizontal_alignment = alineacion
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_OFF
	etiqueta.clip_text = true
	return etiqueta

func _ajustar(etiqueta: Label) -> Label:
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return etiqueta

func _boton(texto: String, tamano: int = 20, principal: bool = false) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.add_theme_font_size_override("font_size", tamano)
	boton.custom_minimum_size = Vector2(0, 48)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.72, 0.46, 0.16, 0.88) if principal else Color(0.10, 0.24, 0.30, 0.82)
	normal.border_color = COLOR_AMBAR if principal else COLOR_BORDE
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(11)
	normal.set_content_margin_all(9)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover.bg_color.lightened(0.18)
	var presionado := normal.duplicate() as StyleBoxFlat
	presionado.bg_color = presionado.bg_color.darkened(0.18)
	var deshabilitado := normal.duplicate() as StyleBoxFlat
	deshabilitado.bg_color = Color(0.16, 0.18, 0.20, 0.75)
	deshabilitado.border_color = Color(0.4, 0.42, 0.45, 0.6)
	boton.add_theme_stylebox_override("normal", normal)
	boton.add_theme_stylebox_override("hover", hover)
	boton.add_theme_stylebox_override("pressed", presionado)
	boton.add_theme_stylebox_override("disabled", deshabilitado)
	boton.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	boton.add_theme_color_override("font_disabled_color", Color(0.62, 0.65, 0.68))
	return boton

func _barra(color: Color) -> ProgressBar:
	var barra := ProgressBar.new()
	barra.min_value = 0
	barra.max_value = 100
	barra.value = 100
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(148, 12)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0, 0, 0, 0.55)
	fondo.set_corner_radius_all(6)
	fondo.border_color = Color(1, 1, 1, 0.25)
	fondo.set_border_width_all(1)
	var relleno := StyleBoxFlat.new()
	relleno.bg_color = color
	relleno.set_corner_radius_all(6)
	barra.add_theme_stylebox_override("background", fondo)
	barra.add_theme_stylebox_override("fill", relleno)
	return barra

func _fijar_color_barra(barra: ProgressBar, color: Color) -> void:
	var relleno := barra.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	relleno.bg_color = color
	barra.add_theme_stylebox_override("fill", relleno)

# ---------------------------------------------------------------- HUD
func _construir_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)

	# Arriba a la izquierda: minerales e ingreso.
	var panel_recursos := _panel(_hud, Rect2(0.010, 0.014, 0.175, 0.115), true)
	var caja_recursos := VBoxContainer.new()
	caja_recursos.add_theme_constant_override("separation", 0)
	panel_recursos.add_child(caja_recursos)
	_etiqueta_minerales = _etiqueta("◆ 0", 24, COLOR_AMBAR)
	caja_recursos.add_child(_etiqueta_minerales)
	_etiqueta_por_segundo = _etiqueta("", 15, COLOR_SUAVE)
	caja_recursos.add_child(_etiqueta_por_segundo)
	_etiqueta_fragmentos = _ajustar(_etiqueta("", 15, Color(1.0, 0.62, 0.35)))
	caja_recursos.add_child(_etiqueta_fragmentos)

	# Arriba al centro: un solo objetivo.
	var panel_objetivo := _panel(_hud, Rect2(0.32, 0.014, 0.36, 0.078), true)
	_etiqueta_objetivo = _etiqueta("", 17, COLOR_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)
	_etiqueta_objetivo.custom_minimum_size = Vector2(0, 26)
	_etiqueta_objetivo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel_objetivo.add_child(_etiqueta_objetivo)

	# Arriba a la derecha: profundidad y zona.
	# Borde derecho en 0.99: siempre quedan ~13 px de margen en pantalla.
	var panel_prof := _panel(_hud, Rect2(0.815, 0.014, 0.175, 0.108), true)
	var caja_prof := VBoxContainer.new()
	caja_prof.add_theme_constant_override("separation", 0)
	panel_prof.add_child(caja_prof)
	_etiqueta_profundidad = _etiqueta("0 m", 23, COLOR_TEXTO, HORIZONTAL_ALIGNMENT_RIGHT)
	_etiqueta_profundidad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja_prof.add_child(_etiqueta_profundidad)
	_etiqueta_zona = _etiqueta("Raíces y Piedra", 15, COLOR_SUAVE, HORIZONTAL_ALIGNMENT_RIGHT)
	_etiqueta_zona.custom_minimum_size = Vector2(0, 20)
	_etiqueta_zona.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja_prof.add_child(_etiqueta_zona)

	# Abajo a la izquierda (sobre los botones): mochila, batería, salud.
	var panel_estado := _panel(_hud, Rect2(0.010, 0.700, 0.175, 0.10), true)
	var caja_estado := VBoxContainer.new()
	caja_estado.add_theme_constant_override("separation", 4)
	panel_estado.add_child(caja_estado)
	_etiqueta_mochila = _etiqueta("Mochila 0/8", 17)
	caja_estado.add_child(_etiqueta_mochila)
	var fila_bateria := HBoxContainer.new()
	fila_bateria.add_child(_etiqueta("Luz ", 15, COLOR_SUAVE))
	_barra_bateria = _barra(Color(1.0, 0.82, 0.35))
	fila_bateria.add_child(_barra_bateria)
	caja_estado.add_child(fila_bateria)
	var fila_salud := HBoxContainer.new()
	fila_salud.add_child(_etiqueta("❤", 16, Color(1, 0.45, 0.45)))
	_barra_salud = _barra(Color(0.95, 0.35, 0.38))
	fila_salud.add_child(_barra_salud)
	caja_estado.add_child(fila_salud)

	# Contexto (interactuar) y tutorial, centrados abajo.
	_etiqueta_contexto = _ajustar(_etiqueta("", 19, COLOR_AMBAR, HORIZONTAL_ALIGNMENT_CENTER))
	_etiqueta_contexto.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_etiqueta_contexto.position = Vector2(-320, -138)
	_etiqueta_contexto.size = Vector2(640, 32)
	_hud.add_child(_etiqueta_contexto)
	_etiqueta_tutorial = _ajustar(_etiqueta("", 17, COLOR_TEXTO, HORIZONTAL_ALIGNMENT_CENTER))
	_etiqueta_tutorial.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_etiqueta_tutorial.position = Vector2(-410, -104)
	_etiqueta_tutorial.size = Vector2(820, 32)
	_hud.add_child(_etiqueta_tutorial)

	# Toast central.
	_etiqueta_toast = _ajustar(_etiqueta("", 24, COLOR_AMBAR, HORIZONTAL_ALIGNMENT_CENTER))
	_etiqueta_toast.set_anchors_preset(Control.PRESET_CENTER)
	_etiqueta_toast.position = Vector2(-430, -150)
	_etiqueta_toast.size = Vector2(860, 72)
	_etiqueta_toast.visible = false
	_hud.add_child(_etiqueta_toast)

	# Botones pequeños: pausa y logros.
	var boton_pausa := _boton("⏸", 20)
	boton_pausa.custom_minimum_size = Vector2(48, 48)
	boton_pausa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	boton_pausa.position = Vector2(-60, 84)
	boton_pausa.mouse_filter = Control.MOUSE_FILTER_STOP
	boton_pausa.pressed.connect(func() -> void: abrir_pausa())
	_hud.add_child(boton_pausa)
	var boton_logros := _boton("🏆", 20)
	boton_logros.custom_minimum_size = Vector2(48, 48)
	boton_logros.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	boton_logros.position = Vector2(-116, 84)
	boton_logros.mouse_filter = Control.MOUSE_FILTER_STOP
	boton_logros.pressed.connect(func() -> void: abrir_logros())
	_hud.add_child(boton_logros)

	_botones_tactiles()

func _boton_tactil(texto: String, clave: String, posicion: Vector2,
		tamano: float, ancla: int) -> Button:
	var boton := _boton(texto, 26)
	boton.custom_minimum_size = Vector2(tamano, tamano)
	boton.set_anchors_preset(ancla)
	boton.position = posicion
	boton.mouse_filter = Control.MOUSE_FILTER_STOP
	boton.modulate.a = 0.78
	var estilo := boton.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	estilo.set_corner_radius_all(int(tamano * 0.5))
	boton.add_theme_stylebox_override("normal", estilo)
	var estilo_p := boton.get_theme_stylebox("pressed").duplicate() as StyleBoxFlat
	estilo_p.set_corner_radius_all(int(tamano * 0.5))
	boton.add_theme_stylebox_override("pressed", estilo_p)
	boton.button_down.connect(func() -> void: entrada[clave] = true)
	boton.button_up.connect(func() -> void: entrada[clave] = false)
	_hud.add_child(boton)
	return boton

func _botones_tactiles() -> void:
	_boton_tactil("◀", "izq", Vector2(18, -116), 92, Control.PRESET_BOTTOM_LEFT)
	_boton_tactil("▶", "der", Vector2(122, -116), 92, Control.PRESET_BOTTOM_LEFT)
	_boton_accion = _boton_tactil("⛏", "accion", Vector2(-128, -128), 104,
		Control.PRESET_BOTTOM_RIGHT)
	_boton_tactil("Salto", "saltar", Vector2(-232, -116), 92, Control.PRESET_BOTTOM_RIGHT)
	var subir := _boton_tactil("⬆", "subir", Vector2(-116, -220), 92,
		Control.PRESET_BOTTOM_RIGHT)
	var bajar := _boton_tactil("⬇", "bajar", Vector2(-232, -220), 92,
		Control.PRESET_BOTTOM_RIGHT)
	_boton_viaje = _boton("🪢 Cabrestante", 20, true)
	_boton_viaje.custom_minimum_size = Vector2(196, 56)
	_boton_viaje.modulate.a = 0.9
	_boton_viaje.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_boton_viaje.position = Vector2(-440, -202)
	_boton_viaje.mouse_filter = Control.MOUSE_FILTER_STOP
	_boton_viaje.visible = false
	_boton_viaje.pressed.connect(func() -> void: viaje_solicitado.emit())
	_hud.add_child(_boton_viaje)
	_botones_cuerda = [subir, bajar]
	for boton in _botones_cuerda:
		boton.visible = false

func fijar_botones_cuerda(visible: bool) -> void:
	for boton in _botones_cuerda:
		boton.visible = visible
	if not visible:
		entrada["subir"] = false
		entrada["bajar"] = false

func fijar_boton_viaje(visible: bool) -> void:
	_boton_viaje.visible = visible

func fijar_texto_accion(texto: String) -> void:
	_boton_accion.text = texto

# datos: {minerales, por_segundo, fragmentos, profundidad, zona, mochila,
#         capacidad, valor_mochila, bateria, bateria_max, salud, salud_max}
func actualizar_hud(datos: Dictionary) -> void:
	_etiqueta_minerales.text = "◆ " + EconomiaScript.formato_numero(float(datos["minerales"]))
	var por_segundo := float(datos["por_segundo"])
	_etiqueta_por_segundo.text = ("+%s ◆/seg" % EconomiaScript.formato_numero(por_segundo)) \
		if por_segundo > 0.01 else "Sin producción automática"
	var fragmentos := int(datos["fragmentos"])
	_etiqueta_fragmentos.text = ("✦ %d Fragmentos del Núcleo" % fragmentos) if fragmentos > 0 else ""
	_etiqueta_profundidad.text = "%d m" % int(datos["profundidad"])
	_etiqueta_zona.text = str(datos["zona"])
	_etiqueta_mochila.text = "Mochila %d/%d  (≈◆%s)" % [int(datos["mochila"]),
		int(datos["capacidad"]), EconomiaScript.formato_numero(float(datos["valor_mochila"]))]
	var fraccion_bateria := clampf(float(datos["bateria"]) / maxf(1.0, float(datos["bateria_max"])), 0.0, 1.0)
	_barra_bateria.value = fraccion_bateria * 100.0
	_fijar_color_barra(_barra_bateria,
		Color(0.95, 0.3, 0.25) if fraccion_bateria < 0.22 else Color(1.0, 0.82, 0.35))
	_barra_salud.value = clampf(float(datos["salud"]) / maxf(1.0, float(datos["salud_max"])), 0.0, 1.0) * 100.0

func mostrar_objetivo(texto: String) -> void:
	_etiqueta_objetivo.text = "✦ " + texto

func mostrar_contexto(texto: String) -> void:
	_etiqueta_contexto.text = texto

func mostrar_tutorial(texto: String) -> void:
	_etiqueta_tutorial.text = texto

func mostrar_toast(texto: String, color: Color = COLOR_AMBAR) -> void:
	_etiqueta_toast.text = texto
	_etiqueta_toast.add_theme_color_override("font_color", color)
	_etiqueta_toast.modulate.a = 1.0
	_etiqueta_toast.visible = true
	_toast_t = 3.2

func fijar_hud_visible(visible: bool) -> void:
	_hud.visible = visible

# ---------------------------------------------------------------- título y ayuda
func _pantalla_completa() -> Control:
	var pantalla := Control.new()
	pantalla.set_anchors_preset(Control.PRESET_FULL_RECT)
	pantalla.mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Color(0.01, 0.05, 0.08, 0.62)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	pantalla.add_child(fondo)
	add_child(pantalla)
	pantalla.visible = false
	return pantalla

func _construir_titulo() -> void:
	_titulo = _pantalla_completa()
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_CENTER)
	caja.position = Vector2(-280, -260)
	caja.size = Vector2(560, 520)
	caja.add_theme_constant_override("separation", 12)
	_titulo.add_child(caja)
	caja.add_child(_etiqueta("DESCENSO", 68, COLOR_AMBAR, HORIZONTAL_ALIGNMENT_CENTER))
	caja.add_child(_etiqueta("INFINITO", 68, COLOR_TEXTO, HORIZONTAL_ALIGNMENT_CENTER))
	caja.add_child(_ajustar(_etiqueta("Baja a la sima, mina, extrae… y no te quedes sin luz.",
		20, COLOR_SUAVE, HORIZONTAL_ALIGNMENT_CENTER)))
	_boton_continuar = _boton("▶  Continuar expedición", 25, true)
	_boton_continuar.custom_minimum_size = Vector2(0, 60)
	_boton_continuar.pressed.connect(func() -> void: continuar.emit())
	caja.add_child(_boton_continuar)
	var boton_nueva := _boton("✦  Nueva partida", 24)
	boton_nueva.custom_minimum_size = Vector2(0, 56)
	boton_nueva.pressed.connect(func() -> void: nueva_partida.emit())
	caja.add_child(boton_nueva)
	var boton_ayuda := _boton("Cómo jugar", 22)
	boton_ayuda.pressed.connect(func() -> void: _ayuda.visible = true)
	caja.add_child(boton_ayuda)

	_ayuda = _pantalla_completa()
	var panel := _panel(_ayuda, Rect2(0.22, 0.10, 0.56, 0.80))
	var caja_ayuda := VBoxContainer.new()
	caja_ayuda.add_theme_constant_override("separation", 10)
	panel.add_child(caja_ayuda)
	caja_ayuda.add_child(_etiqueta("Cómo jugar", 32, COLOR_AMBAR, HORIZONTAL_ALIGNMENT_CENTER))
	caja_ayuda.add_child(_ajustar(_etiqueta(
		"⛏  Mina las vetas brillantes y llena tu mochila.\n" +
		"🏕  Vuelve a un campamento para vender y mejorar tu equipo.\n" +
		"Luz  Tu lámpara se apaga con el tiempo: si se acaba, te rescatan y pierdes parte del botín.\n" +
		"•  Cuidado con murciélagos, cangrejos de roca, lava y derrumbes.\n" +
		"  Agárrate a las cuerdas para subir y bajar entre repisas.\n" +
		"✦  Llega al Núcleo (220 m) y sella la expedición para ganar Fragmentos permanentes.\n\n" +
		"Controles: botones táctiles o flechas/WASD, Espacio para saltar, E para minar e interactuar.",
		20)))
	var boton_cerrar := _boton("¡A descender!", 24, true)
	boton_cerrar.pressed.connect(func() -> void: _ayuda.visible = false)
	caja_ayuda.add_child(boton_cerrar)

func mostrar_titulo(hay_guardado: bool) -> void:
	_titulo.visible = true
	_boton_continuar.visible = hay_guardado
	fijar_hud_visible(false)

func ocultar_titulo() -> void:
	_titulo.visible = false
	_ayuda.visible = false
	fijar_hud_visible(true)

# ---------------------------------------------------------------- tienda
func _construir_tienda() -> void:
	_panel_tienda = _pantalla_completa()
	var panel := _panel(_panel_tienda, Rect2(0.17, 0.07, 0.66, 0.86))
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 10)
	panel.add_child(caja)
	var cabecera := HBoxContainer.new()
	cabecera.add_child(_etiqueta("🏕 Campamento — Mejoras", 29, COLOR_AMBAR))
	var espaciador := Control.new()
	espaciador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(espaciador)
	_etiqueta_tienda_minerales = _etiqueta("◆ 0", 26, COLOR_AMBAR)
	cabecera.add_child(_etiqueta_tienda_minerales)
	caja.add_child(cabecera)
	var boton_vender := _boton("◆ Vender botín", 24, true)
	boton_vender.name = "BotonVender"
	boton_vender.pressed.connect(func() -> void: vender.emit())
	caja.add_child(boton_vender)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	caja.add_child(scroll)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 10)
	scroll.add_child(lista)
	var mejoras: Dictionary = EconomiaScript.balance()["mejoras"]
	for mejora in ["pico", "mochila", "lampara", "botas", "arnes", "refineria", "dron", "bots"]:
		var def: Dictionary = mejoras[mejora]
		var tarjeta := PanelContainer.new()
		var estilo := _estilo_panel()
		estilo.bg_color = Color(0.08, 0.16, 0.20, 0.78)
		tarjeta.add_theme_stylebox_override("panel", estilo)
		lista.add_child(tarjeta)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 10)
		tarjeta.add_child(fila)
		var textos := VBoxContainer.new()
		textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		textos.add_theme_constant_override("separation", 2)
		fila.add_child(textos)
		var titulo := _etiqueta(str(def["nombre"]), 23)
		textos.add_child(titulo)
		textos.add_child(_ajustar(_etiqueta(str(def["descripcion"]), 17, COLOR_SUAVE)))
		var pips := _etiqueta("", 15, COLOR_AMBAR)
		textos.add_child(pips)
		var boton := _boton("", 22, true)
		boton.custom_minimum_size = Vector2(164, 60)
		var id: String = mejora
		boton.pressed.connect(func() -> void: comprar.emit(id))
		fila.add_child(boton)
		_tarjetas[mejora] = {"titulo": titulo, "pips": pips, "boton": boton}
	var boton_cerrar := _boton("Seguir explorando", 22)
	boton_cerrar.pressed.connect(func() -> void: cerrar_paneles())
	caja.add_child(boton_cerrar)

func abrir_tienda(estado: Dictionary) -> void:
	_estado_ref = estado
	cerrar_paneles()
	_panel_tienda.visible = true
	refrescar_tienda()

func refrescar_tienda() -> void:
	if _estado_ref.is_empty():
		return
	var estado := _estado_ref
	_etiqueta_tienda_minerales.text = "◆ " + EconomiaScript.formato_numero(float(estado["minerales"]))
	var boton_vender := _panel_tienda.find_child("BotonVender", true, false) as Button
	var valor := EconomiaScript.valor_mochila(estado)
	boton_vender.text = "◆ Vender botín  (+◆%s)" % EconomiaScript.formato_numero(valor)
	boton_vender.disabled = valor <= 0.0
	var mejoras: Dictionary = EconomiaScript.balance()["mejoras"]
	for mejora in _tarjetas.keys():
		var def: Dictionary = mejoras[mejora]
		var nivel := EconomiaScript.nivel(estado, mejora)
		var nivel_max := int(def["nivel_max"])
		var tarjeta: Dictionary = _tarjetas[mejora]
		(tarjeta["titulo"] as Label).text = "%s  ·  Nv. %d" % [def["nombre"], nivel]
		var pips := ""
		for i in nivel_max:
			pips += "●" if i < nivel else "○"
		(tarjeta["pips"] as Label).text = pips
		var boton := tarjeta["boton"] as Button
		var costo := EconomiaScript.costo_mejora(estado, mejora)
		if costo < 0:
			boton.text = "MÁXIMO"
			boton.disabled = true
		else:
			boton.text = "◆ %s" % EconomiaScript.formato_numero(costo)
			boton.disabled = float(estado["minerales"]) < costo

# ---------------------------------------------------------------- viaje / prestigio
func _construir_viaje() -> void:
	_panel_viaje = _pantalla_completa()
	var panel := _panel(_panel_viaje, Rect2(0.27, 0.12, 0.46, 0.76))
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	panel.add_child(caja)
	caja.add_child(_etiqueta("🪢 Cabrestante — Viajar", 29, COLOR_AMBAR,
		HORIZONTAL_ALIGNMENT_CENTER))
	caja.add_child(_ajustar(_etiqueta("La manivela te lleva a cualquier campamento descubierto.",
		18, COLOR_SUAVE, HORIZONTAL_ALIGNMENT_CENTER)))
	_lista_viaje = VBoxContainer.new()
	_lista_viaje.add_theme_constant_override("separation", 10)
	_lista_viaje.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caja.add_child(_lista_viaje)
	var boton_cerrar := _boton("Cerrar", 22)
	boton_cerrar.pressed.connect(func() -> void: cerrar_paneles())
	caja.add_child(boton_cerrar)

# campamentos: [{indice, nombre, profundidad, desbloqueado, actual}]
# prestigio: {visible, fragmentos, puede}
func abrir_viaje(campamentos: Array, prestigio: Dictionary) -> void:
	cerrar_paneles()
	_panel_viaje.visible = true
	for hijo in _lista_viaje.get_children():
		hijo.queue_free()
	for campamento in campamentos:
		var texto := "🏕 %s  (%d m)" % [campamento["nombre"], int(campamento["profundidad"])]
		if bool(campamento["actual"]):
			texto += "  ·  estás aquí"
		elif not bool(campamento["desbloqueado"]):
			texto = "✕ Campamento sin descubrir  (%d m)" % int(campamento["profundidad"])
		var boton := _boton(texto, 22, bool(campamento["desbloqueado"]) and not bool(campamento["actual"]))
		boton.disabled = not bool(campamento["desbloqueado"]) or bool(campamento["actual"])
		var indice := int(campamento["indice"])
		boton.pressed.connect(func() -> void: viajar.emit(indice))
		_lista_viaje.add_child(boton)
	if bool(prestigio.get("visible", false)):
		var separador := HSeparator.new()
		_lista_viaje.add_child(separador)
		_lista_viaje.add_child(_ajustar(_etiqueta(
			"Sellar la expedición reinicia minerales y mejoras, pero ganas Fragmentos del Núcleo (+10% ingreso cada uno, para siempre).",
			18, COLOR_SUAVE, HORIZONTAL_ALIGNMENT_CENTER)))
		var boton_prestigio := _boton("✦ Sellar la expedición  (+%d ✦)" % int(prestigio["fragmentos"]),
			24, true)
		boton_prestigio.disabled = not bool(prestigio["puede"])
		boton_prestigio.pressed.connect(func() -> void: prestigiar.emit())
		_lista_viaje.add_child(boton_prestigio)

# ---------------------------------------------------------------- logros
func _construir_logros() -> void:
	_panel_logros = _pantalla_completa()
	var panel := _panel(_panel_logros, Rect2(0.23, 0.08, 0.54, 0.84))
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 10)
	panel.add_child(caja)
	caja.add_child(_etiqueta("🏆 Logros", 30, COLOR_AMBAR, HORIZONTAL_ALIGNMENT_CENTER))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	caja.add_child(scroll)
	_lista_logros = VBoxContainer.new()
	_lista_logros.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_logros.add_theme_constant_override("separation", 8)
	scroll.add_child(_lista_logros)
	var boton_cerrar := _boton("Cerrar", 22)
	boton_cerrar.pressed.connect(func() -> void: cerrar_paneles())
	caja.add_child(boton_cerrar)

var _definiciones_logros: Array = []
var _estado_logros: Dictionary = {}

func registrar_logros(definiciones: Array, estado: Dictionary) -> void:
	_definiciones_logros = definiciones
	_estado_logros = estado

func abrir_logros() -> void:
	cerrar_paneles()
	_panel_logros.visible = true
	for hijo in _lista_logros.get_children():
		hijo.queue_free()
	var conseguidos: Array = _estado_logros.get("logros", [])
	for definicion in _definiciones_logros:
		var tiene := str(definicion["id"]) in conseguidos
		var texto := "%s %s — %s" % ["🏆" if tiene else "✕",
			definicion["nombre"], definicion["descripcion"]]
		_lista_logros.add_child(_ajustar(_etiqueta(texto, 20,
			COLOR_AMBAR if tiene else COLOR_SUAVE)))

# ---------------------------------------------------------------- pausa / ajustes
func _construir_pausa() -> void:
	_panel_pausa = _pantalla_completa()
	var panel := _panel(_panel_pausa, Rect2(0.31, 0.14, 0.38, 0.72))
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	panel.add_child(caja)
	caja.add_child(_etiqueta("⏸ Pausa", 32, COLOR_AMBAR, HORIZONTAL_ALIGNMENT_CENTER))
	caja.add_child(_etiqueta("Volumen", 20))
	_slider_volumen = HSlider.new()
	_slider_volumen.min_value = 0.0
	_slider_volumen.max_value = 1.0
	_slider_volumen.step = 0.05
	_slider_volumen.value = 0.8
	_slider_volumen.custom_minimum_size = Vector2(0, 38)
	_slider_volumen.value_changed.connect(
		func(valor: float) -> void: volumen_cambiado.emit(valor))
	caja.add_child(_slider_volumen)
	_check_silencio = CheckBox.new()
	_check_silencio.text = "Silencio"
	_check_silencio.add_theme_font_size_override("font_size", 22)
	_check_silencio.toggled.connect(
		func(valor: bool) -> void: silencio_cambiado.emit(valor))
	caja.add_child(_check_silencio)
	var boton_ayuda := _boton("Cómo jugar", 22)
	boton_ayuda.pressed.connect(func() -> void: _ayuda.visible = true)
	caja.add_child(boton_ayuda)
	var boton_borrar := _boton("Borrar partida…", 22)
	boton_borrar.pressed.connect(func() -> void: _dialogo_confirmar.popup_centered())
	caja.add_child(boton_borrar)
	var boton_seguir := _boton("▶ Seguir jugando", 24, true)
	boton_seguir.pressed.connect(func() -> void: cerrar_paneles())
	caja.add_child(boton_seguir)

func abrir_pausa() -> void:
	cerrar_paneles()
	_panel_pausa.visible = true
	pausa_cambiada.emit(true)

func fijar_ajustes(volumen: float, silencio: bool) -> void:
	_slider_volumen.set_value_no_signal(volumen)
	_check_silencio.set_pressed_no_signal(silencio)

# ---------------------------------------------------------------- offline
func _construir_offline() -> void:
	_panel_offline = _pantalla_completa()
	var panel := _panel(_panel_offline, Rect2(0.29, 0.30, 0.42, 0.40))
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	panel.add_child(caja)
	caja.add_child(_etiqueta("✦ Mientras no estabas…", 28, COLOR_AMBAR,
		HORIZONTAL_ALIGNMENT_CENTER))
	_etiqueta_offline = _ajustar(_etiqueta("", 22, COLOR_TEXTO, HORIZONTAL_ALIGNMENT_CENTER))
	caja.add_child(_etiqueta_offline)
	var boton := _boton("¡Genial!", 24, true)
	boton.pressed.connect(func() -> void: cerrar_paneles())
	caja.add_child(boton)

func mostrar_offline(cantidad: float, segundos: float) -> void:
	var horas := int(segundos) / 3600
	var minutos := (int(segundos) % 3600) / 60
	_etiqueta_offline.text = "Tus bots excavaron durante %dh %02dmin\ny consiguieron ◆ %s minerales." % [
		horas, minutos, EconomiaScript.formato_numero(cantidad)]
	cerrar_paneles()
	_panel_offline.visible = true

# ---------------------------------------------------------------- paneles
func panel_abierto() -> bool:
	return _panel_tienda.visible or _panel_viaje.visible or _panel_logros.visible \
		or _panel_pausa.visible or _panel_offline.visible or _ayuda.visible

func cerrar_paneles() -> void:
	var estaba_en_pausa := _panel_pausa.visible
	_panel_tienda.visible = false
	_panel_viaje.visible = false
	_panel_logros.visible = false
	_panel_pausa.visible = false
	_panel_offline.visible = false
	_ayuda.visible = false
	if estaba_en_pausa:
		pausa_cambiada.emit(false)
