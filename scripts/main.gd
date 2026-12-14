extends Node3D

const FRAME_SCENE: PackedScene = preload("res://assets/models/marco_metalico.glb")
const COIN_SCENE: PackedScene = preload("res://assets/models/moneda_corona.glb")
const SPRING_SCENE: PackedScene = preload("res://assets/models/plataforma_resortes.glb")

# The pad spans only the straight lower crossbeam, not the full cage width.
const PAD_SOURCE_HALF_WIDTH := 0.980
const PAD_TARGET_HALF_WIDTH := 0.315
const PAD_SCALE_X := PAD_TARGET_HALF_WIDTH / PAD_SOURCE_HALF_WIDTH
const PAD_SCALE := Vector3(PAD_SCALE_X, 0.48, 0.48)
const PAD_TOP_Y := -0.505
const PAD_TOP_LOCAL := 0.169
const PAD_CENTER_Y := PAD_TOP_Y - PAD_TOP_LOCAL * PAD_SCALE.y
const PAD_PHYSICS_WIDTH := PAD_TARGET_HALF_WIDTH * 2.0
const COIN_SCALE := 0.085
const COIN_RADIUS := 0.948 * COIN_SCALE * 0.5
const COIN_THICKNESS := 0.162 * COIN_SCALE
const MIN_PAD_BOUNCE_SPEED := 2.15
const START_POSITION := Vector3(-0.12, 0.35, 0.19)

var coin_body: RigidBody3D
var spring: Node3D
var bounce_total := 0
var was_touching_pad := false
var status_label: Label
var spring_home := Vector3(0.0, PAD_CENTER_Y, 0.20)

func _ready() -> void:
    _build_world()
    _build_hud()
    _build_coin()
    _reset_coin()

func _physics_process(_delta: float) -> void:
    if not is_instance_valid(coin_body):
        return

    var touching_pad := false
    for collider in coin_body.get_colliding_bodies():
        if collider.name == "SuperficieFisicaPad":
            touching_pad = true
            break

    if touching_pad and not was_touching_pad:
        bounce_total += 1
        status_label.text = "REBOTES  ·  %d" % bounce_total

        # Guaranteed upward impulse: the coin can never settle on the pad.
        var velocity := coin_body.linear_velocity
        velocity.y = maxf(velocity.y, MIN_PAD_BOUNCE_SPEED)
        coin_body.linear_velocity = velocity

        # Each landing adds a small random torque so the coin tumbles naturally.
        coin_body.apply_torque_impulse(Vector3(
            randf_range(-0.018, 0.018),
            randf_range(-0.018, 0.018),
            randf_range(-0.024, 0.024)
        ))
        spring.scale.y = PAD_SCALE.y * 0.88
    else:
        spring.scale.y = move_toward(spring.scale.y, PAD_SCALE.y, 0.012)

    was_touching_pad = touching_pad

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
    add_child(frame)

    spring = SPRING_SCENE.instantiate() as Node3D
    spring.name = "PadSoloSobreVigaHorizontal"
    spring.position = spring_home
    spring.scale = PAD_SCALE
    add_child(spring)

    # Collision surface matches the short pad, centered on the lower straight beam.
    _add_static_box("SuperficieFisicaPad", Vector3(0.0, PAD_TOP_Y - 0.018, 0.20),
        Vector3(PAD_PHYSICS_WIDTH, 0.035, 0.24), 0.92, 0.035)
    _add_static_box("ColisionParedIzquierda", Vector3(-0.515, 0.02, 0.20),
        Vector3(0.045, 1.08, 0.20), 0.48, 0.10)
    _add_static_box("ColisionParedDerecha", Vector3(0.515, 0.02, 0.20),
        Vector3(0.045, 1.08, 0.20), 0.48, 0.10)

func _add_static_box(node_name: String, at: Vector3, dimensions: Vector3, bounce: float, friction: float) -> void:
    var body := StaticBody3D.new()
    body.name = node_name
    body.position = at
    var shape_node := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = dimensions
    shape_node.shape = shape
    body.add_child(shape_node)
    var material := PhysicsMaterial.new()
    material.bounce = bounce
    material.friction = friction
    body.physics_material_override = material
    add_child(body)

func _build_coin() -> void:
    coin_body = RigidBody3D.new()
    coin_body.name = "MonedaFisica"
    coin_body.mass = 0.012
    coin_body.gravity_scale = 1.0
    coin_body.linear_damp = 0.008
    coin_body.angular_damp = 0.008
    coin_body.can_sleep = false
    coin_body.contact_monitor = true
    coin_body.max_contacts_reported = 8
    coin_body.continuous_cd = true

    var coin_material := PhysicsMaterial.new()
    coin_material.bounce = 0.72
    coin_material.friction = 0.10
    coin_body.physics_material_override = coin_material
    add_child(coin_body)

    var collision := CollisionShape3D.new()
    var cylinder := CylinderShape3D.new()
    cylinder.radius = COIN_RADIUS
    cylinder.height = COIN_THICKNESS
    collision.shape = cylinder
    collision.rotation_degrees.x = 90.0
    coin_body.add_child(collision)

    var visual := COIN_SCENE.instantiate() as Node3D
    visual.name = "ModeloMonedaCorona"
    visual.scale = Vector3.ONE * COIN_SCALE
    coin_body.add_child(visual)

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
    status_label.text = "MONEDA 3D  ·  REBOTE CONTINUO"
    status_label.position = Vector2(20.0, 82.0)
    status_label.size = Vector2(680.0, 30.0)
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_font_size_override("font_size", 14)
    status_label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.94))
    layer.add_child(status_label)

func _reset_coin() -> void:
    coin_body.global_position = START_POSITION
    coin_body.linear_velocity = Vector3(0.42, -0.05, 0.0)
    coin_body.angular_velocity = Vector3(5.2, 3.4, 2.1)
    coin_body.sleeping = false
