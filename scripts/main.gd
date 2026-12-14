extends Node3D

const FRAME_SCENE: PackedScene = preload("res://assets/models/marco_metalico.glb")
const COIN_SCENE: PackedScene = preload("res://assets/models/moneda_corona.glb")
const SPRING_SCENE: PackedScene = preload("res://assets/models/plataforma_resortes.glb")

const COIN_START := Vector3(0.0, 0.43, 0.18)
const COIN_CONTACT_Y := -0.292
const GRAVITY := 2.4
const BOUNCE_SPEED := 1.62

var coin: Node3D
var spring: Node3D
var coin_velocity := 0.0
var spring_compression := 0.0
var spring_rest_scale := Vector3(0.48, 0.48, 0.48)
var bounce_total := 0
var status_label: Label

func _ready() -> void:
    _build_world()
    _build_hud()
    _reset_coin()

func _process(delta: float) -> void:
    if not is_instance_valid(coin):
        return

    coin_velocity -= GRAVITY * delta
    coin.position.y += coin_velocity * delta

    if coin.position.y <= COIN_CONTACT_Y and coin_velocity < 0.0:
        coin.position.y = COIN_CONTACT_Y
        coin_velocity = BOUNCE_SPEED
        bounce_total += 1
        spring_compression = 0.16
        status_label.text = "REBOTES DE PRUEBA  ·  %d" % bounce_total

    spring_compression = move_toward(spring_compression, 0.0, delta * 1.7)
    spring.scale = Vector3(
        spring_rest_scale.x,
        spring_rest_scale.y * (1.0 - spring_compression),
        spring_rest_scale.z
    )

func _build_world() -> void:
    var environment_node := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.025, 0.032, 0.055)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.58, 0.63, 0.78)
    environment.ambient_light_energy = 0.7
    environment_node.environment = environment
    add_child(environment_node)

    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 2.18
    camera.position = Vector3(0.0, 0.0, 4.5)
    camera.current = true
    add_child(camera)

    var key_light := DirectionalLight3D.new()
    key_light.rotation_degrees = Vector3(-24.0, -18.0, 0.0)
    key_light.light_energy = 1.35
    key_light.shadow_enabled = true
    add_child(key_light)

    var fill_light := OmniLight3D.new()
    fill_light.position = Vector3(-1.2, 0.65, 2.0)
    fill_light.light_color = Color(0.35, 0.55, 1.0)
    fill_light.light_energy = 0.45
    fill_light.omni_range = 4.0
    add_child(fill_light)

    var frame := FRAME_SCENE.instantiate() as Node3D
    frame.name = "MarcoMetalicoReal"
    frame.position = Vector3.ZERO
    add_child(frame)

    spring = SPRING_SCENE.instantiate() as Node3D
    spring.name = "PlataformaResortesReal"
    spring.position = Vector3(0.0, -0.48, 0.20)
    spring_rest_scale = Vector3(0.48, 0.48, 0.48)
    spring.scale = spring_rest_scale
    add_child(spring)

    coin = COIN_SCENE.instantiate() as Node3D
    coin.name = "MonedaCoronaReal"
    coin.scale = Vector3.ONE * 0.22
    add_child(coin)

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)

    var title := Label.new()
    title.text = "BOUNCE COINS"
    title.position = Vector2(0.0, 28.0)
    title.size = Vector2(720.0, 48.0)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 30)
    title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30))
    layer.add_child(title)

    status_label = Label.new()
    status_label.text = "MODELOS 3D ORIGINALES  ·  LISTOS"
    status_label.position = Vector2(20.0, 82.0)
    status_label.size = Vector2(680.0, 30.0)
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_font_size_override("font_size", 14)
    status_label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.94))
    layer.add_child(status_label)

func _reset_coin() -> void:
    coin.position = COIN_START
    coin_velocity = 0.0
