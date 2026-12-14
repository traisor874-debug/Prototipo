extends Node3D

const FRAME_SCENE: PackedScene = preload("res://assets/models/marco_metalico.glb")
const COIN_SCENE: PackedScene = preload("res://assets/models/moneda_corona.glb")
const SPRING_SCENE: PackedScene = preload("res://assets/models/plataforma_resortes.glb")

# Model dimensions measured from the supplied GLB files.
const FRAME_HALF_WIDTH := 0.545
const FRAME_BOTTOM := -0.632
const PAD_SOURCE_HALF_WIDTH := 0.980
const PAD_SCALE_X := (FRAME_HALF_WIDTH * 2.0) / (PAD_SOURCE_HALF_WIDTH * 2.0)
const PAD_SCALE := Vector3(PAD_SCALE_X, 0.48, 0.48)
const PAD_CENTER_Y := -0.485
const PAD_TOP_Y := PAD_CENTER_Y + (0.169 * PAD_SCALE.y)
const COIN_SCALE := 0.085
const COIN_RADIUS := 0.948 * COIN_SCALE * 0.5
const WALL_LIMIT := FRAME_HALF_WIDTH - COIN_RADIUS - 0.045
const GRAVITY := 2.55
const BOUNCE_SPEED := 1.72
const HORIZONTAL_DAMPING := 0.985
const SPIN_DAMPING := 0.997

var coin: Node3D
var spring: Node3D
var coin_velocity := Vector2.ZERO
var spin_angle := 0.0
var spin_velocity := 0.0
var wobble_angle := 0.0
var wobble_velocity := 0.0
var spring_compression := 0.0
var bounce_total := 0
var status_label: Label
var coin_home := Vector3(0.0, 0.37, 0.18)

func _ready() -> void:
    _build_world()
    _build_hud()
    _reset_coin()

func _physics_process(delta: float) -> void:
    if not is_instance_valid(coin):
        return

    # 2D flight inside the 3D model: gravity, lateral drift and wall impacts.
    coin_velocity.y -= GRAVITY * delta
    coin.position.x += coin_velocity.x * delta
    coin.position.y += coin_velocity.y * delta

    if coin.position.x < -WALL_LIMIT:
        coin.position.x = -WALL_LIMIT
        coin_velocity.x = absf(coin_velocity.x) * 0.82
        spin_velocity += 1.8
        wobble_velocity += 0.7
    elif coin.position.x > WALL_LIMIT:
        coin.position.x = WALL_LIMIT
        coin_velocity.x = -absf(coin_velocity.x) * 0.82
        spin_velocity -= 1.8
        wobble_velocity -= 0.7

    if coin.position.y <= PAD_TOP_Y + COIN_RADIUS and coin_velocity.y < 0.0:
        coin.position.y = PAD_TOP_Y + COIN_RADIUS
        coin_velocity.y = BOUNCE_SPEED
        # A real-looking bounce is not a vertical loop: each impact changes drift and spin.
        var impact_side := signf(coin.position.x)
        if absf(coin.position.x) < 0.10:
            impact_side = 1.0 if randf() > 0.5 else -1.0
        coin_velocity.x = clampf(coin_velocity.x + randf_range(-0.42, 0.42) + impact_side * randf_range(-0.12, 0.12), -0.78, 0.78)
        spin_velocity += randf_range(5.0, 8.5) * (1.0 if randf() > 0.5 else -1.0)
        wobble_velocity += randf_range(-1.6, 1.6)
        spring_compression = 0.12
        bounce_total += 1
        status_label.text = "REBOTES  ·  %d" % bounce_total

    # Flip the coin around its horizontal axis; add a small independent wobble.
    spin_velocity *= SPIN_DAMPING
    wobble_velocity *= 0.992
    spin_angle += spin_velocity * delta
    wobble_angle += wobble_velocity * delta
    coin.rotation = Vector3(spin_angle, sin(wobble_angle) * 0.16, sin(wobble_angle * 0.55) * 0.08)
    coin_velocity.x *= HORIZONTAL_DAMPING

    spring_compression = move_toward(spring_compression, 0.0, delta * 0.9)
    spring.scale = Vector3(PAD_SCALE.x, PAD_SCALE.y * (1.0 - spring_compression), PAD_SCALE.z)
    spring.position.y = PAD_CENTER_Y - spring_compression * 0.035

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
    spring.name = "PlataformaResortesAjustada"
    spring.position = Vector3(0.0, PAD_CENTER_Y, 0.20)
    spring.scale = PAD_SCALE
    add_child(spring)

    coin = COIN_SCENE.instantiate() as Node3D
    coin.name = "MonedaCoronaPequena"
    coin.scale = Vector3.ONE * COIN_SCALE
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
    status_label.text = "MONEDA 3D  ·  FÍSICA DE REBOTE"
    status_label.position = Vector2(20.0, 82.0)
    status_label.size = Vector2(680.0, 30.0)
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_font_size_override("font_size", 14)
    status_label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.94))
    layer.add_child(status_label)

func _reset_coin() -> void:
    coin.position = coin_home
    coin_velocity = Vector2(0.18, 0.0)
    spin_angle = 0.0
    spin_velocity = 2.0
    wobble_angle = 0.0
    wobble_velocity = 0.0
