# main.gd — Descenso Infinito v1: orquestador del juego.
# Mundo (mundo.gd) + economía pura (economia.gd) + UI (ui.gd) + audio (audio.gd)
# + animación por rigs (animador.gd). Todo en español, táctil primero.
extends Node3D

const EconomiaScript := preload("res://scripts/economia.gd")
const Cargador := preload("res://scripts/cargador_modelos.gd")
const MundoScript := preload("res://scripts/mundo.gd")
const AnimadorScript := preload("res://scripts/animador.gd")
const AudioScript := preload("res://scripts/audio.gd")
const InterfazScript := preload("res://scripts/ui.gd")

const RUTA_GUARDADO := "user://descenso_infinito.json"
const NOMBRES_CAMPAMENTO := ["Campamento base", "Campamento de Cristal",
	"Campamento del Río", "Campamento de Magma"]
const PROFUNDIDADES_CAMPAMENTO := [0, 54, 114, 174]

const OBJETIVOS := [
	"Mina tu primera veta de cobre ⛏",
	"Vende el botín en el campamento 🏕",
	"Compra tu primera mejora",
	"Desciende hasta los 25 m",
	"Alcanza el Campamento de Cristal (-54 m)",
	"Automatiza: compra un dron o un bot ✦",
	"Alcanza el Campamento del Río (-114 m)",
	"Alcanza el Campamento de Magma (-174 m)",
	"Llega al Núcleo (-220 m) ✦",
	"Sella la expedición en el campamento profundo",
	"Sigue sellando expediciones y baja más rápido ✦",
]
const LOGROS := [
	{"id": "primera_veta", "nombre": "Primer golpe", "descripcion": "Mina tu primera unidad"},
	{"id": "primera_venta", "nombre": "Primer negocio", "descripcion": "Vende botín por primera vez"},
	{"id": "mil", "nombre": "Bolsillos llenos", "descripcion": "Gana 1 000 minerales en total"},
	{"id": "diez_mil", "nombre": "Magnate de la sima", "descripcion": "Gana 10 000 minerales en total"},
	{"id": "prof_50", "nombre": "Bajo las raíces", "descripcion": "Alcanza 50 m de profundidad"},
	{"id": "prof_110", "nombre": "Entre cristales", "descripcion": "Alcanza 110 m de profundidad"},
	{"id": "prof_170", "nombre": "Junto al río", "descripcion": "Alcanza 170 m de profundidad"},
	{"id": "prof_220", "nombre": "El Núcleo", "descripcion": "Alcanza 220 m de profundidad"},
	{"id": "primera_reliquia", "nombre": "Tesoro antiguo", "descripcion": "Encuentra una reliquia"},
	{"id": "todas_reliquias", "nombre": "Coleccionista", "descripcion": "Encuentra las 4 reliquias"},
	{"id": "dron", "nombre": "Compañero volador", "descripcion": "Compra un dron recolector"},
	{"id": "tres_bots", "nombre": "Cuadrilla", "descripcion": "Ten 3 bots excavadores"},
	{"id": "diez_mejoras", "nombre": "Equipo de élite", "descripcion": "Compra 10 mejoras"},
	{"id": "prestigio", "nombre": "Expedición sellada", "descripcion": "Sella una expedición"},
]

var estado: Dictionary
var hay_guardado := false
var mundo: Dictionary
var ui: InterfazJuego
var audio: AudioJuego

var jugador: CharacterBody3D
var modelo_jugador: Node3D
var animador: AnimadorExplorador
var camara: Camera3D
var ambiente: Environment
var lampara: OmniLight3D

var en_juego := false
var en_pausa := false
var salud := 100.0
var bateria := 180.0
var direccion := 1.0
var impulso := Vector3.ZERO
var invulnerable_t := 0.0
var coyote_t := 0.0
var buffer_salto_t := 0.0
var saltar_prev := false
var accion_prev := false
var vy_prev := 0.0
var en_suelo_prev := true
var trepando: Dictionary = {}
var campamento_cercano: Dictionary = {}
var ultimo_campamento := 0
var veta_objetivo: Dictionary = {}
var tiempo := 0.0
var zona_actual := 0
var guardado_t := 0.0
var hud_t := 0.0
var aviso_mochila_t := 0.0
var roca_t := 5.0
var viaje: Dictionary = {}
var fundido := 0.0
var fundido_objetivo := 0.0
var ultima_pos_segura := Vector3(5.0, 0.2, 0)  # última repisa pisada
var pos_anterior_control := Vector3.ZERO
var atascado_t := 0.0
var cuerda_espera_soltar := false  # tras coronar/bajar, no re-agarrar hasta soltar

var gotas: Array = []            # minerales soltados al minar
var drones: Array = []
var bots_visuales: Array = []
var textos: Array = []
var rocas_cayendo: Array = []
var geiseres: Array = []
var particulas_golpe: GPUParticles3D
var proceso_golpe: ParticleProcessMaterial
var velo_dano: ColorRect
var velo_oscuridad: ColorRect
var velo_fundido: ColorRect

# ---------------------------------------------------------------- arranque
func _ready() -> void:
	randomize()
	estado = _cargar_estado()
	_crear_entorno()
	mundo = MundoScript.new().construir(self)
	_crear_jugador()
	_crear_camara()
	_crear_efectos()
	_crear_geiseres()
	audio = AudioScript.new()
	add_child(audio)
	ui = InterfazScript.new()
	add_child(ui)
	_conectar_ui()
	ui.registrar_logros(LOGROS, estado)
	ui.fijar_ajustes(float(estado["ajustes"]["volumen"]), bool(estado["ajustes"]["silencio"]))
	audio.fijar_volumen(float(estado["ajustes"]["volumen"]))
	audio.fijar_silencio(bool(estado["ajustes"]["silencio"]))
	_preparar_mundo_segun_estado()
	_teletransportar_a_campamento(0)
	ui.mostrar_titulo(hay_guardado)
	ui.mostrar_objetivo(OBJETIVOS[clampi(int(estado["objetivo"]), 0, OBJETIVOS.size() - 1)])

func _crear_entorno() -> void:
	var entorno := WorldEnvironment.new()
	ambiente = Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.015, 0.05, 0.08)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.32, 0.42, 0.52)
	ambiente.ambient_light_energy = 0.78
	ambiente.fog_enabled = true
	ambiente.fog_light_color = Color(0.05, 0.10, 0.14)
	ambiente.fog_light_energy = 0.7
	ambiente.fog_density = 0.0075
	ambiente.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	ambiente.glow_enabled = true
	ambiente.glow_intensity = 0.55
	ambiente.glow_strength = 0.9
	ambiente.adjustment_enabled = true
	ambiente.adjustment_saturation = 1.08
	ambiente.adjustment_contrast = 1.04
	entorno.environment = ambiente
	add_child(entorno)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(0.75, 0.85, 1.0)
	sol.light_energy = 0.38
	sol.rotation_degrees = Vector3(-52, -28, 0)
	sol.shadow_enabled = false
	add_child(sol)

# Grading cohesivo por zona: interior de cueva, no cielo. Se interpola
# según la profundidad para que el cambio de zona sea gradual.
const GRADING := [
	{"fondo": Color(0.030, 0.085, 0.080), "ambiente": Color(0.34, 0.46, 0.42), "niebla": Color(0.045, 0.115, 0.105)},
	{"fondo": Color(0.055, 0.035, 0.125), "ambiente": Color(0.40, 0.34, 0.60), "niebla": Color(0.070, 0.045, 0.160)},
	{"fondo": Color(0.012, 0.095, 0.120), "ambiente": Color(0.28, 0.48, 0.52), "niebla": Color(0.025, 0.125, 0.155)},
	{"fondo": Color(0.095, 0.045, 0.028), "ambiente": Color(0.52, 0.35, 0.26), "niebla": Color(0.115, 0.055, 0.035)},
]

func _actualizar_grading(dt: float) -> void:
	if ambiente == null or jugador == null:
		return
	var prof := clampf(-jugador.global_position.y, 0.0, 230.0)
	var limites := [50.0, 110.0, 170.0]
	var zona := 0
	var mezcla := 0.0
	for i in limites.size():
		if prof > limites[i] - 9.0:
			zona = i
			mezcla = clampf((prof - (limites[i] - 9.0)) / 18.0, 0.0, 1.0)
	if prof >= 179.0:
		zona = 3
		mezcla = 0.0
	var a: Dictionary = GRADING[zona]
	var b: Dictionary = GRADING[mini(zona + 1, 3)]
	var k := minf(1.0, dt * 2.5)
	ambiente.background_color = ambiente.background_color.lerp(
		(a["fondo"] as Color).lerp(b["fondo"], mezcla), k)
	ambiente.ambient_light_color = ambiente.ambient_light_color.lerp(
		(a["ambiente"] as Color).lerp(b["ambiente"], mezcla), k)
	ambiente.fog_light_color = ambiente.fog_light_color.lerp(
		(a["niebla"] as Color).lerp(b["niebla"], mezcla), k)

func _crear_jugador() -> void:
	jugador = CharacterBody3D.new()
	jugador.name = "Explorador"
	var forma := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.34
	capsula.height = 1.5
	forma.shape = capsula
	forma.position.y = 0.82
	jugador.add_child(forma)
	jugador.floor_snap_length = 0.4
	jugador.safe_margin = 0.04
	modelo_jugador = Cargador.cargar_modelo("explorador")
	jugador.add_child(modelo_jugador)
	animador = AnimadorScript.new(modelo_jugador)
	animador.impacto_pico.connect(_al_impacto_pico)
	lampara = OmniLight3D.new()
	lampara.light_color = Color(1.0, 0.78, 0.45)
	lampara.light_energy = 1.9
	lampara.omni_range = 9.0
	lampara.omni_attenuation = 1.15
	lampara.position = Vector3(0.25, 1.6, 1.1)
	jugador.add_child(lampara)
	add_child(jugador)
	salud = float(EconomiaScript.balance()["jugador"]["salud_max"])
	bateria = EconomiaScript.bateria_max(estado)

func _crear_camara() -> void:
	camara = Camera3D.new()
	camara.fov = 50.0
	camara.position = Vector3(2.0, 2.0, 9.4)
	add_child(camara)
	camara.current = true

func _crear_efectos() -> void:
	particulas_golpe = GPUParticles3D.new()
	particulas_golpe.amount = 16
	particulas_golpe.lifetime = 0.55
	particulas_golpe.one_shot = true
	particulas_golpe.explosiveness = 0.92
	proceso_golpe = ParticleProcessMaterial.new()
	proceso_golpe.direction = Vector3(0, 1, 0)
	proceso_golpe.spread = 65.0
	proceso_golpe.initial_velocity_min = 1.6
	proceso_golpe.initial_velocity_max = 3.4
	proceso_golpe.gravity = Vector3(0, -7.5, 0)
	proceso_golpe.scale_min = 0.6
	proceso_golpe.scale_max = 1.3
	particulas_golpe.process_material = proceso_golpe
	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	quad.material = m
	particulas_golpe.draw_pass_1 = quad
	add_child(particulas_golpe)
	var capa := CanvasLayer.new()
	capa.layer = 5
	add_child(capa)
	velo_oscuridad = _velo(capa, Color(0, 0, 0, 0))
	velo_dano = _velo(capa, Color(0.85, 0.1, 0.08, 0))
	velo_fundido = _velo(capa, Color(0, 0, 0, 0))

func _velo(capa: CanvasLayer, color: Color) -> ColorRect:
	var velo := ColorRect.new()
	velo.color = color
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(velo)
	return velo

func _crear_geiseres() -> void:
	for pos in mundo["geiseres"]:
		var columna := MeshInstance3D.new()
		var cilindro := CylinderMesh.new()
		cilindro.top_radius = 0.42
		cilindro.bottom_radius = 0.62
		cilindro.height = 4.2
		columna.mesh = cilindro
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.65, 0.95, 1.0, 0.4)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		columna.material_override = m
		columna.position = pos + Vector3(0, 2.1, -0.2)
		columna.visible = false
		add_child(columna)
		geiseres.append({"posicion": pos, "columna": columna,
			"fase": randf() * 5.0, "golpeo": false})

func _conectar_ui() -> void:
	ui.comprar.connect(_al_comprar)
	ui.vender.connect(_al_vender)
	ui.viajar.connect(_al_viajar)
	ui.prestigiar.connect(_al_prestigiar)
	ui.nueva_partida.connect(_al_nueva_partida)
	ui.continuar.connect(_al_continuar)
	ui.reiniciar_guardado.connect(_al_reiniciar)
	ui.volumen_cambiado.connect(func(v: float) -> void:
		estado["ajustes"]["volumen"] = v
		audio.fijar_volumen(v)
		_guardar())
	ui.silencio_cambiado.connect(func(v: bool) -> void:
		estado["ajustes"]["silencio"] = v
		audio.fijar_silencio(v)
		_guardar())
	ui.viaje_solicitado.connect(func() -> void:
		if not campamento_cercano.is_empty():
			_abrir_viaje())
	ui.pausa_cambiada.connect(func(v: bool) -> void:
		en_pausa = v
		if v:
			_guardar())

# ---------------------------------------------------------------- guardado
func _cargar_estado() -> Dictionary:
	if FileAccess.file_exists(RUTA_GUARDADO):
		var datos: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_GUARDADO))
		if datos is Dictionary and int(datos.get("version", 0)) >= 1:
			hay_guardado = true
			return EconomiaScript.normalizar_estado(datos)
	return EconomiaScript.estado_nuevo()

func _guardar() -> void:
	if not en_juego and not hay_guardado:
		return
	estado["ultimo_guardado"] = int(Time.get_unix_time_from_system())
	var archivo := FileAccess.open(RUTA_GUARDADO, FileAccess.WRITE)
	if archivo != null:
		archivo.store_string(JSON.stringify(estado))
		hay_guardado = true

# ---------------------------------------------------------------- flujo de partida
func _al_continuar() -> void:
	audio.play("click")
	_empezar()
	var ausencia := Time.get_unix_time_from_system() - int(estado["ultimo_guardado"])
	if ausencia > 120 and EconomiaScript.cantidad_bots(estado) > 0:
		var ganancia := EconomiaScript.ganancia_offline(estado, float(ausencia))
		if ganancia >= 1.0:
			estado["minerales"] = float(estado["minerales"]) + ganancia
			estado["total_ganado"] = float(estado["total_ganado"]) + ganancia
			estado["total_ganado_global"] = float(estado["total_ganado_global"]) + ganancia
			ui.mostrar_offline(ganancia, minf(float(ausencia), 8.0 * 3600.0))
			_guardar()

func _al_nueva_partida() -> void:
	audio.play("click")
	var ajustes: Dictionary = estado["ajustes"].duplicate()
	estado = EconomiaScript.estado_nuevo()
	estado["ajustes"] = ajustes
	ui.registrar_logros(LOGROS, estado)
	_preparar_mundo_segun_estado()
	_empezar()
	_guardar()

func _al_reiniciar() -> void:
	DirAccess.remove_absolute(RUTA_GUARDADO)
	hay_guardado = false
	var ajustes: Dictionary = estado["ajustes"].duplicate()
	estado = EconomiaScript.estado_nuevo()
	estado["ajustes"] = ajustes
	ui.registrar_logros(LOGROS, estado)
	_preparar_mundo_segun_estado()
	en_juego = false
	ui.cerrar_paneles()
	ui.mostrar_titulo(false)
	_teletransportar_a_campamento(0)

func _empezar() -> void:
	en_juego = true
	estado["jugado_antes"] = true
	ui.ocultar_titulo()
	_teletransportar_a_campamento(0)
	salud = float(EconomiaScript.balance()["jugador"]["salud_max"])
	bateria = EconomiaScript.bateria_max(estado)
	audio.reproducir_musica("musica_cueva")
	_actualizar_objetivo()
	_guardar()

func _preparar_mundo_segun_estado() -> void:
	_actualizar_barreras(false)
	for reliquia in mundo["reliquias"]:
		var obtenida: bool = reliquia["id"] in estado["reliquias"]
		(reliquia["nodo"] as Node3D).visible = not obtenida
		(reliquia["luz"] as OmniLight3D).visible = not obtenida
	for veta in mundo["vetas"]:
		if not veta.has("posicion_base"):
			veta["posicion_base"] = (veta["nodo"] as Node3D).position
	_sincronizar_automatizacion()
	ultimo_campamento = 0

func _teletransportar_a_campamento(indice: int) -> void:
	var campamento: Dictionary = mundo["campamentos"][indice]
	var pos: Vector3 = campamento["posicion"]
	jugador.global_position = Vector3(pos.x - signf(pos.x) * 2.6, pos.y + 0.15, 0)
	jugador.velocity = Vector3.ZERO
	trepando = {}
	ultimo_campamento = indice
	camara.position = Vector3(clampf(jugador.global_position.x, -11.0, 11.0),
		jugador.global_position.y + 1.35, 9.4)

# ---------------------------------------------------------------- bucle principal
func _process(dt: float) -> void:
	tiempo += dt
	_animar_ambiente(dt)
	_actualizar_grading(dt)
	_actualizar_textos(dt)
	_actualizar_velos(dt)
	if not en_juego:
		# Cámara lenta tras el título.
		camara.position = Vector3(sin(tiempo * 0.12) * 2.2, 1.7 + sin(tiempo * 0.2) * 0.4, 12.5)
		animador.actualizar(dt, {"velocidad_x": 0.0, "en_suelo": true})
		return
	if en_pausa:
		return
	# Ingreso automático siempre activo (también con la tienda abierta).
	EconomiaScript.tick_automatizacion(estado, dt)
	guardado_t += dt
	if guardado_t > 12.0:
		guardado_t = 0.0
		_guardar()
	hud_t += dt
	if hud_t > 0.1:
		hud_t = 0.0
		_actualizar_hud()
	if ui.panel_abierto():
		animador.actualizar(dt, {"velocidad_x": 0.0, "en_suelo": true})
		return
	_actualizar_viaje(dt)
	_actualizar_gotas(dt)
	_actualizar_drones(dt)
	_actualizar_enemigos(dt)
	_actualizar_peligros(dt)
	_actualizar_vetas(dt)
	_actualizar_reliquias(dt)
	_teclas_globales()

func _physics_process(dt: float) -> void:
	if not en_juego or en_pausa or ui.panel_abierto() or not viaje.is_empty():
		return
	_control_jugador(dt)

func _teclas_globales() -> void:
	if Input.is_key_pressed(KEY_M) and not _tecla_prev.get("m", false):
		var silencio := not bool(estado["ajustes"]["silencio"])
		estado["ajustes"]["silencio"] = silencio
		audio.fijar_silencio(silencio)
		ui.fijar_ajustes(float(estado["ajustes"]["volumen"]), silencio)
		ui.mostrar_toast("Silencio" if silencio else "Sonido activado")
		_guardar()
	_tecla_prev["m"] = Input.is_key_pressed(KEY_M)
	if (Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_P)) \
			and not _tecla_prev.get("pausa", false):
		if ui.panel_abierto():
			ui.cerrar_paneles()
		else:
			ui.abrir_pausa()
	_tecla_prev["pausa"] = Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_P)

var _tecla_prev: Dictionary = {}

func _entrada() -> Dictionary:
	return {
		"izq": ui.entrada["izq"] or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A),
		"der": ui.entrada["der"] or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D),
		"saltar": ui.entrada["saltar"] or Input.is_key_pressed(KEY_SPACE),
		"accion": ui.entrada["accion"] or Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_F),
		"subir": ui.entrada["subir"] or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP),
		"bajar": ui.entrada["bajar"] or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN),
	}

func profundidad() -> float:
	return maxf(0.0, -jugador.global_position.y)

func _control_jugador(dt: float) -> void:
	var entrada := _entrada()
	var pos := jugador.global_position
	invulnerable_t = maxf(0.0, invulnerable_t - dt)
	aviso_mochila_t = maxf(0.0, aviso_mochila_t - dt)
	impulso = impulso.move_toward(Vector3.ZERO, dt * 26.0)

	# Contexto: campamento, cuerda y veta cercanos.
	campamento_cercano = _campamento_cercano(pos)
	var cuerda := _cuerda_cercana(pos)
	ui.fijar_botones_cuerda(not cuerda.is_empty() or not trepando.is_empty())
	_actualizar_contexto(cuerda)

	# Acción: abrir tienda en campamento (toque) o minar (mantener).
	var accion := bool(entrada["accion"])
	if accion and not accion_prev and not campamento_cercano.is_empty():
		audio.play("click")
		ui.abrir_tienda(estado)
	elif accion and campamento_cercano.is_empty():
		_intentar_minar()
	accion_prev = accion
	if Input.is_key_pressed(KEY_Q) and not _tecla_prev.get("q", false) \
			and not campamento_cercano.is_empty():
		_abrir_viaje()
	_tecla_prev["q"] = Input.is_key_pressed(KEY_Q)

	# Agarrar cuerda (no re-agarrar al coronar/bajar si sigue presionado).
	if not bool(entrada["subir"]) and not bool(entrada["bajar"]):
		cuerda_espera_soltar = false
	if trepando.is_empty() and not cuerda.is_empty() and not cuerda_espera_soltar \
			and (bool(entrada["subir"]) or bool(entrada["bajar"])):
		trepando = cuerda
		jugador.velocity = Vector3.ZERO
		audio.play("click", -8.0)

	var en_agua := _en_rectangulo(mundo["agua"], pos)
	if not trepando.is_empty():
		_control_trepa(dt, entrada)
	else:
		_control_movimiento(dt, entrada, en_agua)
	jugador.global_position.z = 0.0

	# Orientación del modelo.
	var objetivo_rot := 0.0 if direccion > 0.0 else PI
	if not trepando.is_empty():
		objetivo_rot = -PI * 0.5
	modelo_jugador.rotation.y = lerp_angle(modelo_jugador.rotation.y, objetivo_rot,
		minf(1.0, dt * 14.0))
	animador.actualizar(dt, {
		"velocidad_x": jugador.velocity.x * direccion,
		"velocidad_y": jugador.velocity.y,
		"en_suelo": jugador.is_on_floor(),
		"trepando": not trepando.is_empty(),
	})

	# Cámara seguidora: sigue al jugador SIEMPRE (antes x*0.62 con tope
	# ±7.5 lo dejaba fuera de pantalla en los extremos de la sima).
	# Lookahead suave en la dirección de avance/caída y límites del mundo
	# (paredes en x=±15, superficie y=0, núcleo y≈-222).
	var pos_actual := jugador.global_position
	var mirada := clampf(jugador.velocity.y * 0.16, -1.7, 0.7)
	var objetivo_cam := Vector3(
		clampf(pos_actual.x + direccion * 1.1, -11.5, 11.5),
		clampf(pos_actual.y + 1.35 + mirada, -219.5, 2.4), 9.4)
	camara.position = camara.position.lerp(objetivo_cam, minf(1.0, dt * 7.0))
	# Garantía dura: el explorador nunca sale del encuadre.
	var mitad_ancho := 7.4  # semiancho visible aprox. a z=9.4, fov 50, 16:9
	var mitad_alto := 4.4
	camara.position.x = clampf(camara.position.x,
		pos_actual.x - mitad_ancho + 1.2, pos_actual.x + mitad_ancho - 1.2)
	camara.position.y = clampf(camara.position.y,
		pos_actual.y - mitad_alto + 1.0, pos_actual.y + mitad_alto - 0.6)
	_red_seguridad(dt)

	# Batería, salud y progreso.
	_actualizar_supervivencia(dt, en_agua)
	var prof := profundidad()
	if prof > float(estado["profundidad_max"]):
		estado["profundidad_max"] = prof
	var zona := EconomiaScript.zona_de_profundidad(prof)
	if zona != zona_actual:
		zona_actual = zona
		ui.mostrar_toast("— %s —" % EconomiaScript.nombre_zona(zona),
			Color(0.8, 0.95, 1.0))
	_actualizar_objetivo()
	_revisar_logros()

func _control_movimiento(dt: float, entrada: Dictionary, en_agua: bool) -> void:
	var balance: Dictionary = EconomiaScript.balance()["jugador"]
	var eje := (1.0 if entrada["der"] else 0.0) - (1.0 if entrada["izq"] else 0.0)
	if eje != 0.0:
		direccion = eje
	var velocidad_max := EconomiaScript.velocidad(estado) * (0.55 if en_agua else 1.0)
	var vx := jugador.velocity.x
	var aceleracion := 42.0 if jugador.is_on_floor() else 26.0
	vx = move_toward(vx, eje * velocidad_max, aceleracion * dt)
	var vy := jugador.velocity.y
	if jugador.is_on_floor():
		coyote_t = 0.12
		if not en_suelo_prev and vy_prev < -5.5:
			animador.aterrizar()
			audio.play("aterrizar", -4.0)
			_particulas_en(jugador.global_position + Vector3(0, 0.15, 0.3),
				Color(0.8, 0.75, 0.65, 0.7))
	else:
		coyote_t = maxf(0.0, coyote_t - dt)
		vy -= float(balance["gravedad"]) * (0.45 if en_agua else 1.0) * dt
		vy = maxf(vy, -7.0 if en_agua else -16.5)
	en_suelo_prev = jugador.is_on_floor()
	vy_prev = vy
	# Salto con buffer y coyote; altura variable al soltar.
	var saltar := bool(entrada["saltar"]) or (bool(entrada["subir"]) and _cuerda_cercana(jugador.global_position).is_empty())
	if saltar and not saltar_prev:
		buffer_salto_t = 0.13
	else:
		buffer_salto_t = maxf(0.0, buffer_salto_t - dt)
	if buffer_salto_t > 0.0 and (jugador.is_on_floor() or coyote_t > 0.0 or en_agua):
		vy = EconomiaScript.fuerza_salto(estado) * (0.72 if en_agua else 1.0)
		buffer_salto_t = 0.0
		coyote_t = 0.0
		audio.play("salto", -5.0)
	if not saltar and saltar_prev and vy > 3.2:
		vy *= 0.55
	saltar_prev = saltar
	jugador.velocity = Vector3(vx + impulso.x, vy + impulso.y, 0)
	impulso.y = 0.0
	# Atravesar plataformas (capa 2) mientras subimos; pisarlas al caer.
	jugador.set_collision_mask_value(2, jugador.velocity.y <= 0.5)
	jugador.move_and_slide()

func _control_trepa(dt: float, entrada: Dictionary) -> void:
	var pos := jugador.global_position
	var velocidad_cuerda := EconomiaScript.velocidad_cuerda(estado)
	var vy := 0.0
	if entrada["subir"]:
		vy = velocidad_cuerda
	elif entrada["bajar"]:
		vy = -velocidad_cuerda
	var eje := (1.0 if entrada["der"] else 0.0) - (1.0 if entrada["izq"] else 0.0)
	if eje != 0.0:
		direccion = eje
	# Soltarse: saltar o empujar hacia un lado en lo alto/abajo.
	if bool(entrada["saltar"]) and not saltar_prev:
		trepando = {}
		jugador.velocity = Vector3(eje * 3.4, EconomiaScript.fuerza_salto(estado) * 0.82, 0)
		audio.play("salto", -5.0)
		jugador.move_and_slide()
		saltar_prev = true
		return
	saltar_prev = bool(entrada["saltar"])
	jugador.set_collision_mask_value(2, false)  # trepar a través de la repisa
	jugador.global_position.x = lerpf(pos.x, float(trepando["x"]), minf(1.0, dt * 10.0))
	jugador.velocity = Vector3(0, vy, 0)
	jugador.move_and_slide()
	pos = jugador.global_position
	if pos.y >= float(trepando["y_arriba"]) - 0.02 and vy > 0.0:
		# Coronar: paso firme sobre la repisa superior (mantle), sin
		# impulso que te tire de vuelta al hueco.
		if trepando.has("ancla_arriba"):
			_apoyar_en_ancla(trepando["ancla_arriba"])
		else:
			_apoyar_en_repisa(float(trepando["x"]), float(trepando["y_arriba"]))
		trepando = {}
	elif pos.y <= float(trepando["y_abajo"]) + 0.02 and vy < 0.0:
		# Al bajar, aterrizar de pie en la repisa inferior.
		if trepando.has("ancla_abajo"):
			_apoyar_en_ancla(trepando["ancla_abajo"])
		else:
			_apoyar_en_repisa(float(trepando["x"]), float(trepando["y_abajo"]))
		trepando = {}

func _apoyar_en_ancla(ancla: Vector3) -> void:
	jugador.global_position = Vector3(ancla.x, ancla.y + 0.06, 0)
	jugador.velocity = Vector3.ZERO
	jugador.set_collision_mask_value(2, true)
	ultima_pos_segura = jugador.global_position
	saltar_prev = true  # mantener subir al coronar no debe saltar
	cuerda_espera_soltar = true

# Coloca al jugador de pie sobre la repisa de altura `y` más cercana a `x`.
func _apoyar_en_repisa(x: float, y: float) -> void:
	var mejor: Dictionary = {}
	var mejor_dist := 1e9
	for plataforma in mundo["plataformas"]:
		if absf(float(plataforma["y"]) - y) > 0.6:
			continue
		var dist := absf(float(plataforma["x"]) - x)
		if dist < mejor_dist:
			mejor_dist = dist
			mejor = plataforma
	if mejor.is_empty():
		jugador.global_position = Vector3(x, y + 0.06, 0)
	else:
		var mitad := float(mejor["ancho"]) * 0.5 - 0.7
		jugador.global_position = Vector3(
			clampf(x, float(mejor["x"]) - mitad, float(mejor["x"]) + mitad),
			float(mejor["y"]) + 0.06, 0)
	jugador.velocity = Vector3.ZERO
	jugador.set_collision_mask_value(2, true)
	ultima_pos_segura = jugador.global_position
	saltar_prev = true  # mantener subir al coronar no debe saltar
	cuerda_espera_soltar = true

# Red de seguridad anti-atasco: recuerda la última repisa pisada; si el
# jugador cae bajo el mundo o queda inmóvil en un hueco sin salida,
# lo devuelve a esa repisa sin perder botín (trampa de geometría).
func _red_seguridad(dt: float) -> void:
	var pos := jugador.global_position
	if jugador.is_on_floor() and trepando.is_empty():
		ultima_pos_segura = pos
	if pos.y < -232.0 or pos.x < -16.5 or pos.x > 16.5:
		_rescate_geometria()
		return
	var movido := pos.distance_to(pos_anterior_control)
	pos_anterior_control = pos
	if trepando.is_empty() and not jugador.is_on_floor() and movido < 0.002:
		atascado_t += dt
	else:
		atascado_t = 0.0
	if atascado_t > 3.0:
		atascado_t = 0.0
		_rescate_geometria()

func _rescate_geometria() -> void:
	trepando = {}
	jugador.velocity = Vector3.ZERO
	jugador.global_position = ultima_pos_segura + Vector3(0, 0.1, 0)
	camara.position = Vector3(clampf(jugador.global_position.x, -11.5, 11.5),
		jugador.global_position.y + 1.35, 9.4)
	ui.mostrar_toast("Te acomodamos en la repisa…", Color(0.8, 0.95, 1.0))

func _actualizar_supervivencia(dt: float, en_agua: bool) -> void:
	var cerca_campamento := not campamento_cercano.is_empty()
	if cerca_campamento:
		bateria = minf(EconomiaScript.bateria_max(estado),
			bateria + float(EconomiaScript.balance()["bateria"]["recarga_campamento"]) * dt)
		salud = minf(float(EconomiaScript.balance()["jugador"]["salud_max"]),
			salud + 14.0 * dt)
		_descubrir_campamento(campamento_cercano)
	elif profundidad() > 1.5:
		bateria -= dt * (1.6 if en_agua else 1.0)
	# Radio de la lámpara según batería (parpadea si está baja).
	var fraccion := clampf(bateria / EconomiaScript.bateria_max(estado), 0.0, 1.0)
	var parpadeo := 1.0
	if fraccion < 0.16:
		parpadeo = 0.82 + 0.18 * sin(tiempo * 23.0) * sin(tiempo * 7.3)
	lampara.omni_range = EconomiaScript.radio_lampara(estado) * (0.34 + 0.66 * fraccion) * parpadeo
	lampara.light_energy = 1.9 * (0.45 + 0.55 * fraccion) * parpadeo
	velo_oscuridad.color.a = clampf((0.32 - fraccion) * 1.1, 0.0, 0.34) \
		if profundidad() > 1.5 else 0.0
	if bateria <= 0.0:
		_rescatar("Tu lámpara se apagó… te rescataron.")
	elif salud <= 0.0:
		_rescatar("✕ Te rescataron inconsciente…")

func _rescatar(mensaje: String) -> void:
	var perdidas := EconomiaScript.aplicar_rescate(estado)
	audio.play("extraer")
	animador.recibir_dano()
	fundido_objetivo = 1.0
	ui.mostrar_toast(mensaje + ("\nPerdiste %d minerales sin asegurar." % perdidas
		if perdidas > 0 else ""), Color(1, 0.62, 0.5))
	_teletransportar_a_campamento(ultimo_campamento)
	salud = float(EconomiaScript.balance()["jugador"]["salud_max"])
	bateria = EconomiaScript.bateria_max(estado)
	impulso = Vector3.ZERO
	_guardar()
	# El fundido vuelve solo (ver _actualizar_velos).

func _danar(cantidad: float, desde: Vector3, empuje: float = 5.5) -> void:
	if invulnerable_t > 0.0 or not viaje.is_empty():
		return
	var resultado := EconomiaScript.aplicar_dano(salud, cantidad)
	salud = float(resultado["salud"])
	invulnerable_t = 1.1
	animador.recibir_dano()
	audio.play("dano")
	velo_dano.color.a = 0.42
	var lado := signf(jugador.global_position.x - desde.x)
	if lado == 0.0:
		lado = -direccion
	impulso = Vector3(lado * empuje, 3.6, 0)
	trepando = {}
	_texto_flotante(jugador.global_position + Vector3(0, 2.1, 0.4),
		"-%d ❤" % int(cantidad), Color(1, 0.5, 0.45))
	if bool(resultado["muerto"]):
		_rescatar("✕ Te rescataron inconsciente…")

# ---------------------------------------------------------------- contexto e interacción
func _campamento_cercano(pos: Vector3) -> Dictionary:
	for campamento in mundo["campamentos"]:
		var cpos: Vector3 = campamento["posicion"]
		if absf(pos.x - cpos.x) < 3.6 and absf(pos.y - cpos.y) < 2.2:
			return campamento
	return {}

func _cuerda_cercana(pos: Vector3) -> Dictionary:
	for cuerda in mundo["cuerdas"]:
		if absf(pos.x - float(cuerda["x"])) > 0.85:
			continue
		if pos.y < float(cuerda["y_abajo"]) - 0.4 or pos.y > float(cuerda["y_arriba"]) + 0.5:
			continue
		# No atravesar una barrera cerrada trepando.
		var bloqueada := false
		for barrera in mundo["barreras"]:
			if not bool(barrera["abierta"]):
				var by := float(barrera["y"])
				if (pos.y > by + 0.2 and float(cuerda["y_abajo"]) < by) \
						or (pos.y < by - 0.2 and float(cuerda["y_arriba"]) > by):
					bloqueada = true
		if not bloqueada:
			return cuerda
	return {}

func _veta_cercana(pos: Vector3) -> Dictionary:
	var mejor: Dictionary = {}
	var mejor_dist := 2.45
	for veta in mundo["vetas"]:
		if int(veta["unidades_restantes"]) <= 0:
			continue
		var dist := pos.distance_to(veta["posicion"] - Vector3(0, 0.8, 0))
		if dist < mejor_dist:
			mejor_dist = dist
			mejor = veta
	return mejor

func _actualizar_contexto(cuerda: Dictionary) -> void:
	ui.fijar_boton_viaje(not campamento_cercano.is_empty())
	if not campamento_cercano.is_empty():
		ui.mostrar_contexto("🏕  ⛏/E: vender y mejorar   ·   Q: cabrestante")
		ui.fijar_texto_accion("🏕")
		ui.mostrar_tutorial("")
	elif not trepando.is_empty():
		ui.mostrar_contexto(" Sube/baja con los botones o W/S · Salta para soltarte")
		ui.fijar_texto_accion("⛏")
	elif not cuerda.is_empty():
		ui.mostrar_contexto(" Pulsa subir/bajar para agarrar la cuerda")
		ui.fijar_texto_accion("⛏")
	else:
		ui.mostrar_contexto("")
		ui.fijar_texto_accion("⛏")
		_tutorial_contextual()

func _tutorial_contextual() -> void:
	var objetivo := int(estado["objetivo"])
	match objetivo:
		0:
			ui.mostrar_tutorial("Acércate a una veta brillante y mantén ⛏ (o E) para minar")
		1:
			ui.mostrar_tutorial("Vuelve al campamento 🏕 para vender tu botín")
		2:
			ui.mostrar_tutorial("En el campamento puedes mejorar tu equipo")
		3:
			ui.mostrar_tutorial("Baja por el hueco y usa las cuerdas  para volver")
		_:
			ui.mostrar_tutorial("")

func _descubrir_campamento(campamento: Dictionary) -> void:
	var indice := int(campamento["indice"])
	ultimo_campamento = indice
	if indice not in estado["campamentos"]:
		estado["campamentos"].append(indice)
		audio.play("reliquia")
		ui.mostrar_toast("🏕 ¡Nuevo campamento descubierto!\n%s" % NOMBRES_CAMPAMENTO[indice],
			Color(0.65, 1.0, 0.75))
		_sincronizar_automatizacion()
		_guardar()

# ---------------------------------------------------------------- minado y botín
func _intentar_minar() -> void:
	if animador.esta_golpeando() or not trepando.is_empty():
		return
	var veta := _veta_cercana(jugador.global_position)
	if veta.is_empty():
		return
	veta_objetivo = veta
	var lado := signf(float(veta["posicion"].x) - jugador.global_position.x)
	if lado != 0.0:
		direccion = lado
	animador.iniciar_golpe(1.0 / EconomiaScript.golpes_por_segundo(estado))

func _al_impacto_pico() -> void:
	if veta_objetivo.is_empty() or int(veta_objetivo["unidades_restantes"]) <= 0:
		return
	var veta := veta_objetivo
	var mineral := str(veta["mineral"])
	var color := EconomiaScript.color_mineral(mineral)
	audio.play("pico_cristal" if mineral in ["cristal", "jade"] else "pico_roca")
	_particulas_en(veta["posicion"] + Vector3(0, 0.1, 0.5), color)
	veta["sacudida"] = 1.0
	var resultado := EconomiaScript.golpear_veta(estado, veta)
	for i in int(resultado["unidades_soltadas"]):
		_soltar_gota(mineral, veta["posicion"])
	if int(resultado["unidades_soltadas"]) > 0:
		_texto_flotante(veta["posicion"] + Vector3(0, 1.15, 0.4),
			"+1 %s" % EconomiaScript.nombre_mineral(mineral), color.lightened(0.35))
	if bool(resultado["agotada"]):
		veta["reaparicion"] = float(EconomiaScript.balance()["vetas"]["reaparicion_segundos"])
		estado["estadisticas"]["vetas_minadas"] = int(estado["estadisticas"]["vetas_minadas"]) + 1
		_texto_flotante(veta["posicion"] + Vector3(0, 1.6, 0.4),
			"¡Veta agotada!", Color(1, 0.9, 0.7))
	_actualizar_objetivo()
	_revisar_logros()

func _soltar_gota(mineral: String, desde: Vector3) -> void:
	var modelo := Cargador.cargar_modelo("cristal" if mineral in ["cristal", "jade"] else "roca")
	modelo.scale = Vector3.ONE * 0.32
	modelo.position = desde + Vector3(0, 0.25, 0.35)
	add_child(modelo)
	MundoScript._tintar(modelo, EconomiaScript.color_mineral(mineral), 0.7)
	gotas.append({"nodo": modelo, "mineral": mineral,
		"velocidad": Vector3(randf_range(-1.6, 1.6), randf_range(2.6, 3.8), 0),
		"suelo_y": desde.y - 0.8, "fase": randf() * TAU, "en_suelo": false})

func _actualizar_gotas(dt: float) -> void:
	var recogidas: Array = []
	for gota in gotas:
		var nodo := gota["nodo"] as Node3D
		if not bool(gota["en_suelo"]):
			gota["velocidad"] = (gota["velocidad"] as Vector3) + Vector3(0, -13.0 * dt, 0)
			nodo.position += (gota["velocidad"] as Vector3) * dt
			nodo.rotation.y += dt * 6.0
			if nodo.position.y <= float(gota["suelo_y"]) + 0.22:
				nodo.position.y = float(gota["suelo_y"]) + 0.22
				gota["en_suelo"] = true
		else:
			nodo.rotation.y += dt * 2.4
			nodo.position.y = float(gota["suelo_y"]) + 0.22 + sin(tiempo * 3.2 + float(gota["fase"])) * 0.05
		if nodo.position.distance_to(jugador.global_position + Vector3(0, 0.7, 0)) < 1.15:
			if _recoger_gota(gota):
				recogidas.append(gota)
	for gota in recogidas:
		(gota["nodo"] as Node3D).queue_free()
		gotas.erase(gota)

func _recoger_gota(gota: Dictionary) -> bool:
	if EconomiaScript.guardar_en_mochila(estado, str(gota["mineral"])):
		audio.play("recoger", -3.0)
		_texto_flotante((gota["nodo"] as Node3D).position + Vector3(0, 0.55, 0.3),
			"Mochila %d/%d" % [EconomiaScript.unidades_mochila(estado),
				EconomiaScript.capacidad_mochila(estado)], Color(0.85, 1, 0.9))
		return true
	if aviso_mochila_t <= 0.0:
		aviso_mochila_t = 4.0
		ui.mostrar_toast("¡Mochila llena! Vende en un campamento.", Color(1, 0.8, 0.55))
	return false

func _actualizar_vetas(dt: float) -> void:
	for veta in mundo["vetas"]:
		var nodo := veta["nodo"] as Node3D
		if nodo.global_position.distance_to(jugador.global_position) > 30.0:
			continue
		if int(veta["unidades_restantes"]) <= 0:
			veta["reaparicion"] = float(veta["reaparicion"]) - dt
			nodo.scale = nodo.scale.lerp(Vector3.ONE * 0.12, minf(1.0, dt * 5.0))
			if float(veta["reaparicion"]) <= 0.0:
				var unidades := randi_range(6, 12)
				veta["unidades_restantes"] = unidades
				veta["unidades_total"] = unidades
				veta["vida_restante"] = EconomiaScript.vida_por_unidad(str(veta["mineral"]))
				_particulas_en(veta["posicion"], EconomiaScript.color_mineral(str(veta["mineral"])))
		else:
			var fraccion := float(veta["unidades_restantes"]) / float(veta["unidades_total"])
			var objetivo_escala: Vector3 = veta["escala_base"] * (0.58 + 0.42 * fraccion)
			nodo.scale = nodo.scale.lerp(objetivo_escala, minf(1.0, dt * 8.0))
		if float(veta["sacudida"]) > 0.0:
			veta["sacudida"] = maxf(0.0, float(veta["sacudida"]) - dt * 6.0)
			var s := float(veta["sacudida"]) * 0.055
			nodo.position = veta["posicion_base"] + Vector3(
				randf_range(-s, s), randf_range(-s, s) * 0.6, 0)
		else:
			nodo.position = veta["posicion_base"]

# ---------------------------------------------------------------- automatización visual
func _sincronizar_automatizacion() -> void:
	for dron in drones:
		(dron["nodo"] as Node3D).queue_free()
	drones.clear()
	for i in EconomiaScript.cantidad_drones(estado):
		var modelo := Cargador.cargar_modelo("dron")
		modelo.scale = Vector3.ONE * 1.15
		modelo.position = jugador.global_position + Vector3(-1.4 - i * 0.9, 2.3, 0.3)
		add_child(modelo)
		var luz := OmniLight3D.new()
		luz.light_color = Color(0.45, 0.9, 1.0)
		luz.light_energy = 0.7
		luz.omni_range = 3.6
		modelo.add_child(luz)
		drones.append({"nodo": modelo, "fase": randf() * TAU, "indice": i})
	for bot in bots_visuales:
		(bot["nodo"] as Node3D).queue_free()
	bots_visuales.clear()
	var desbloqueados: Array = estado["campamentos"]
	for i in EconomiaScript.cantidad_bots(estado):
		var indice_camp := int(desbloqueados[i % desbloqueados.size()])
		var campamento: Dictionary = mundo["campamentos"][indice_camp]
		var cpos: Vector3 = campamento["posicion"]
		var modelo := Cargador.cargar_modelo("bot")
		modelo.scale = Vector3.ONE * 1.155
		var desplazamiento := -signf(cpos.x) * (4.6 + float(i / maxi(1, desbloqueados.size())) * 1.7)
		modelo.position = Vector3(cpos.x + desplazamiento, cpos.y, -0.35)
		modelo.rotation.y = PI if cpos.x > 0.0 else 0.0
		add_child(modelo)
		bots_visuales.append({"nodo": modelo, "fase": randf() * TAU})

func _actualizar_drones(dt: float) -> void:
	for dron in drones:
		var nodo := dron["nodo"] as Node3D
		dron["fase"] = float(dron["fase"]) + dt
		var fase := float(dron["fase"])
		# Objetivo: la gota más cercana o flotar junto al explorador.
		var objetivo: Vector3 = jugador.global_position + Vector3(
			-1.5 * direccion - float(dron["indice"]) * 0.85,
			2.35 + sin(fase * 2.6) * 0.16, 0.35)
		var gota_objetivo: Dictionary = {}
		var mejor := 15.0
		for gota in gotas:
			var dist := nodo.position.distance_to((gota["nodo"] as Node3D).position)
			if dist < mejor:
				mejor = dist
				gota_objetivo = gota
		if not gota_objetivo.is_empty() \
				and EconomiaScript.unidades_mochila(estado) < EconomiaScript.capacidad_mochila(estado):
			objetivo = (gota_objetivo["nodo"] as Node3D).position + Vector3(0, 0.25, 0)
			if mejor < 0.55 and _recoger_gota(gota_objetivo):
				(gota_objetivo["nodo"] as Node3D).queue_free()
				gotas.erase(gota_objetivo)
		var anterior := nodo.position
		nodo.position = nodo.position.move_toward(objetivo,
			EconomiaScript.velocidad_dron(estado) * dt)
		var velocidad := (nodo.position - anterior) / maxf(dt, 0.001)
		AnimadorScript.animar_dron(nodo, fase, Vector2(velocidad.x, velocidad.y))
	for bot in bots_visuales:
		bot["fase"] = float(bot["fase"]) + dt
		AnimadorScript.animar_bot(bot["nodo"], float(bot["fase"]), true)

# ---------------------------------------------------------------- enemigos y peligros
func _actualizar_enemigos(dt: float) -> void:
	var pos := jugador.global_position
	for enemigo in mundo["enemigos"]:
		var nodo := enemigo["nodo"] as Node3D
		if nodo.position.distance_to(pos) > 30.0:
			continue
		enemigo["fase"] = float(enemigo["fase"]) + dt
		var fase := float(enemigo["fase"])
		if enemigo["tipo"] == "murcielago":
			_actualizar_murcielago(enemigo, dt, fase)
		else:
			_actualizar_cangrejo(enemigo, dt, fase)

func _actualizar_murcielago(enemigo: Dictionary, dt: float, fase: float) -> void:
	var nodo := enemigo["nodo"] as Node3D
	var pos := jugador.global_position
	var hogar: Vector3 = enemigo["hogar"]
	enemigo["temporizador"] = maxf(0.0, float(enemigo["temporizador"]) - dt)
	match str(enemigo["estado"]):
		"ronda":
			var objetivo := hogar + Vector3(sin(fase * 0.75) * 3.2,
				sin(fase * 2.2) * 0.75, 0)
			nodo.position = nodo.position.lerp(objetivo, minf(1.0, dt * 2.2))
			if float(enemigo["temporizador"]) <= 0.0 \
					and nodo.position.distance_to(pos + Vector3(0, 0.9, 0)) < 7.0 \
					and absf(nodo.position.y - pos.y) < 4.5:
				enemigo["estado"] = "picada"
				audio.play("murcielago", -6.0)
		"picada":
			var objetivo := pos + Vector3(jugador.velocity.x * 0.22, 0.95, 0)
			var velocidad: Vector3 = enemigo["velocidad"]
			var deseada := (objetivo - nodo.position).normalized() * (7.2 + int(enemigo["zona"]) * 0.7)
			velocidad = velocidad.lerp(deseada, minf(1.0, dt * 3.4))
			enemigo["velocidad"] = velocidad
			nodo.position += velocidad * dt
			if nodo.position.distance_to(pos + Vector3(0, 0.9, 0)) < 0.95:
				_danar(12.0 + int(enemigo["zona"]) * 2.0, nodo.position)
				enemigo["estado"] = "retirada"
				enemigo["temporizador"] = 2.6
			elif nodo.position.distance_to(hogar) > 11.0:
				enemigo["estado"] = "retirada"
				enemigo["temporizador"] = 1.6
		"retirada":
			nodo.position = nodo.position.move_toward(
				hogar + Vector3(0, sin(fase * 2.2) * 0.6, 0), 5.2 * dt)
			if nodo.position.distance_to(hogar) < 1.2:
				enemigo["estado"] = "ronda"
	nodo.rotation.y = 0.0 if pos.x >= nodo.position.x else PI
	AnimadorScript.animar_murcielago(nodo, fase, str(enemigo["estado"]) == "picada")

func _actualizar_cangrejo(enemigo: Dictionary, dt: float, fase: float) -> void:
	var nodo := enemigo["nodo"] as Node3D
	var pos := jugador.global_position
	var misma_repisa := absf(pos.y - float(enemigo["y"])) < 1.3
	var persigue := misma_repisa and absf(pos.x - nodo.position.x) < 5.2
	var velocidad := 1.05 + int(enemigo["zona"]) * 0.22
	if persigue:
		enemigo["direccion"] = signf(pos.x - nodo.position.x)
		velocidad = 2.15 + int(enemigo["zona"]) * 0.3
	nodo.position.x += float(enemigo["direccion"]) * velocidad * dt
	if nodo.position.x < float(enemigo["x_min"]):
		nodo.position.x = float(enemigo["x_min"])
		enemigo["direccion"] = 1.0
	elif nodo.position.x > float(enemigo["x_max"]):
		nodo.position.x = float(enemigo["x_max"])
		enemigo["direccion"] = -1.0
	nodo.position.y = float(enemigo["y"])
	enemigo["chasquido"] = maxf(0.0, float(enemigo["chasquido"]) - dt * 3.0)
	if persigue and absf(pos.x - nodo.position.x) < 1.7:
		enemigo["chasquido"] = 1.0
	if nodo.position.distance_to(pos + Vector3(0, 0.45, 0)) < 1.0:
		_danar(10.0 + int(enemigo["zona"]) * 2.0, nodo.position)
	AnimadorScript.animar_cangrejo(nodo, fase, float(enemigo["direccion"]),
		float(enemigo["chasquido"]))

func _actualizar_peligros(dt: float) -> void:
	var pos := jugador.global_position
	# Rocas que caen en zonas profundas.
	roca_t -= dt
	if roca_t <= 0.0:
		roca_t = randf_range(4.0, 7.5)
		if zona_actual >= 1 and campamento_cercano.is_empty() and trepando.is_empty():
			var x := clampf(pos.x + randf_range(-2.6, 2.6), -14.0, 14.0)
			var modelo := Cargador.cargar_modelo("roca")
			modelo.scale = Vector3.ONE * 0.55
			modelo.position = Vector3(x, pos.y + 10.5, 0.2)
			add_child(modelo)
			_texto_flotante(Vector3(x, pos.y + 4.6, 0.4), "⚠", Color(1, 0.75, 0.4))
			rocas_cayendo.append({"nodo": modelo, "velocidad": 0.0})
	var restantes: Array = []
	for roca in rocas_cayendo:
		var nodo := roca["nodo"] as Node3D
		roca["velocidad"] = float(roca["velocidad"]) + 17.0 * dt
		nodo.position.y -= float(roca["velocidad"]) * dt
		nodo.rotation.z += dt * 3.0
		if nodo.position.distance_to(pos + Vector3(0, 0.9, 0)) < 0.85:
			_danar(15.0, nodo.position + Vector3(0, 1, 0), 4.0)
			_particulas_en(nodo.position, Color(0.75, 0.7, 0.65))
			nodo.queue_free()
		elif nodo.position.y < pos.y - 7.0:
			_particulas_en(nodo.position, Color(0.75, 0.7, 0.65, 0.8))
			audio.play("pico_roca", -10.0)
			nodo.queue_free()
		else:
			restantes.append(roca)
	rocas_cayendo = restantes
	# Géiseres del río.
	for geiser in geiseres:
		var ciclo := fmod(tiempo + float(geiser["fase"]), 5.0)
		var activo := ciclo < 1.7
		var columna := geiser["columna"] as MeshInstance3D
		columna.visible = activo
		if activo:
			var escala_y := clampf(ciclo / 0.25, 0.0, 1.0) * clampf((1.7 - ciclo) / 0.3, 0.0, 1.0)
			columna.scale = Vector3(1.0, maxf(0.05, escala_y), 1.0)
			var gpos: Vector3 = geiser["posicion"]
			if absf(pos.x - gpos.x) < 0.95 and pos.y > gpos.y - 0.4 and pos.y < gpos.y + 4.4:
				jugador.velocity.y = maxf(jugador.velocity.y, 9.5)
				trepando = {}
				if not bool(geiser["golpeo"]):
					geiser["golpeo"] = true
					_danar(5.0, gpos, 2.0)
		else:
			geiser["golpeo"] = false
	# Lava: daño continuo y empujón hacia arriba.
	if _en_rectangulo(mundo["lava"], pos) and jugador.is_on_floor() \
			and invulnerable_t <= 0.0:
		_danar(16.0, pos + Vector3(0, -1, 0), 1.5)
		impulso.y = 6.5

func _en_rectangulo(rectangulos: Array, pos: Vector3) -> bool:
	for rect in rectangulos:
		var r := rect as Rect2
		if pos.x >= r.position.x and pos.x <= r.position.x + r.size.x \
				and pos.y >= r.position.y and pos.y <= r.position.y + r.size.y:
			return true
	return false

# ---------------------------------------------------------------- reliquias y barreras
func _actualizar_reliquias(dt: float) -> void:
	for reliquia in mundo["reliquias"]:
		var nodo := reliquia["nodo"] as Node3D
		if not nodo.visible:
			continue
		reliquia["fase"] = float(reliquia["fase"]) + dt
		var fase := float(reliquia["fase"])
		nodo.position.y = float(reliquia["posicion"].y) - 0.25 + sin(fase * 2.0) * 0.14
		nodo.rotation.y += dt * 1.4
		var anillo := reliquia["anillo"] as Node3D
		if anillo != null:
			anillo.rotation.x += dt * 2.6
			anillo.rotation.z += dt * 1.7
		if nodo.position.distance_to(jugador.global_position + Vector3(0, 0.8, 0)) < 1.5:
			estado["reliquias"].append(reliquia["id"])
			nodo.visible = false
			(reliquia["luz"] as OmniLight3D).visible = false
			audio.play("reliquia")
			animador.celebrar()
			ui.mostrar_toast("✦ ¡Reliquia encontrada!\n%s — %s" % [reliquia["nombre"],
				reliquia["efecto"]], Color(1, 0.87, 0.45))
			_particulas_en(nodo.position, Color(1, 0.85, 0.4))
			bateria = minf(EconomiaScript.bateria_max(estado), bateria + 30.0)
			_guardar()
			_revisar_logros()

func _actualizar_barreras(avisar: bool) -> void:
	for barrera in mundo["barreras"]:
		var requisito := EconomiaScript.requisito_zona(estado, int(barrera["destino"]))
		var abierta := bool(requisito["ok"])
		var era_abierta := bool(barrera["abierta"])
		barrera["abierta"] = abierta
		(barrera["nodo"] as Node3D).visible = not abierta
		var cuerpo := barrera["cuerpo"] as StaticBody3D
		for hijo in cuerpo.get_children():
			if hijo is CollisionShape3D:
				(hijo as CollisionShape3D).set_deferred("disabled", abierta)
		if not abierta:
			(barrera["cartel"] as Label3D).text = "✕ " + str(requisito["texto"])
		elif avisar and not era_abierta and en_juego:
			ui.mostrar_toast("⛏ ¡El derrumbe hacia %s se despejó!" %
				EconomiaScript.nombre_zona(int(barrera["destino"])),
				Color(0.7, 1.0, 0.8))
			audio.play("extraer")

# ---------------------------------------------------------------- tienda / viaje / prestigio
func _al_vender() -> void:
	var ganado := EconomiaScript.vender_mochila(estado)
	if ganado > 0.0:
		audio.play("vender")
		animador.celebrar()
		_texto_flotante(jugador.global_position + Vector3(0, 2.3, 0.4),
			"+◆%s" % EconomiaScript.formato_numero(ganado), Color(1, 0.85, 0.45))
		ui.refrescar_tienda()
		_actualizar_objetivo()
		_revisar_logros()
		_guardar()
	else:
		audio.play("click")

func _al_comprar(mejora: String) -> void:
	var resultado := EconomiaScript.comprar_mejora(estado, mejora)
	if bool(resultado["ok"]):
		audio.play("comprar")
		ui.refrescar_tienda()
		_sincronizar_automatizacion()
		_actualizar_barreras(true)
		if mejora == "lampara":
			bateria = EconomiaScript.bateria_max(estado)
		_actualizar_objetivo()
		_revisar_logros()
		_guardar()
	else:
		audio.play("click", -4.0)

func _abrir_viaje() -> void:
	audio.play("click")
	var lista: Array = []
	for campamento in mundo["campamentos"]:
		var indice := int(campamento["indice"])
		lista.append({"indice": indice, "nombre": NOMBRES_CAMPAMENTO[indice],
			"profundidad": PROFUNDIDADES_CAMPAMENTO[indice],
			"desbloqueado": indice in estado["campamentos"],
			"actual": indice == ultimo_campamento})
	var en_profundo := ultimo_campamento == 3
	ui.abrir_viaje(lista, {
		"visible": en_profundo,
		"fragmentos": EconomiaScript.fragmentos_al_prestigiar(estado),
		"puede": EconomiaScript.puede_prestigiar(estado),
	})

func _al_viajar(indice: int) -> void:
	ui.cerrar_paneles()
	var destino: Dictionary = mundo["campamentos"][indice]
	var pos: Vector3 = destino["posicion"]
	viaje = {"t": 0.0, "duracion": 1.5, "desde": jugador.global_position,
		"hasta": Vector3(pos.x - signf(pos.x) * 2.6, pos.y + 0.15, 0),
		"indice": indice, "manivela": campamento_cercano.get("manivela")}
	audio.play("extraer")
	trepando = {}

func _actualizar_viaje(dt: float) -> void:
	if viaje.is_empty():
		return
	viaje["t"] = float(viaje["t"]) + dt
	var t := clampf(float(viaje["t"]) / float(viaje["duracion"]), 0.0, 1.0)
	var suave := t * t * (3.0 - 2.0 * t)
	var desde: Vector3 = viaje["desde"]
	var hasta: Vector3 = viaje["hasta"]
	jugador.global_position = desde.lerp(hasta, suave) + Vector3(0, sin(t * PI) * 1.2, 0)
	jugador.velocity = Vector3.ZERO
	var manivela := viaje.get("manivela") as Node3D
	if manivela != null:
		manivela.rotation.z -= dt * 9.0
	animador.actualizar(dt, {"velocidad_x": 0.0, "en_suelo": false,
		"velocidad_y": 1.0, "trepando": true})
	camara.position = camara.position.lerp(Vector3(
		clampf(jugador.global_position.x * 0.45, -6, 6),
		clampf(jugador.global_position.y + 1.5, -219.0, 2.6), 17.5),
		minf(1.0, dt * 4.0))
	if t >= 1.0:
		ultimo_campamento = int(viaje["indice"])
		viaje = {}
		salud = float(EconomiaScript.balance()["jugador"]["salud_max"])
		bateria = EconomiaScript.bateria_max(estado)
		_guardar()

func _al_prestigiar() -> void:
	if not EconomiaScript.puede_prestigiar(estado):
		audio.play("click")
		return
	var ganados := EconomiaScript.prestigiar(estado)
	ui.cerrar_paneles()
	audio.play("reliquia")
	ui.mostrar_toast("✦ ¡Expedición sellada! +%d Fragmentos del Núcleo\nIngreso permanente +%d%%" %
		[ganados, int(estado["fragmentos"]) * 10], Color(1, 0.8, 0.45))
	_preparar_mundo_segun_estado()
	_teletransportar_a_campamento(0)
	salud = float(EconomiaScript.balance()["jugador"]["salud_max"])
	bateria = EconomiaScript.bateria_max(estado)
	_actualizar_objetivo()
	_revisar_logros()
	_guardar()

# ---------------------------------------------------------------- objetivos y logros
func _objetivo_cumplido(indice: int) -> bool:
	var stats: Dictionary = estado["estadisticas"]
	match indice:
		0: return int(stats["unidades_minadas"]) >= 1
		1: return int(stats["ventas"]) >= 1
		2: return int(stats["mejoras_compradas"]) >= 1
		3: return float(estado["profundidad_max"]) >= 25.0
		4: return 1 in estado["campamentos"]
		5: return EconomiaScript.cantidad_drones(estado) + EconomiaScript.cantidad_bots(estado) >= 1
		6: return 2 in estado["campamentos"]
		7: return 3 in estado["campamentos"]
		8: return float(estado["profundidad_max"]) >= 220.0
		9: return int(stats["prestigios"]) >= 1
	return false

func _actualizar_objetivo() -> void:
	var indice := int(estado["objetivo"])
	while indice < OBJETIVOS.size() - 1 and _objetivo_cumplido(indice):
		indice += 1
		if en_juego:
			audio.play("recoger")
			ui.mostrar_toast("✦ ¡Objetivo cumplido!", Color(0.7, 1.0, 0.8))
	estado["objetivo"] = indice
	ui.mostrar_objetivo(OBJETIVOS[indice])

func _logro_cumplido(id: String) -> bool:
	var stats: Dictionary = estado["estadisticas"]
	match id:
		"primera_veta": return int(stats["unidades_minadas"]) >= 1
		"primera_venta": return int(stats["ventas"]) >= 1
		"mil": return float(estado["total_ganado_global"]) >= 1000.0
		"diez_mil": return float(estado["total_ganado_global"]) >= 10000.0
		"prof_50": return float(estado["profundidad_max"]) >= 50.0
		"prof_110": return float(estado["profundidad_max"]) >= 110.0
		"prof_170": return float(estado["profundidad_max"]) >= 170.0
		"prof_220": return float(estado["profundidad_max"]) >= 220.0
		"primera_reliquia": return estado["reliquias"].size() >= 1
		"todas_reliquias": return estado["reliquias"].size() >= 4
		"dron": return EconomiaScript.cantidad_drones(estado) >= 1
		"tres_bots": return EconomiaScript.cantidad_bots(estado) >= 3
		"diez_mejoras": return int(stats["mejoras_compradas"]) >= 10
		"prestigio": return int(stats["prestigios"]) >= 1
	return false

func _revisar_logros() -> void:
	for logro in LOGROS:
		if logro["id"] not in estado["logros"] and _logro_cumplido(str(logro["id"])):
			estado["logros"].append(logro["id"])
			if en_juego:
				audio.play("reliquia", -4.0)
				ui.mostrar_toast("🏆 Logro: %s" % logro["nombre"], Color(1, 0.87, 0.45))

# ---------------------------------------------------------------- presentación
func _actualizar_hud() -> void:
	ui.actualizar_hud({
		"minerales": float(estado["minerales"]),
		"por_segundo": EconomiaScript.ingreso_por_segundo(estado),
		"fragmentos": int(estado["fragmentos"]),
		"profundidad": profundidad(),
		"zona": EconomiaScript.nombre_zona(zona_actual),
		"mochila": EconomiaScript.unidades_mochila(estado),
		"capacidad": EconomiaScript.capacidad_mochila(estado),
		"valor_mochila": EconomiaScript.valor_mochila(estado),
		"bateria": bateria,
		"bateria_max": EconomiaScript.bateria_max(estado),
		"salud": salud,
		"salud_max": float(EconomiaScript.balance()["jugador"]["salud_max"]),
	})

func _animar_ambiente(dt: float) -> void:
	for pulsante in mundo["pulsantes"]:
		var material := pulsante["material"] as StandardMaterial3D
		material.emission_energy_multiplier = float(pulsante["base"]) * \
			(0.72 + 0.38 * sin(tiempo * float(pulsante["velocidad"]) + float(pulsante["fase"])))
	for fogata in mundo["fogatas"]:
		var luz := fogata["luz"] as OmniLight3D
		var fase := float(fogata["fase"])
		luz.light_energy = float(fogata["base"]) * (0.88
			+ 0.09 * sin(tiempo * 11.0 + fase) + 0.05 * sin(tiempo * 23.7 + fase * 2.0))
	for farol in mundo["faroles"]:
		(farol["nodo"] as Node3D).rotation.z = float(farol["base"]) \
			+ sin(tiempo * 1.7 + float(farol["fase"])) * 0.13
	# Manivela quieta salvo durante el viaje (ver _actualizar_viaje).

func _particulas_en(posicion: Vector3, color: Color) -> void:
	proceso_golpe.color = color
	particulas_golpe.global_position = posicion
	particulas_golpe.restart()

func _texto_flotante(posicion: Vector3, texto: String, color: Color) -> void:
	var etiqueta := Label3D.new()
	etiqueta.text = texto
	etiqueta.font_size = 52
	etiqueta.pixel_size = 0.0075
	etiqueta.modulate = color
	etiqueta.outline_size = 9
	etiqueta.outline_modulate = Color(0, 0, 0, 0.85)
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.position = posicion
	add_child(etiqueta)
	textos.append({"etiqueta": etiqueta, "t": 0.0})

func _actualizar_textos(dt: float) -> void:
	var restantes: Array = []
	for texto in textos:
		texto["t"] = float(texto["t"]) + dt
		var etiqueta := texto["etiqueta"] as Label3D
		etiqueta.position.y += dt * 1.15
		etiqueta.modulate.a = clampf(1.15 - float(texto["t"]), 0.0, 1.0)
		if float(texto["t"]) > 1.15:
			etiqueta.queue_free()
		else:
			restantes.append(texto)
	textos = restantes

func _actualizar_velos(dt: float) -> void:
	velo_dano.color.a = maxf(0.0, velo_dano.color.a - dt * 1.6)
	if fundido_objetivo > 0.0:
		fundido = minf(1.0, fundido + dt * 2.6)
		if fundido >= 1.0:
			fundido_objetivo = 0.0
	else:
		fundido = maxf(0.0, fundido - dt * 1.8)
	velo_fundido.color.a = fundido * 0.92

func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_CLOSE_REQUEST or que == NOTIFICATION_APPLICATION_PAUSED:
		_guardar()
