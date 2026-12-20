# animador.gd — Animación por código (rigs) del explorador y criaturas.
# Nada de AnimationPlayer: rotaciones con easing sobre los nodos del contrato
# de modelos. Si un nodo falta (placeholder u otro modelo), se ignora sin caer.
extends RefCounted
class_name AnimadorExplorador

signal impacto_pico  # el pico toca la roca: main aplica el daño aquí

const Cargador := preload("res://scripts/cargador_modelos.gd")

var raiz: Node3D
var _nodos: Dictionary = {}       # nombre -> Node3D
var _base: Dictionary = {}        # nombre -> rotación base (Vector3)
var _base_pos: Dictionary = {}    # nombre -> posición base
var _fase_paso := 0.0
var _tiempo := 0.0
var _golpe_t := -1.0              # >=0 mientras dura el golpe de pico
var _golpe_duracion := 0.55
var _impacto_emitido := false
var _dano_t := 0.0
var _celebrar_t := 0.0
var _aterrizaje_t := 0.0
var _balanceo_bufanda := 0.0
var _balanceo_mochila := 0.0

const NOMBRES := ["Cadera", "Torso", "Cabeza", "BrazoSupL", "BrazoSupR",
	"AntebrazoL", "AntebrazoR", "Pico", "Mochila", "BufandaCola",
	"MusloL", "MusloR", "PiernaL", "PiernaR"]

func _init(modelo: Node3D) -> void:
	raiz = modelo
	for nombre in NOMBRES:
		var nodo := Cargador.buscar(modelo, nombre)
		if nodo != null:
			_nodos[nombre] = nodo
			_base[nombre] = nodo.rotation
			_base_pos[nombre] = nodo.position

func _rot(nombre: String, x: float, y: float, z: float) -> void:
	var nodo: Node3D = _nodos.get(nombre)
	if nodo != null:
		nodo.rotation = _base[nombre] + Vector3(x, y, z)

func iniciar_golpe(duracion: float) -> void:
	_golpe_t = 0.0
	_golpe_duracion = maxf(0.25, duracion)
	_impacto_emitido = false

func esta_golpeando() -> bool:
	return _golpe_t >= 0.0

func recibir_dano() -> void:
	_dano_t = 0.35

func celebrar() -> void:
	_celebrar_t = 1.1

func aterrizar() -> void:
	_aterrizaje_t = 0.22

# estado: {velocidad_x, velocidad_y, en_suelo, trepando, direccion}
func actualizar(dt: float, estado: Dictionary) -> void:
	_tiempo += dt
	var vx := float(estado.get("velocidad_x", 0.0))
	var vy := float(estado.get("velocidad_y", 0.0))
	var en_suelo := bool(estado.get("en_suelo", true))
	var trepando := bool(estado.get("trepando", false))
	var velocidad := absf(vx)
	var corriendo := clampf(velocidad / 6.0, 0.0, 1.0)

	# --- fases con temporizador
	if _golpe_t >= 0.0:
		_golpe_t += dt
		if not _impacto_emitido and _golpe_t >= _golpe_duracion * 0.58:
			_impacto_emitido = true
			impacto_pico.emit()
		if _golpe_t >= _golpe_duracion:
			_golpe_t = -1.0
	_dano_t = maxf(0.0, _dano_t - dt)
	_celebrar_t = maxf(0.0, _celebrar_t - dt)
	_aterrizaje_t = maxf(0.0, _aterrizaje_t - dt)

	# --- respiración idle y balanceos con retardo (bufanda/mochila)
	var respiracion := sin(_tiempo * 2.1) * 0.02
	var objetivo_bufanda := clampf(-vx * 0.06, -0.5, 0.5) + sin(_tiempo * 3.0) * 0.05
	_balanceo_bufanda = lerpf(_balanceo_bufanda, objetivo_bufanda, minf(1.0, dt * 6.0))
	_balanceo_mochila = lerpf(_balanceo_mochila, sin(_fase_paso * 2.0) * 0.06 * corriendo, minf(1.0, dt * 8.0))

	var cadera_y := 0.0
	var torso_z := respiracion
	var cabeza_z := -respiracion * 0.6
	var brazo_l := sin(_tiempo * 2.1) * 0.04
	var brazo_r := -brazo_l
	var ante_l := -0.12
	var ante_r := -0.12
	var muslo_l := 0.0
	var muslo_r := 0.0
	var pierna_l := 0.0
	var pierna_r := 0.0
	var squash := 1.0

	if trepando:
		# Trepa: brazos alternos hacia arriba, piernas empujando la pared.
		_fase_paso += dt * 5.0
		brazo_l = 2.6 + sin(_fase_paso) * 0.55
		brazo_r = 2.6 + sin(_fase_paso + PI) * 0.55
		ante_l = -0.4 + cos(_fase_paso) * 0.3
		ante_r = -0.4 + cos(_fase_paso + PI) * 0.3
		muslo_l = -0.5 + sin(_fase_paso + PI) * 0.4
		muslo_r = -0.5 + sin(_fase_paso) * 0.4
		pierna_l = 0.7
		pierna_r = 0.7
		cadera_y = sin(_fase_paso * 2.0) * 0.03
		torso_z = 0.08
	elif not en_suelo:
		# Salto/caída: brazos abiertos, piernas recogidas según vy.
		var subiendo := clampf(vy / 8.0, -1.0, 1.0)
		brazo_l = 0.9 + subiendo * 0.7
		brazo_r = -0.7 - subiendo * 0.5
		ante_l = -0.5
		ante_r = -0.3
		muslo_l = -0.55 + subiendo * 0.25
		muslo_r = 0.35 - subiendo * 0.2
		pierna_l = 0.8
		pierna_r = 0.45
		torso_z = -0.06 - subiendo * 0.08
		squash = 1.0 + clampf(vy * 0.008, -0.05, 0.07)
	elif velocidad > 0.25:
		# Caminar/correr: balanceo de brazos y piernas en contrafase + bob.
		_fase_paso += dt * (6.0 + velocidad * 1.15)
		var amplitud := 0.30 + corriendo * 0.28
		var s := sin(_fase_paso)
		muslo_l = s * amplitud
		muslo_r = -s * amplitud
		pierna_l = maxf(0.0, -cos(_fase_paso)) * (0.5 + corriendo * 0.6)
		pierna_r = maxf(0.0, cos(_fase_paso)) * (0.5 + corriendo * 0.6)
		brazo_l = -s * amplitud * 0.85
		brazo_r = s * amplitud * 0.85
		ante_l = -0.35 - corriendo * 0.45
		ante_r = -0.35 - corriendo * 0.45
		cadera_y = absf(cos(_fase_paso)) * (0.035 + corriendo * 0.05)
		torso_z = -0.05 - corriendo * 0.14  # inclinación hacia adelante
		cabeza_z = 0.04 + corriendo * 0.08

	# --- golpe de pico: anticipación (atrás) -> impacto -> recuperación
	if _golpe_t >= 0.0:
		var t := _golpe_t / _golpe_duracion
		var arco: float
		if t < 0.45:
			arco = -_suavizar(t / 0.45)            # levanta el pico
		elif t < 0.58:
			arco = lerpf(-1.0, 1.15, _suavizar((t - 0.45) / 0.13))  # golpe seco
		else:
			arco = lerpf(1.15, 0.0, _suavizar((t - 0.58) / 0.42))
		brazo_r = -0.4 + arco * 1.55
		ante_r = -0.9 + maxf(0.0, arco) * 0.75
		torso_z += arco * 0.22
		cabeza_z += arco * 0.1
		brazo_l = 0.35 - arco * 0.2
		muslo_l = -0.18
		muslo_r = 0.22
		pierna_l = 0.25
		pierna_r = 0.1
		cadera_y -= maxf(0.0, arco) * 0.05

	# --- celebración al extraer: saltitos y brazos arriba
	if _celebrar_t > 0.0:
		var t := 1.1 - _celebrar_t
		cadera_y += absf(sin(t * 9.0)) * 0.14
		brazo_l = 2.7 + sin(t * 12.0) * 0.25
		brazo_r = 2.7 - sin(t * 12.0) * 0.25
		ante_l = -0.2
		ante_r = -0.2
		torso_z = sin(t * 6.0) * 0.06

	# --- flinch al recibir daño
	if _dano_t > 0.0:
		var fuerza := _dano_t / 0.35
		torso_z += 0.3 * fuerza
		cabeza_z += 0.25 * fuerza
		brazo_l += 0.5 * fuerza
		brazo_r -= 0.4 * fuerza

	# --- squash al aterrizar
	if _aterrizaje_t > 0.0:
		squash *= 1.0 - sin((_aterrizaje_t / 0.22) * PI) * 0.13

	_rot("Torso", 0, 0, torso_z)
	_rot("Cabeza", 0, 0, cabeza_z)
	_rot("BrazoSupL", 0, 0, brazo_l)
	_rot("BrazoSupR", 0, 0, brazo_r)
	_rot("AntebrazoL", 0, 0, ante_l)
	_rot("AntebrazoR", 0, 0, ante_r)
	_rot("MusloL", 0, 0, muslo_l)
	_rot("MusloR", 0, 0, muslo_r)
	_rot("PiernaL", 0, 0, pierna_l)
	_rot("PiernaR", 0, 0, pierna_r)
	_rot("BufandaCola", 0, 0, _balanceo_bufanda)
	_rot("Mochila", 0, 0, _balanceo_mochila)
	var cadera: Node3D = _nodos.get("Cadera")
	if cadera != null:
		cadera.position = _base_pos["Cadera"] + Vector3(0, cadera_y, 0)
	if raiz != null:
		raiz.scale = (Vector3(2.0 - squash, squash, 1.0) * 0.5 + Vector3(0.5, 0.0, 0.5)) * 2.05

static func _suavizar(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# ---------------------------------------------------------------- criaturas
static func animar_murcielago(modelo: Node3D, fase: float, picando: bool) -> void:
	var aleteo := sin(fase * (16.0 if picando else 11.0)) * (0.95 if picando else 0.75)
	var ala_l := Cargador.buscar(modelo, "AlaL")
	var ala_r := Cargador.buscar(modelo, "AlaR")
	if ala_l != null:
		ala_l.rotation.x = aleteo
	if ala_r != null:
		ala_r.rotation.x = -aleteo
	modelo.rotation.z = sin(fase * 2.3) * 0.12

static func animar_cangrejo(modelo: Node3D, fase: float, direccion: float, chasquido: float) -> void:
	for i in range(1, 7):
		var pata := Cargador.buscar(modelo, "Pata%d" % i)
		if pata != null:
			pata.rotation.z = sin(fase * 14.0 + i * 1.7) * 0.35
	var garra_l := Cargador.buscar(modelo, "GarraL")
	var garra_r := Cargador.buscar(modelo, "GarraR")
	var abrir := 0.15 + sin(fase * 3.0) * 0.08 + chasquido * 0.7
	if garra_l != null:
		garra_l.rotation.z = abrir
	if garra_r != null:
		garra_r.rotation.z = -abrir * 0.8
	modelo.position.y += absf(sin(fase * 14.0)) * 0.0015
	modelo.rotation.y = 0.0 if direccion >= 0.0 else PI

static func animar_dron(modelo: Node3D, fase: float, inclinacion: Vector2) -> void:
	var rotor := Cargador.buscar(modelo, "Rotor")
	if rotor != null:
		rotor.rotation.y = fase * 55.0
	modelo.rotation.z = clampf(-inclinacion.x * 0.06, -0.45, 0.45)
	modelo.rotation.x = clampf(inclinacion.y * 0.04, -0.3, 0.3)

static func animar_bot(modelo: Node3D, fase: float, trabajando: bool) -> void:
	var brazo := Cargador.buscar(modelo, "Brazo")
	var taladro := Cargador.buscar(modelo, "Taladro")
	if brazo != null:
		brazo.rotation.z = sin(fase * 2.2) * (0.5 if trabajando else 0.08) - 0.2
	if taladro != null:
		taladro.rotation.y = fase * (28.0 if trabajando else 2.0)
		taladro.position.y += sin(fase * 9.0) * 0.0008 if trabajando else 0.0
