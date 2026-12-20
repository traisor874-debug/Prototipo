# economia.gd — Lógica pura y testeable de Descenso Infinito v1.
# Sin dependencia de escenas: todo son funciones estáticas sobre diccionarios.
# Los números viven en data/balance.json; aquí hay una copia por defecto
# idéntica para que los tests y el juego funcionen aunque falte el JSON.
extends RefCounted
class_name Economia

const VERSION_GUARDADO := 2

# ---------------------------------------------------------------- balance
static var _balance: Dictionary = {}

static func balance() -> Dictionary:
	if _balance.is_empty():
		_balance = _balance_por_defecto()
		var ruta := "res://data/balance.json"
		if FileAccess.file_exists(ruta):
			var texto := FileAccess.get_file_as_string(ruta)
			var datos: Variant = JSON.parse_string(texto)
			if datos is Dictionary:
				_fusionar(_balance, datos)
	return _balance

static func _fusionar(destino: Dictionary, origen: Dictionary) -> void:
	for clave in origen.keys():
		if clave.begins_with("_"):
			continue
		if destino.get(clave) is Dictionary and origen[clave] is Dictionary:
			_fusionar(destino[clave], origen[clave])
		else:
			destino[clave] = origen[clave]

static func _balance_por_defecto() -> Dictionary:
	return {
		"jugador": {"velocidad": 5.2, "salto": 8.6, "gravedad": 20.0,
			"velocidad_cuerda": 3.0, "salud_max": 100.0},
		"bateria": {"segundos_base": 180.0, "segundos_por_nivel": 35.0,
			"radio_base": 9.0, "radio_por_nivel": 1.1, "recarga_campamento": 25.0},
		"mochila": {"capacidad_base": 8, "capacidad_por_nivel": 6},
		"pico": {"dano_base": 10.0, "dano_por_nivel": 7.0,
			"golpes_por_segundo_base": 1.6, "golpes_por_nivel": 0.14},
		"botas": {"velocidad_por_nivel": 0.45, "salto_por_nivel": 0.35},
		"arnes": {"cuerda_por_nivel": 0.55},
		"refineria": {"multiplicador_por_nivel": 0.18},
		"dron": {"velocidad_base": 6.5, "velocidad_por_nivel": 0.9},
		"bots": {"minerales_por_segundo": 0.55},
		"rescate": {"fraccion_botin_perdido": 0.4},
		"offline": {"horas_max": 8.0, "fraccion": 0.6},
		"prestigio": {"divisor": 5000.0, "bonus_por_fragmento": 0.10,
			"profundidad_meta": 220.0},
		"vetas": {"unidades_min": 6, "unidades_max": 12,
			"reaparicion_segundos": 60.0},
		"minerales": {
			"cobre": {"nombre": "Cobre", "valor": 5, "zona": 0, "vida_por_unidad": 30.0,
				"color": [0.85, 0.45, 0.25]},
			"cristal": {"nombre": "Cristal violeta", "valor": 18, "zona": 1, "vida_por_unidad": 55.0,
				"color": [0.62, 0.35, 1.0]},
			"jade": {"nombre": "Jade fluvial", "valor": 45, "zona": 2, "vida_por_unidad": 95.0,
				"color": [0.2, 0.9, 0.65]},
			"obsidiana": {"nombre": "Obsidiana", "valor": 90, "zona": 3, "vida_por_unidad": 150.0,
				"color": [0.16, 0.12, 0.28]},
			"oro": {"nombre": "Oro magmático", "valor": 160, "zona": 3, "vida_por_unidad": 210.0,
				"color": [1.0, 0.62, 0.15]},
		},
		"mejoras": {
			"pico": {"nombre": "Pico", "descripcion": "Más daño y golpes más rápidos al minar.",
				"costo_base": 40, "crecimiento": 1.16, "nivel_max": 11},
			"mochila": {"nombre": "Mochila", "descripcion": "+6 espacios de botín por nivel.",
				"costo_base": 35, "crecimiento": 1.15, "nivel_max": 11},
			"lampara": {"nombre": "Lámpara", "descripcion": "Más batería y un radio de luz mayor.",
				"costo_base": 50, "crecimiento": 1.15, "nivel_max": 9},
			"botas": {"nombre": "Botas", "descripcion": "Corres y saltas mejor en la sima.",
				"costo_base": 45, "crecimiento": 1.15, "nivel_max": 7},
			"arnes": {"nombre": "Arnés", "descripcion": "Subes y bajas cuerdas mucho más rápido.",
				"costo_base": 60, "crecimiento": 1.14, "nivel_max": 7},
			"refineria": {"nombre": "Refinería", "descripcion": "+18% al vender botín, por nivel.",
				"costo_base": 120, "crecimiento": 1.17, "nivel_max": 9},
			"dron": {"nombre": "Dron recolector", "descripcion": "Recoge solo los minerales que sueltes al minar.",
				"costo_base": 150, "crecimiento": 1.18, "nivel_max": 6},
			"bots": {"nombre": "Bot excavador", "descripcion": "Trabaja en tus campamentos y genera minerales solo.",
				"costo_base": 100, "crecimiento": 1.16, "nivel_max": 11},
		},
		"zonas": [
			{"nombre": "Raíces y Piedra", "desde": 0.0, "hasta": 50.0},
			{"nombre": "Cavernas de Cristal", "desde": 50.0, "hasta": 110.0},
			{"nombre": "Río Subterráneo y Ruinas", "desde": 110.0, "hasta": 170.0},
			{"nombre": "Bosque de Hongos y Magma", "desde": 170.0, "hasta": 230.0},
		],
	}

# ---------------------------------------------------------------- estado
static func estado_nuevo() -> Dictionary:
	return {
		"version": VERSION_GUARDADO,
		"minerales": 0.0,
		"total_ganado": 0.0,          # histórico de la expedición (para prestigio)
		"total_ganado_global": 0.0,
		"fragmentos": 0,              # Fragmentos del Núcleo (prestigio)
		"compras": {"pico": 0, "mochila": 0, "lampara": 0, "botas": 0,
			"arnes": 0, "refineria": 0, "dron": 0, "bots": 0},
		"mochila": {},                # mineral_id -> unidades sin asegurar
		"reliquias": [],              # ids encontrados (permanentes)
		"logros": [],
		"campamentos": [0],           # índices desbloqueados
		"profundidad_max": 0.0,
		"objetivo": 0,
		"ajustes": {"volumen": 0.8, "silencio": false},
		"estadisticas": {"vetas_minadas": 0, "unidades_minadas": 0, "ventas": 0,
			"mejoras_compradas": 0, "rescates": 0, "prestigios": 0,
			"enemigos_evitados": 0},
		"ultimo_guardado": 0,
		"jugado_antes": false,
	}

static func normalizar_estado(datos: Variant) -> Dictionary:
	# Acepta guardados viejos/parciales y rellena lo que falte.
	var estado := estado_nuevo()
	if datos is Dictionary:
		_fusionar(estado, datos)
	estado["version"] = VERSION_GUARDADO
	# JSON devuelve los números como float: restaurar enteros donde importa
	# (p. ej. `1 in campamentos` fallaría con [0.0, 1.0]).
	estado["fragmentos"] = int(estado["fragmentos"])
	estado["objetivo"] = int(estado["objetivo"])
	estado["ultimo_guardado"] = int(estado["ultimo_guardado"])
	estado["campamentos"] = estado["campamentos"].map(func(c: Variant) -> int: return int(c))
	for mejora in estado["compras"].keys():
		estado["compras"][mejora] = int(estado["compras"][mejora])
	for mineral in estado["mochila"].keys():
		estado["mochila"][mineral] = int(estado["mochila"][mineral])
	for clave in estado["estadisticas"].keys():
		estado["estadisticas"][clave] = int(estado["estadisticas"][clave])
	return estado

# Nivel visible (empieza en 1); "compras" es cuántas veces se mejoró.
static func nivel(estado: Dictionary, mejora: String) -> int:
	return int(estado["compras"].get(mejora, 0)) + 1

static func tiene_reliquia(estado: Dictionary, reliquia: String) -> bool:
	return reliquia in estado["reliquias"]

# ---------------------------------------------------------------- mejoras
static func costo_mejora(estado: Dictionary, mejora: String) -> int:
	var def: Dictionary = balance()["mejoras"][mejora]
	var compras := int(estado["compras"].get(mejora, 0))
	if nivel(estado, mejora) >= int(def["nivel_max"]):
		return -1  # al máximo
	return int(round(float(def["costo_base"]) * pow(float(def["crecimiento"]), compras)))

static func comprar_mejora(estado: Dictionary, mejora: String) -> Dictionary:
	# Devuelve {ok, costo, motivo}. Muta el estado solo si ok.
	var costo := costo_mejora(estado, mejora)
	if costo < 0:
		return {"ok": false, "costo": 0, "motivo": "maximo"}
	if float(estado["minerales"]) < costo:
		return {"ok": false, "costo": costo, "motivo": "sin_minerales"}
	estado["minerales"] = float(estado["minerales"]) - costo
	estado["compras"][mejora] = int(estado["compras"].get(mejora, 0)) + 1
	estado["estadisticas"]["mejoras_compradas"] = int(estado["estadisticas"]["mejoras_compradas"]) + 1
	return {"ok": true, "costo": costo, "motivo": ""}

# ---------------------------------------------------------------- stats derivados
static func capacidad_mochila(estado: Dictionary) -> int:
	var b: Dictionary = balance()["mochila"]
	return int(b["capacidad_base"]) + int(b["capacidad_por_nivel"]) * int(estado["compras"]["mochila"])

static func unidades_mochila(estado: Dictionary) -> int:
	var total := 0
	for id in estado["mochila"].keys():
		total += int(estado["mochila"][id])
	return total

static func dano_pico(estado: Dictionary) -> float:
	var b: Dictionary = balance()["pico"]
	return float(b["dano_base"]) + float(b["dano_por_nivel"]) * int(estado["compras"]["pico"])

static func golpes_por_segundo(estado: Dictionary) -> float:
	var b: Dictionary = balance()["pico"]
	return float(b["golpes_por_segundo_base"]) + float(b["golpes_por_nivel"]) * int(estado["compras"]["pico"])

static func bateria_max(estado: Dictionary) -> float:
	var b: Dictionary = balance()["bateria"]
	var segundos := float(b["segundos_base"]) + float(b["segundos_por_nivel"]) * int(estado["compras"]["lampara"])
	if tiene_reliquia(estado, "corazon_cristal"):
		segundos *= 1.5  # reliquia zona 2: +50% batería
	return segundos

static func radio_lampara(estado: Dictionary) -> float:
	var b: Dictionary = balance()["bateria"]
	return float(b["radio_base"]) + float(b["radio_por_nivel"]) * int(estado["compras"]["lampara"])

static func velocidad(estado: Dictionary) -> float:
	var v := float(balance()["jugador"]["velocidad"]) \
		+ float(balance()["botas"]["velocidad_por_nivel"]) * int(estado["compras"]["botas"])
	if tiene_reliquia(estado, "pluma_rio"):
		v *= 1.2  # reliquia zona 3: +20% velocidad
	return v

static func fuerza_salto(estado: Dictionary) -> float:
	return float(balance()["jugador"]["salto"]) \
		+ float(balance()["botas"]["salto_por_nivel"]) * int(estado["compras"]["botas"])

static func velocidad_cuerda(estado: Dictionary) -> float:
	return float(balance()["jugador"]["velocidad_cuerda"]) \
		+ float(balance()["arnes"]["cuerda_por_nivel"]) * int(estado["compras"]["arnes"])

static func multiplicador_venta(estado: Dictionary) -> float:
	var m := 1.0 + float(balance()["refineria"]["multiplicador_por_nivel"]) * int(estado["compras"]["refineria"])
	if tiene_reliquia(estado, "moneda_raiz"):
		m *= 1.25  # reliquia zona 1: +25% venta
	m *= 1.0 + float(balance()["prestigio"]["bonus_por_fragmento"]) * int(estado["fragmentos"])
	return m

static func cantidad_drones(estado: Dictionary) -> int:
	return int(estado["compras"]["dron"])  # 0 = aún no tienes dron

static func velocidad_dron(estado: Dictionary) -> float:
	var b: Dictionary = balance()["dron"]
	return float(b["velocidad_base"]) + float(b["velocidad_por_nivel"]) * int(estado["compras"]["dron"])

static func cantidad_bots(estado: Dictionary) -> int:
	return int(estado["compras"]["bots"])

static func ingreso_por_segundo(estado: Dictionary) -> float:
	# Los bots rinden más cuanto más profundo sea tu campamento más hondo.
	var campamentos: Array = estado["campamentos"]
	var zona_max := 0
	for c in campamentos:
		zona_max = maxi(zona_max, int(c))
	var factor_zona := 1.0 + 0.9 * zona_max
	var ingreso := cantidad_bots(estado) * float(balance()["bots"]["minerales_por_segundo"]) * factor_zona
	if tiene_reliquia(estado, "engranaje_magma"):
		ingreso *= 2.0  # reliquia zona 4: producción de bots x2
	ingreso *= 1.0 + float(balance()["prestigio"]["bonus_por_fragmento"]) * int(estado["fragmentos"])
	return ingreso

# ---------------------------------------------------------------- minado y venta
static func valor_mineral(mineral: String) -> int:
	return int(balance()["minerales"][mineral]["valor"])

static func vida_por_unidad(mineral: String) -> float:
	return float(balance()["minerales"][mineral]["vida_por_unidad"])

static func color_mineral(mineral: String) -> Color:
	var c: Array = balance()["minerales"][mineral]["color"]
	return Color(float(c[0]), float(c[1]), float(c[2]))

static func nombre_mineral(mineral: String) -> String:
	return str(balance()["minerales"][mineral]["nombre"])

# Un golpe de pico sobre una veta. `veta` = {mineral, vida_restante, unidades_restantes}.
# Devuelve {unidades_soltadas, agotada}. La vida se reparte por unidad.
static func golpear_veta(estado: Dictionary, veta: Dictionary) -> Dictionary:
	if int(veta["unidades_restantes"]) <= 0:
		return {"unidades_soltadas": 0, "agotada": true}
	veta["vida_restante"] = float(veta["vida_restante"]) - dano_pico(estado)
	var soltadas := 0
	var vida_unidad := vida_por_unidad(str(veta["mineral"]))
	while float(veta["vida_restante"]) <= 0.0 and int(veta["unidades_restantes"]) > 0:
		veta["unidades_restantes"] = int(veta["unidades_restantes"]) - 1
		soltadas += 1
		if int(veta["unidades_restantes"]) > 0:
			veta["vida_restante"] = float(veta["vida_restante"]) + vida_unidad
	estado["estadisticas"]["unidades_minadas"] = int(estado["estadisticas"]["unidades_minadas"]) + soltadas
	return {"unidades_soltadas": soltadas,
		"agotada": int(veta["unidades_restantes"]) <= 0}

# Mete una unidad en la mochila si cabe. Devuelve true si entró.
static func guardar_en_mochila(estado: Dictionary, mineral: String) -> bool:
	if unidades_mochila(estado) >= capacidad_mochila(estado):
		return false
	estado["mochila"][mineral] = int(estado["mochila"].get(mineral, 0)) + 1
	return true

static func valor_mochila(estado: Dictionary) -> float:
	var bruto := 0.0
	for id in estado["mochila"].keys():
		bruto += valor_mineral(str(id)) * int(estado["mochila"][id])
	return bruto * multiplicador_venta(estado)

# Vende todo el botín. Devuelve minerales ganados (0 si la mochila está vacía).
static func vender_mochila(estado: Dictionary) -> float:
	var ganado := valor_mochila(estado)
	if ganado <= 0.0:
		return 0.0
	estado["mochila"] = {}
	estado["minerales"] = float(estado["minerales"]) + ganado
	estado["total_ganado"] = float(estado["total_ganado"]) + ganado
	estado["total_ganado_global"] = float(estado["total_ganado_global"]) + ganado
	estado["estadisticas"]["ventas"] = int(estado["estadisticas"]["ventas"]) + 1
	return ganado

# ---------------------------------------------------------------- automatización / offline
static func tick_automatizacion(estado: Dictionary, segundos: float) -> float:
	var ganado := ingreso_por_segundo(estado) * segundos
	if ganado > 0.0:
		estado["minerales"] = float(estado["minerales"]) + ganado
		estado["total_ganado"] = float(estado["total_ganado"]) + ganado
		estado["total_ganado_global"] = float(estado["total_ganado_global"]) + ganado
	return ganado

static func ganancia_offline(estado: Dictionary, segundos_ausente: float) -> float:
	var b: Dictionary = balance()["offline"]
	var segundos := clampf(segundos_ausente, 0.0, float(b["horas_max"]) * 3600.0)
	return ingreso_por_segundo(estado) * segundos * float(b["fraccion"])

# ---------------------------------------------------------------- peligro / rescate
static func aplicar_dano(salud: float, dano: float) -> Dictionary:
	var nueva := maxf(0.0, salud - dano)
	return {"salud": nueva, "muerto": nueva <= 0.0}

# Al ser rescatado pierdes el 40% del botín no asegurado (redondeo por mineral).
# Devuelve cuántas unidades se perdieron.
static func aplicar_rescate(estado: Dictionary) -> int:
	var fraccion := float(balance()["rescate"]["fraccion_botin_perdido"])
	var perdidas := 0
	for id in estado["mochila"].keys():
		var cantidad := int(estado["mochila"][id])
		var pierde := int(round(cantidad * fraccion))
		perdidas += pierde
		if cantidad - pierde <= 0:
			estado["mochila"].erase(id)
		else:
			estado["mochila"][id] = cantidad - pierde
	estado["estadisticas"]["rescates"] = int(estado["estadisticas"]["rescates"]) + 1
	return perdidas

# ---------------------------------------------------------------- zonas y puertas
static func zona_de_profundidad(profundidad: float) -> int:
	var zonas: Array = balance()["zonas"]
	for i in zonas.size():
		if profundidad < float(zonas[i]["hasta"]):
			return i
	return zonas.size() - 1

static func nombre_zona(indice: int) -> String:
	return str(balance()["zonas"][clampi(indice, 0, 3)]["nombre"])

# Requisito para cruzar a la zona `destino` (1..3). {ok, texto}
static func requisito_zona(estado: Dictionary, destino: int) -> Dictionary:
	match destino:
		1:
			var ok := nivel(estado, "lampara") >= 2 or nivel(estado, "pico") >= 2
			return {"ok": ok, "texto": "Necesitas Lámpara nv.2 o Pico nv.2"}
		2:
			var ok := nivel(estado, "botas") >= 2
			return {"ok": ok, "texto": "Necesitas Botas nv.2 para cruzar el río"}
		3:
			var ok := nivel(estado, "arnes") >= 2 and nivel(estado, "lampara") >= 4
			return {"ok": ok, "texto": "Necesitas Arnés nv.2 y Lámpara nv.4"}
	return {"ok": true, "texto": ""}

# ---------------------------------------------------------------- prestigio
static func fragmentos_al_prestigiar(estado: Dictionary) -> int:
	var divisor := float(balance()["prestigio"]["divisor"])
	return int(floor(sqrt(maxf(0.0, float(estado["total_ganado"])) / divisor)))

static func puede_prestigiar(estado: Dictionary) -> bool:
	return float(estado["profundidad_max"]) >= float(balance()["prestigio"]["profundidad_meta"]) \
		and fragmentos_al_prestigiar(estado) >= 1

# Sella la expedición: reinicia minerales/mejoras/mochila/campamentos,
# conserva reliquias, logros, fragmentos y ajustes. Devuelve fragmentos ganados.
static func prestigiar(estado: Dictionary) -> int:
	var ganados := fragmentos_al_prestigiar(estado)
	estado["fragmentos"] = int(estado["fragmentos"]) + ganados
	estado["minerales"] = 0.0
	estado["total_ganado"] = 0.0
	estado["mochila"] = {}
	estado["campamentos"] = [0]
	estado["profundidad_max"] = 0.0
	estado["objetivo"] = 0
	for mejora in estado["compras"].keys():
		estado["compras"][mejora] = 0
	estado["estadisticas"]["prestigios"] = int(estado["estadisticas"]["prestigios"]) + 1
	return ganados

# ---------------------------------------------------------------- formato
static func formato_numero(valor: float) -> String:
	var v := absf(valor)
	var signo := "-" if valor < 0.0 else ""
	if v >= 1_000_000.0:
		return signo + ("%.2fM" % (v / 1_000_000.0)).replace(".00", "")
	if v >= 10_000.0:
		return signo + ("%.1fk" % (v / 1_000.0)).replace(".0", "")
	if v >= 1000.0:
		return signo + str(int(round(v)))
	return signo + str(int(floor(v)))
