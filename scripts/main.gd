extends Node3D

const FRAME_SCENE: PackedScene = preload("res://assets/models/marco_metalico.glb")
const COIN_SCENE: PackedScene = preload("res://assets/models/moneda_corona.glb")
const PAD_SCENE: PackedScene = preload("res://assets/models/plataforma_resortes.glb")

const COIN_SCALE := 0.085
const COIN_RADIUS := 0.948 * COIN_SCALE * 0.5
const COIN_THICKNESS := 0.162 * COIN_SCALE

# Fixed bounce: same vertical speed on every pad contact, never accumulated.
const PAD_BOUNCE_MIN_HEIGHT_RATIO := 0.42
const PAD_BOUNCE_MAX_HEIGHT_RATIO := 0.85
const ARENA_HEIGHT := 2.25
const GRAVITY := 9.8
const PAD_WIDTH_RATIO := 0.98
const MAX_SIDE_SPEED := 0.18
const MAX_SPIN_SPEED := 7.0
const ARENA_Z := 0.20
const FRAME_HALF_WIDTH := 0.545
const DEPTH_MIN := -0.02
const DEPTH_MAX := 0.42

var coin_body: RigidBody3D
var pad_visual: Node3D
var pad_surface: StaticBody3D
var bounce_total := 0
var status_label: Label
var beam_top_y := -0.475
var beam_center_x := 0.0
var beam_width := 0.584
var pad_top_y := -0.30
var bounce_rng := RandomNumberGenerator.new()

func _ready() -> void:
    bounce_rng.randomize()
    _build_world()
    _build_hud()
    _build_coin()
    _reset_coin()

func _physics_process(_delta: float) -> void:
    if not is_instance_valid(coin_body):
        return
    var v := coin_body.linear_velocity
    # Clamp only horizontal/depth drift. Vertical motion remains gravity-driven
    # between contacts and is reset to one fixed value on every landing.
    v.x = clampf(v.x, -MAX_SIDE_SPEED, MAX_SIDE_SPEED)
    v.z = clampf(v.z, -0.10, 0.10)
    v.y = clampf(v.y, -3.8, sqrt(2.0 * GRAVITY * ARENA_HEIGHT * PAD_BOUNCE_MAX_HEIGHT_RATIO))
    coin_body.linear_velocity = v

    var w := coin_body.angular_velocity
    if w.length() > MAX_SPIN_SPEED:
        coin_body.angular_velocity = w.normalized() * MAX_SPIN_SPEED

    # Recovery guard: if a collision is ever missed, return the coin to the
    # play area instead of allowing it to disappear below or behind the cage.
    if coin_body.global_position.y < beam_top_y - 0.62 or absf(coin_body.global_position.x - beam_center_x) > FRAME_HALF_WIDTH + 0.10 or coin_body.global_position.z < DEPTH_MIN or coin_body.global_position.z > DEPTH_MAX:
        _reset_coin()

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

    _measure_lower_beam(frame)

    pad_visual = PAD_SCENE.instantiate() as Node3D
    pad_visual.name = "PadSobreVigaInferior"
    add_child(pad_visual)
    _fit_pad_to_beam()

    # The collision top is calculated from the actual pad mesh bounds, not a guessed offset.
    pad_surface = _add_static_box("SuperficieFisicaPad",
        Vector3(beam_center_x, pad_top_y - 0.010, ARENA_Z),
        Vector3(beam_width * PAD_WIDTH_RATIO, 0.020, 0.22), 0.0, 0.28)

    _build_containment()

func _measure_lower_beam(frame: Node3D) -> void:
    var best_area := 0.0
    var found := false
    for node in frame.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var local_transform: Transform3D = frame.global_transform.affine_inverse() * mesh_instance.global_transform
        var bounds: AABB = mesh_instance.get_aabb().transformed(local_transform)
        # Find the lowest broad, thin horizontal mesh piece: the lower crossbeam.
        if bounds.size.x < 0.24 or bounds.size.x < bounds.size.y * 2.4 or bounds.size.y > 0.20:
            continue
        var area := bounds.size.x * bounds.size.z
        if not found or bounds.position.y < beam_top_y and area > best_area * 0.35:
            found = true
            best_area = area
            beam_top_y = bounds.position.y + bounds.size.y
            beam_center_x = bounds.position.x + bounds.size.x * 0.5
            beam_width = bounds.size.x
    if not found:
        # Conservative fallback for the supplied frame model.
        beam_top_y = -0.475
        beam_center_x = 0.0
        beam_width = 0.584

func _fit_pad_to_beam() -> void:
    var pad_bounds := _combined_mesh_bounds(pad_visual, pad_visual)
    if pad_bounds.size.x <= 0.001 or pad_bounds.size.y <= 0.001:
        pad_visual.position = Vector3(beam_center_x, beam_top_y + 0.055, ARENA_Z)
        pad_visual.scale = Vector3(beam_width * 0.90, 0.32, 0.40)
        pad_top_y = beam_top_y + 0.11
        return

    var desired_width := beam_width * PAD_WIDTH_RATIO
    var sx := desired_width / pad_bounds.size.x
    var sy := minf(0.15 / pad_bounds.size.y, 0.40)
    var sz := 0.40
    pad_visual.scale = Vector3(sx, sy, sz)

    # The pad spans only the measured upper horizontal edge of the lower beam.
    # Its lower mesh edge is flush with the beam top; no side rails are included.
    var pad_bottom_local := pad_bounds.position.y
    var pad_top_local := pad_bounds.position.y + pad_bounds.size.y
    var center_x_local := pad_bounds.position.x + pad_bounds.size.x * 0.5
    pad_visual.position = Vector3(
        beam_center_x - center_x_local * sx,
        beam_top_y - pad_bottom_local * sy,
        ARENA_Z
    )
    pad_top_y = beam_top_y + pad_bounds.size.y * sy

func _combined_mesh_bounds(root: Node3D, relative_to: Node3D) -> AABB:
    var initialized := false
    var result := AABB()
    for node in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var local_transform: Transform3D = relative_to.global_transform.affine_inverse() * mesh_instance.global_transform
        var bounds: AABB = mesh_instance.get_aabb().transformed(local_transform)
        result = bounds if not initialized else result.merge(bounds)
        initialized = true
    return result

func _build_containment() -> void:
    # Continuous invisible enclosure matching the inside of the U-shaped frame.
    # The front panel is on the camera side; it prevents the coin passing
    # through the open visual face while remaining completely invisible.
    var enclosure_width := maxf(beam_width * 1.95, 1.08)
    var enclosure_height := 2.25
    var enclosure_center_y := beam_top_y + enclosure_height * 0.50
    var side_x := enclosure_width * 0.50 - 0.025
    var wall_depth := 0.035
    var front_z := ARENA_Z + 0.19
    var back_z := ARENA_Z - 0.19

    _add_static_box("MuroInvisibleIzquierdo",
        Vector3(beam_center_x - side_x, enclosure_center_y, ARENA_Z),
        Vector3(0.05, enclosure_height, 0.42), 0.0, 0.25)
    _add_static_box("MuroInvisibleDerecho",
        Vector3(beam_center_x + side_x, enclosure_center_y, ARENA_Z),
        Vector3(0.05, enclosure_height, 0.42), 0.0, 0.25)

    # Full-height front and rear walls, not just small depth strips.
    _add_static_box("MuroInvisibleFrontal",
        Vector3(beam_center_x, enclosure_center_y, front_z),
        Vector3(enclosure_width, enclosure_height, wall_depth), 0.0, 0.25)
    _add_static_box("MuroInvisibleTrasero",
        Vector3(beam_center_x, enclosure_center_y, back_z),
        Vector3(enclosure_width, enclosure_height, wall_depth), 0.0, 0.25)

    # Invisible ceiling closes the open top so a high bounce cannot escape.
    _add_static_box("TechoInvisible",
        Vector3(beam_center_x, beam_top_y + enclosure_height, ARENA_Z),
        Vector3(enclosure_width, 0.04, 0.42), 0.0, 0.25)

    # Bottom catcher sits just below the spring pad; it returns the coin
    # to play if an edge contact is missed, rather than letting it fall away.
    _add_static_box("RedSeguridadInferior",
        Vector3(beam_center_x, beam_top_y - 0.34, ARENA_Z),
        Vector3(enclosure_width * 0.96, 0.035, 0.42), 0.0, 0.25)

func _add_static_box(node_name: String, at: Vector3, dimensions: Vector3, bounce: float, friction: float) -> StaticBody3D:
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
    return body

func _build_coin() -> void:
    coin_body = RigidBody3D.new()
    coin_body.name = "MonedaFisica"
    coin_body.mass = 0.012
    coin_body.gravity_scale = 1.0
    coin_body.linear_damp = 0.025
    coin_body.angular_damp = 0.10
    coin_body.can_sleep = false
    coin_body.contact_monitor = true
    coin_body.max_contacts_reported = 12
    coin_body.continuous_cd = true
    coin_body.body_entered.connect(_on_coin_body_entered)

    var coin_material := PhysicsMaterial.new()
    coin_material.bounce = 0.0
    coin_material.friction = 0.22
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

func _on_coin_body_entered(body: Node) -> void:
    if body.name == "SuperficieFisicaPad" or body.name == "RedSeguridadInferior":
        bounce_total += 1
        status_label.text = "REBOTES  ·  %d" % bounce_total
        var velocity := coin_body.linear_velocity
        # Vary each bounce apex while keeping it below 85% of cage height.
        var height_ratio := bounce_rng.randf_range(PAD_BOUNCE_MIN_HEIGHT_RATIO, PAD_BOUNCE_MAX_HEIGHT_RATIO)
        var target_height := ARENA_HEIGHT * height_ratio
        velocity.y = sqrt(2.0 * GRAVITY * target_height)
        velocity.x = clampf(velocity.x, -MAX_SIDE_SPEED, MAX_SIDE_SPEED)
        velocity.z = clampf(velocity.z, -0.06, 0.06)
        coin_body.linear_velocity = velocity
        coin_body.sleeping = false
        # Preserve the tumble but prevent spin from becoming extreme.
        var spin := coin_body.angular_velocity
        if spin.length() > MAX_SPIN_SPEED:
            spin = spin.normalized() * MAX_SPIN_SPEED
        coin_body.angular_velocity = spin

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
    status_label.text = "REBOTE CONSTANTE  ·  FÍSICA CONTROLADA"
    status_label.position = Vector2(20.0, 82.0)
    status_label.size = Vector2(680.0, 30.0)
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_font_size_override("font_size", 14)
    status_label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.94))
    layer.add_child(status_label)

func _reset_coin() -> void:
    coin_body.global_position = Vector3(beam_center_x - 0.10, pad_top_y + 0.36, ARENA_Z)
    coin_body.linear_velocity = Vector3(0.10, -0.05, 0.0)
    coin_body.angular_velocity = Vector3(2.1, 1.4, 1.0)
    coin_body.sleeping = false
