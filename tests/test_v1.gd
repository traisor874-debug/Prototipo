# test_v1.gd — Tests headless de la lógica de Descenso Infinito v1.
# Ejecutar: godot --headless --path . --script tests/test_v1.gd
# Imprime una línea TEST_OK por prueba y sale con código 0 si todo pasa.
extends SceneTree

const EconomiaScript := preload("res://scripts/economia.gd")
const CargadorScript := preload("res://scripts/cargador_modelos.gd")
const AudioScript := preload("res://scripts/audio.gd")

var fallos := 0

func _init() -> void:
	_probar_minado()
	_probar_venta()
	_probar_mejoras()
	_probar_automatizacion_y_offline()
	_probar_prestigio()
	_probar_guardado()
	_probar_dano_y_rescate()
	_probar_zonas_y_puertas()
	_probar_cargador_y_audio()
	if fallos == 0:
		print("TEST_OK TODOS")
		quit(0)
	else:
		printerr("TEST_FALLO %d pruebas" % fallos)
		quit(1)

func _ok(nombre: String, condicion: bool) -> void:
	if condicion:
		print("TEST_OK " + nombre)
	else:
		fallos += 1
		printerr("TEST_FALLO " + nombre)

func _cerca(a: float, b: float) -> bool:
	return absf(a - b) < 0.01

func _probar_minado() -> void:
	var estado := EconomiaScript.estado_nuevo()
	var veta := {"mineral": "cobre", "vida_restante": EconomiaScript.vida_por_unidad("cobre"),
		"unidades_restantes": 3}
	var soltadas := 0
	for i in 30:
		var r := EconomiaScript.golpear_veta(estado, veta)
		soltadas += int(r["unidades_soltadas"])
		if bool(r["agotada"]):
			break
	_ok("minado_suelta_unidades", soltadas == 3)
	_ok("minado_cuenta_estadistica", int(estado["estadisticas"]["unidades_minadas"]) == 3)
	# La mochila tiene capacidad: llenarla y comprobar el rechazo.
	var lleno := true
	for i in EconomiaScript.capacidad_mochila(estado):
		lleno = lleno and EconomiaScript.guardar_en_mochila(estado, "cobre")
	_ok("mochila_se_llena", lleno)
	_ok("mochila_rechaza_extra", not EconomiaScript.guardar_en_mochila(estado, "cobre"))

func _probar_venta() -> void:
	var estado := EconomiaScript.estado_nuevo()
	estado["mochila"] = {"cobre": 4, "cristal": 2}
	var esperado := 4 * 5 + 2 * 18
	_ok("venta_valor", _cerca(EconomiaScript.valor_mochila(estado), float(esperado)))
	var ganado := EconomiaScript.vender_mochila(estado)
	_ok("venta_convierte", _cerca(ganado, float(esperado))
		and _cerca(float(estado["minerales"]), float(esperado))
		and EconomiaScript.unidades_mochila(estado) == 0)
	_ok("venta_vacia_es_cero", EconomiaScript.vender_mochila(estado) == 0.0)
	# Refinería + reliquia multiplican.
	estado["compras"]["refineria"] = 5
	estado["reliquias"] = ["moneda_raiz"]
	estado["mochila"] = {"oro": 1}
	_ok("venta_multiplicadores", _cerca(EconomiaScript.valor_mochila(estado),
		160.0 * (1.0 + 0.18 * 5) * 1.25))

func _probar_mejoras() -> void:
	var estado := EconomiaScript.estado_nuevo()
	_ok("primera_mejora_barata", EconomiaScript.costo_mejora(estado, "mochila") <= 60
		and EconomiaScript.costo_mejora(estado, "pico") <= 60)
	_ok("sin_minerales_no_compra",
		not bool(EconomiaScript.comprar_mejora(estado, "pico")["ok"]))
	estado["minerales"] = 1000.0
	var dano_antes := EconomiaScript.dano_pico(estado)
	var costo := EconomiaScript.costo_mejora(estado, "pico")
	var r := EconomiaScript.comprar_mejora(estado, "pico")
	_ok("compra_descuenta_y_mejora", bool(r["ok"])
		and _cerca(float(estado["minerales"]), 1000.0 - costo)
		and EconomiaScript.dano_pico(estado) > dano_antes
		and EconomiaScript.nivel(estado, "pico") == 2)
	_ok("costo_crece", EconomiaScript.costo_mejora(estado, "pico") > costo)
	# Nivel máximo.
	estado["minerales"] = 1e9
	for i in 30:
		EconomiaScript.comprar_mejora(estado, "botas")
	_ok("nivel_maximo", EconomiaScript.costo_mejora(estado, "botas") == -1
		and EconomiaScript.nivel(estado, "botas") == 7)
	# Efectos derivados.
	_ok("capacidad_crece", EconomiaScript.capacidad_mochila(estado) >= 8)
	estado["compras"]["dron"] = 2
	_ok("drones_contados", EconomiaScript.cantidad_drones(estado) == 2)

func _probar_automatizacion_y_offline() -> void:
	var estado := EconomiaScript.estado_nuevo()
	_ok("sin_bots_sin_ingreso", EconomiaScript.ingreso_por_segundo(estado) == 0.0)
	estado["compras"]["bots"] = 4
	estado["campamentos"] = [0, 1, 2]
	var por_segundo := EconomiaScript.ingreso_por_segundo(estado)
	_ok("ingreso_bots", por_segundo > 0.0)
	var ganado := EconomiaScript.tick_automatizacion(estado, 60.0)
	_ok("tick_automatizacion", _cerca(ganado, por_segundo * 60.0)
		and _cerca(float(estado["minerales"]), ganado))
	# Offline: 60% y tope de 8 horas.
	_ok("offline_60_porciento", _cerca(
		EconomiaScript.ganancia_offline(estado, 3600.0), por_segundo * 3600.0 * 0.6))
	_ok("offline_tope_8h", _cerca(
		EconomiaScript.ganancia_offline(estado, 100.0 * 3600.0),
		por_segundo * 8.0 * 3600.0 * 0.6))
	estado["reliquias"] = ["engranaje_magma"]
	_ok("reliquia_bots_x2", _cerca(EconomiaScript.ingreso_por_segundo(estado),
		por_segundo * 2.0))

func _probar_prestigio() -> void:
	var estado := EconomiaScript.estado_nuevo()
	estado["total_ganado"] = 5000.0 * 9.0  # sqrt(9) = 3 fragmentos
	_ok("prestigio_matematicas", EconomiaScript.fragmentos_al_prestigiar(estado) == 3)
	_ok("prestigio_requiere_profundidad", not EconomiaScript.puede_prestigiar(estado))
	estado["profundidad_max"] = 222.0
	_ok("prestigio_disponible", EconomiaScript.puede_prestigiar(estado))
	estado["minerales"] = 999.0
	estado["compras"]["pico"] = 5
	estado["reliquias"] = ["moneda_raiz"]
	estado["mochila"] = {"oro": 3}
	var ganados := EconomiaScript.prestigiar(estado)
	_ok("prestigio_reinicia_y_conserva", ganados == 3
		and int(estado["fragmentos"]) == 3
		and float(estado["minerales"]) == 0.0
		and int(estado["compras"]["pico"]) == 0
		and "moneda_raiz" in estado["reliquias"]
		and EconomiaScript.unidades_mochila(estado) == 0)
	estado["mochila"] = {"cobre": 10}
	# 3 fragmentos = +30%; la reliquia conservada suma su +25%.
	_ok("fragmentos_dan_bonus", _cerca(EconomiaScript.valor_mochila(estado),
		50.0 * 1.25 * 1.30))

func _probar_guardado() -> void:
	var estado := EconomiaScript.estado_nuevo()
	estado["minerales"] = 1234.5
	estado["compras"]["lampara"] = 3
	estado["reliquias"] = ["corazon_cristal"]
	estado["campamentos"] = [0, 1]
	estado["ajustes"]["volumen"] = 0.35
	var texto := JSON.stringify(estado)
	var recuperado := EconomiaScript.normalizar_estado(JSON.parse_string(texto))
	_ok("guardado_ida_y_vuelta",
		_cerca(float(recuperado["minerales"]), 1234.5)
		and int(recuperado["compras"]["lampara"]) == 3
		and "corazon_cristal" in recuperado["reliquias"]
		and 1 in recuperado["campamentos"]
		and _cerca(float(recuperado["ajustes"]["volumen"]), 0.35)
		and int(recuperado["version"]) == EconomiaScript.VERSION_GUARDADO)
	# Guardado parcial/viejo se completa sin caer.
	var parcial := EconomiaScript.normalizar_estado({"minerales": 7})
	_ok("guardado_parcial", _cerca(float(parcial["minerales"]), 7.0)
		and parcial.has("compras") and parcial.has("ajustes"))
	_ok("guardado_invalido", EconomiaScript.normalizar_estado(null).has("minerales"))

func _probar_dano_y_rescate() -> void:
	var r := EconomiaScript.aplicar_dano(100.0, 30.0)
	_ok("dano_resta", _cerca(float(r["salud"]), 70.0) and not bool(r["muerto"]))
	r = EconomiaScript.aplicar_dano(20.0, 50.0)
	_ok("dano_mata", _cerca(float(r["salud"]), 0.0) and bool(r["muerto"]))
	var estado := EconomiaScript.estado_nuevo()
	estado["mochila"] = {"cobre": 10, "oro": 5}
	var perdidas := EconomiaScript.aplicar_rescate(estado)
	_ok("rescate_pierde_40_porciento", perdidas == 6
		and int(estado["mochila"]["cobre"]) == 6
		and int(estado["mochila"]["oro"]) == 3)

func _probar_zonas_y_puertas() -> void:
	_ok("zona_superficie", EconomiaScript.zona_de_profundidad(0.0) == 0
		and EconomiaScript.zona_de_profundidad(49.9) == 0)
	_ok("zona_cristal", EconomiaScript.zona_de_profundidad(50.0) == 1
		and EconomiaScript.zona_de_profundidad(109.0) == 1)
	_ok("zona_rio", EconomiaScript.zona_de_profundidad(110.0) == 2
		and EconomiaScript.zona_de_profundidad(169.0) == 2)
	_ok("zona_magma", EconomiaScript.zona_de_profundidad(170.0) == 3
		and EconomiaScript.zona_de_profundidad(500.0) == 3)
	var estado := EconomiaScript.estado_nuevo()
	_ok("puerta_cristal_cerrada", not bool(EconomiaScript.requisito_zona(estado, 1)["ok"]))
	estado["compras"]["pico"] = 1
	_ok("puerta_cristal_con_pico", bool(EconomiaScript.requisito_zona(estado, 1)["ok"]))
	_ok("puerta_rio_cerrada", not bool(EconomiaScript.requisito_zona(estado, 2)["ok"]))
	estado["compras"]["botas"] = 1
	_ok("puerta_rio_con_botas", bool(EconomiaScript.requisito_zona(estado, 2)["ok"]))
	estado["compras"]["arnes"] = 1
	_ok("puerta_magma_requiere_lampara", not bool(EconomiaScript.requisito_zona(estado, 3)["ok"]))
	estado["compras"]["lampara"] = 3
	_ok("puerta_magma_abierta", bool(EconomiaScript.requisito_zona(estado, 3)["ok"]))

func _probar_cargador_y_audio() -> void:
	# Modelo inexistente: placeholder sin caer, con nodos del contrato.
	var explorador := CargadorScript.cargar_modelo("explorador")
	_ok("cargador_no_cae", explorador != null)
	if explorador != null:
		root.add_child(explorador)
		_ok("placeholder_nodos_contrato",
			CargadorScript.buscar(explorador, "Cadera") != null
			or CargadorScript.existe_modelo("explorador"))
		explorador.queue_free()
	var inventado := CargadorScript.cargar_modelo("modelo_que_no_existe")
	_ok("cargador_inventado_placeholder", inventado != null)
	if inventado != null:
		inventado.queue_free()
	# Audio sin archivos: play() en silencio, sin caer.
	var audio := AudioScript.new()
	root.add_child(audio)
	audio.play("pico_roca")
	audio.play("musica_cueva")
	audio.reproducir_musica()
	audio.fijar_volumen(0.5)
	audio.fijar_silencio(true)
	audio.play("click")
	_ok("audio_sin_archivos_no_cae", true)
	audio.queue_free()
	# Parser WAV: cabecera mínima PCM16 mono.
	var bytes := PackedByteArray()
	bytes.resize(44 + 8)
	bytes.encode_s32(0, 0x46464952)   # "RIFF" little-endian
	bytes.encode_s32(8, 0x45564157)   # "WAVE"
	bytes.encode_s32(12, 0x20746d66)  # "fmt "
	bytes.encode_u32(16, 16)
	bytes.encode_u16(20, 1)
	bytes.encode_u16(22, 1)
	bytes.encode_u32(24, 22050)
	bytes.encode_u16(34, 16)
	bytes.encode_s32(36, 0x61746164)  # "data"
	bytes.encode_u32(40, 8)
	var stream := AudioScript._wav_desde_bytes(bytes)
	_ok("audio_parser_wav", stream != null and stream.mix_rate == 22050)
