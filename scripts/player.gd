extends CharacterBody3D

const Materials := preload("res://scripts/materials.gd")
const Modelos := preload("res://scripts/cargador_modelos.gd")
## Explorador 2.5D: se mueve solo en el plano X/Y (z fijo en 0).
## Controles: A/D o flechas, Espacio/W salto, S bajar por cuerda, E acción.
## Los botones táctiles escriben en las variables `tactil_*` desde main.gd.

var velocidad := 4.2
var fuerza_salto := 7.2
var gravedad := 18.0
var velocidad_cuerda := 2.6

var tactil_izquierda := false
var tactil_derecha := false
var tactil_salto := false
var tactil_abajo := false

var en_cuerda := false
var cuerda_x := 0.0
var cuerda_y_arriba := 0.0
var cuerda_y_abajo := 0.0
var mirando_derecha := true

var _visual: Node3D
var _lampara: SpotLight3D
var _tiempo := 0.0

func _ready() -> void:
	add_to_group("jugador")
	floor_snap_length = 0.35
	# Colisión: cápsula con origen en los pies.
	var forma := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.32
	capsula.height = 1.7
	forma.shape = capsula
	forma.position.y = 0.85
	add_child(forma)
	# Modelo del explorador exportado de Blender (sin rig: se anima por código).
	_visual = Modelos.cargar("res://assets/explorador.glb.b64")
	add_child(_visual)
	Materials.aplicar(_visual)
	# Lámpara cálida protagonista, apunta hacia donde mira.
	_lampara = SpotLight3D.new()
	_lampara.position = Vector3(0.25, 2.15, 0.35)
	_lampara.light_color = Color(1.0, 0.78, 0.45)
	_lampara.light_energy = 2.2
	_lampara.spot_range = 9.0
	_lampara.spot_angle = 42.0
	_lampara.shadow_enabled = false
	add_child(_lampara)

func configurar(balance: Dictionary, cuerda: Dictionary) -> void:
	velocidad = balance["jugador"]["velocidad"]
	fuerza_salto = balance["jugador"]["salto"]
	gravedad = balance["jugador"]["gravedad"]
	velocidad_cuerda = balance["jugador"]["velocidad_cuerda"]
	cuerda_x = cuerda["x"]
	cuerda_y_arriba = cuerda["y_arriba"]
	cuerda_y_abajo = cuerda["y_abajo"]

func cerca_de_cuerda() -> bool:
	return absf(global_position.x - cuerda_x) < 0.55 and global_position.y > cuerda_y_abajo - 0.4 and global_position.y < cuerda_y_arriba + 0.6

func _physics_process(delta: float) -> void:
	_tiempo += delta
	var eje := Input.get_axis("mover_izquierda", "mover_derecha")
	if tactil_izquierda:
		eje -= 1.0
	if tactil_derecha:
		eje += 1.0
	eje = clampf(eje, -1.0, 1.0)
	var quiere_saltar := Input.is_action_just_pressed("saltar") or tactil_salto
	var quiere_bajar := Input.is_action_pressed("bajar") or tactil_abajo
	var quiere_subir := Input.is_action_pressed("saltar") or tactil_salto

	# Entrar a la cuerda: bajar desde arriba o subir desde abajo.
	if not en_cuerda and cerca_de_cuerda() and (quiere_bajar or (quiere_subir and global_position.y < cuerda_y_arriba - 0.5)):
		en_cuerda = true
		velocity = Vector3.ZERO
		global_position.x = cuerda_x

	if en_cuerda:
		velocity.x = 0.0
		velocity.y = 0.0
		if quiere_subir:
			velocity.y = velocidad_cuerda
		if quiere_bajar:
			velocity.y = -velocidad_cuerda
		# Salir de la cuerda en los extremos o saltando de lado.
		if global_position.y >= cuerda_y_arriba and velocity.y > 0.0:
			en_cuerda = false
			global_position.y = cuerda_y_arriba + 0.05
			velocity.y = 1.5
		elif global_position.y <= cuerda_y_abajo + 0.05 and velocity.y < 0.0:
			en_cuerda = false
		elif absf(eje) > 0.1 and Input.is_action_just_pressed("saltar"):
			en_cuerda = false
			velocity = Vector3(eje * velocidad, fuerza_salto * 0.7, 0)
	else:
		if not is_on_floor():
			velocity.y -= gravedad * delta
		velocity.x = eje * velocidad
		if quiere_saltar and is_on_floor():
			velocity.y = fuerza_salto

	if eje != 0.0:
		mirando_derecha = eje > 0.0
	velocity.z = 0.0
	move_and_slide()
	global_position.z = 0.0
	_animar(delta, eje)

func _animar(delta: float, eje: float) -> void:
	# Sin rig: giro al cambiar de dirección, balanceo al caminar, inclinación en cuerda.
	var giro_objetivo := 0.0 if mirando_derecha else PI
	_visual.rotation.y = lerp_angle(_visual.rotation.y, giro_objetivo, delta * 10.0)
	if en_cuerda:
		_visual.position.y = sin(_tiempo * 3.0) * 0.03
		_visual.rotation.z = sin(_tiempo * 2.0) * 0.04
	elif is_on_floor() and absf(eje) > 0.1:
		_visual.position.y = absf(sin(_tiempo * 9.0)) * 0.06
		_visual.rotation.z = sin(_tiempo * 9.0) * 0.03
	else:
		_visual.position.y = lerpf(_visual.position.y, 0.0, delta * 8.0)
		_visual.rotation.z = lerpf(_visual.rotation.z, 0.0, delta * 8.0)
	var dir := 1.0 if mirando_derecha else -1.0
	_lampara.position.x = 0.25 * dir
	_lampara.rotation_degrees = Vector3(-18.0, 90.0 * dir, 0.0)

func ajustar_lampara(fraccion_bateria: float) -> void:
	# La luz se apaga poco a poco con la batería.
	_lampara.light_energy = lerpf(0.25, 2.2, clampf(fraccion_bateria, 0.0, 1.0))
