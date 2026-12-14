extends Node3D

const FRAME_SCENE: PackedScene = preload("res://assets/models/marco_metalico.glb")
const COIN_SCENE: PackedScene = preload("res://assets/models/moneda_corona.glb")
const PAD_SCENE: PackedScene = preload("res://assets/models/plataforma_resortes.glb")

# Measurements come from the source GLB accessor bounds (not guessed mesh AABBs).
const FRAME_SCALE := 1.15
const FRAME_HALF_WIDTH := 0.546 * FRAME_SCALE
const FRAME_TOP_Y := 0.671 * FRAME_SCALE
const FRAME_BOTTOM_Y := -0.632 * FRAME_SCALE
const BEAM_TOP_Y := -0.505 * FRAME_SCALE
const PAD_SOURCE_HALF_WIDTH := 0.980
const PAD_SOURCE_BOTTOM_Y := -0.170
const PAD_SOURCE_TOP_Y := 0.169
const PAD_TARGET_WIDTH := 0.555 * FRAME_SCALE
const PAD_SCALE_X := PAD_TARGET_WIDTH / (PAD_SOURCE_HALF_WIDTH * 2.0)
const PAD_SCALE_Y := 0.34
const PAD_SCALE_Z := 0.42
const PAD_BOTTOM_Y := BEAM_TOP_Y
const PAD_TOP_Y := PAD_BOTTOM_Y + (PAD_SOURCE_TOP_Y - PAD_SOURCE_BOTTOM_Y) * PAD_SCALE_Y * FRAME_SCALE
const COIN_SCALE := 0.085 * FRAME_SCALE
const COIN_RADIUS := 0.474 * COIN_SCALE
const ARENA_HEIGHT := FRAME_TOP_Y - PAD_TOP_Y
const GRAVITY := 2.65
const MIN_BOUNCE_HEIGHT := 0.43
const MAX_BOUNCE_HEIGHT := 0.85
const SIDE_LIMIT := FRAME_HALF_WIDTH * 0.88 - COIN_RADIUS
const FRONT_Z := 0.19
const MAX_SPIN := 8.0
const SAVE_PATH := "user://bounce_coins_save.cfg"

var coin_visual: Node3D
var pad_visual: Node3D
var coin_position := Vector3.ZERO
var coin_velocity := Vector3.ZERO
var coin_spin := Vector3.ZERO
var coin_active := false
var bounce_total := 0
var coins := 0.0
var best_combo := 0
var combo := 0
var pad_level := 1
var coin_level := 1
var coin_value := 1.0
var pad_flash := 0.0
var pad_rng := RandomNumberGenerator.new()
var hud: CanvasLayer
var coins_label: Label
var bounce_label: Label
var combo_label: Label
var level_label: Label
var message_label: Label
var upgrade_button: Button
var coin_upgrade_button: Button
var coin_cost := 10.0
var upgrade_cost := 25.0
var auto_save_clock := 0.0

func _ready() -> void:
    pad_rng.randomize()
    _load_progress()
    _build_world()
    _build_hud()
    _build_coin()
    _reset_coin()
    _refresh_hud()

func _physics_process(delta: float) -> void:
    if not coin_active:
        return
    coin_velocity.y -= GRAVITY * delta
    coin_position += coin_velocity * delta

    # Side rails: reflect velocity and keep the coin inside the real frame span.
    if coin_position.x < -SIDE_LIMIT:
        coin_position.x = -SIDE_LIMIT
        coin_velocity.x = absf(coin_velocity.x) * 0.78
        coin_spin.z += 0.45
    elif coin_position.x > SIDE_LIMIT:
        coin_position.x = SIDE_LIMIT
        coin_velocity.x = -absf(coin_velocity.x) * 0.78
        coin_spin.z -= 0.45

    # The frame is a shallow front-facing model. Keep the coin on its visible play plane.
    coin_position.z = FRONT_Z

    # Fixed pad bounce with a controlled, varied apex (never above 85% of cage height).
    if coin_velocity.y < 0.0 and coin_position.y - COIN_RADIUS <= PAD_TOP_Y:
        coin_position.y = PAD_TOP_Y + COIN_RADIUS
        var height_ratio := pad_rng.randf_range(MIN_BOUNCE_HEIGHT, MAX_BOUNCE_HEIGHT)
        var target_height := ARENA_HEIGHT * height_ratio
        coin_velocity.y = sqrt(2.0 * GRAVITY * target_height)
        coin_velocity.x = clampf(coin_velocity.x + pad_rng.randf_range(-0.10, 0.10), -0.34, 0.34)
        coin_velocity.z = 0.0
        coin_spin += Vector3(pad_rng.randf_range(-1.4, 1.4), pad_rng.randf_range(-1.4, 1.4), pad_rng.randf_range(-1.4, 1.4))
        coin_spin = coin_spin.limit_length(MAX_SPIN)
        bounce_total += 1
        combo += 1
        best_combo = maxi(best_combo, combo)
        coins += coin_value * float(pad_level) * (1.0 + float(mini(combo, 20)) * 0.025)
        pad_flash = 0.16
        _refresh_hud()
        _save_progress()

    # Safety recovery is only a last-resort reset; it never adds a wall or changes the bounce height.
    if coin_position.y < FRAME_BOTTOM_Y - 0.30 or absf(coin_position.x) > FRAME_HALF_WIDTH + 0.35:
        _reset_coin()

    coin_visual.position = coin_position
    coin_visual.rotation += coin_spin * delta
    coin_spin = coin_spin.lerp(Vector3.ZERO, delta * 0.045)

    if pad_flash > 0.0:
        pad_flash = maxf(0.0, pad_flash - delta)
        var pulse := 1.0 + sin((0.16 - pad_flash) / 0.16 * PI) * 0.035
        pad_visual.scale = Vector3(PAD_SCALE_X * FRAME_SCALE, PAD_SCALE_Y * FRAME_SCALE * pulse, PAD_SCALE_Z * FRAME_SCALE)
    else:
        pad_visual.scale = Vector3(PAD_SCALE_X * FRAME_SCALE, PAD_SCALE_Y * FRAME_SCALE, PAD_SCALE_Z * FRAME_SCALE)

    auto_save_clock += delta
    if auto_save_clock >= 8.0:
        auto_save_clock = 0.0
        _save_progress()

func _build_world() -> void:
    var environment_node := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("#080a10")
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("#b9c6e8")
    environment.ambient_light_energy = 0.82
    environment_node.environment = environment
    add_child(environment_node)

    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 2.40
    camera.position = Vector3(0.0, 0.01, 4.2)
    camera.current = true
    add_child(camera)

    var key_light := DirectionalLight3D.new()
    key_light.rotation_degrees = Vector3(-20.0, -18.0, 0.0)
    key_light.light_energy = 1.35
    key_light.shadow_enabled = true
    add_child(key_light)

    var fill_light := OmniLight3D.new()
    fill_light.position = Vector3(-1.1, 0.65, 1.8)
    fill_light.light_color = Color("#6c91ff")
    fill_light.light_energy = 0.55
    fill_light.omni_range = 4.0
    add_child(fill_light)

    var frame := FRAME_SCENE.instantiate() as Node3D
    frame.name = "JaulaMetalica"
    frame.scale = Vector3.ONE * FRAME_SCALE
    add_child(frame)

    pad_visual = PAD_SCENE.instantiate() as Node3D
    pad_visual.name = "PadResortesSobreViga"
    pad_visual.scale = Vector3(PAD_SCALE_X * FRAME_SCALE, PAD_SCALE_Y * FRAME_SCALE, PAD_SCALE_Z * FRAME_SCALE)
    # The pad's lower edge sits exactly on the top edge of the bottom crossbeam.
    pad_visual.position = Vector3(0.0, PAD_BOTTOM_Y - PAD_SOURCE_BOTTOM_Y * PAD_SCALE_Y * FRAME_SCALE, FRONT_Z - 0.015)
    add_child(pad_visual)

func _build_coin() -> void:
    coin_visual = COIN_SCENE.instantiate() as Node3D
    coin_visual.name = "MonedaCoronaFisica"
    coin_visual.scale = Vector3.ONE * COIN_SCALE
    add_child(coin_visual)

func _reset_coin() -> void:
    coin_position = Vector3(-0.12, PAD_TOP_Y + ARENA_HEIGHT * 0.60, FRONT_Z)
    coin_velocity = Vector3(0.12, -0.08, 0.0)
    coin_spin = Vector3(2.6, 1.7, 2.2)
    coin_visual.position = coin_position
    coin_visual.rotation = Vector3.ZERO
    coin_active = true
    combo = 0

func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(root)

    var title := Label.new()
    title.text = "BOUNCE COINS"
    title.set_anchors_preset(Control.PRESET_TOP_WIDE)
    title.offset_top = 22.0
    title.offset_bottom = 66.0
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 29)
    title.add_theme_color_override("font_color", Color("#ffbd55"))
    root.add_child(title)

    coins_label = _make_label(root, "MONEDAS  0", 78.0, 30, 18, Color("#fff1d1"))
    bounce_label = _make_label(root, "REBOTES  0", 112.0, 26, 15, Color("#b8c7e8"))
    combo_label = _make_label(root, "RACHA  x0", 140.0, 24, 14, Color("#ffb64c"))
    level_label = _make_label(root, "PAD NIVEL 1  ·  MONEDA NIVEL 1", 174.0, 24, 12, Color("#8f9bb5"))

    message_label = _make_label(root, "Cada contacto con el resorte suma monedas", 0.0, 26, 12, Color("#aeb9d2"))
    message_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    message_label.offset_top = -166.0
    message_label.offset_bottom = -140.0

    upgrade_button = _make_button(root, "MEJORAR RESORTE  ·  25", -112.0, Color("#f59e35"))
    upgrade_button.pressed.connect(_buy_upgrade)
    coin_upgrade_button = _make_button(root, "MEJORAR MONEDA  ·  10", -58.0, Color("#6f82bd"))
    coin_upgrade_button.pressed.connect(_buy_coin_upgrade)

    var hint := Label.new()
    hint.text = "Toca la arena para dar impulso lateral"
    hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    hint.offset_top = -25.0
    hint.offset_bottom = -5.0
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size", 11)
    hint.add_theme_color_override("font_color", Color("#69758f"))
    root.add_child(hint)

    root.gui_input.connect(_on_hud_input)

func _make_label(parent: Control, value: String, y: float, height: float, size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = value
    label.set_anchors_preset(Control.PRESET_TOP_WIDE)
    label.offset_top = y
    label.offset_bottom = y + height
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    parent.add_child(label)
    return label

func _make_button(parent: Control, value: String, bottom_offset: float, color: Color) -> Button:
    var button := Button.new()
    button.text = value
    button.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    button.offset_left = 34.0
    button.offset_right = -34.0
    button.offset_top = bottom_offset
    button.offset_bottom = bottom_offset + 44.0
    button.add_theme_font_size_override("font_size", 14)
    button.add_theme_color_override("font_color", Color("#10131b"))
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.corner_radius_top_left = 12
    style.corner_radius_top_right = 12
    style.corner_radius_bottom_left = 12
    style.corner_radius_bottom_right = 12
    button.add_theme_stylebox_override("normal", style)
    var pressed_style := style.duplicate() as StyleBoxFlat
    pressed_style.bg_color = color.darkened(0.18)
    button.add_theme_stylebox_override("pressed", pressed_style)
    parent.add_child(button)
    return button

func _on_hud_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch and event.pressed:
        _nudge_coin(event.position.x)
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _nudge_coin(event.position.x)

func _nudge_coin(screen_x: float) -> void:
    var center := get_viewport().get_visible_rect().size.x * 0.5
    coin_velocity.x = clampf((screen_x - center) / center * 0.34, -0.34, 0.34)
    coin_spin += Vector3(0.8, 1.2, 0.6)
    message_label.text = "¡Impulso lateral!"

func _buy_upgrade() -> void:
    if coins < upgrade_cost:
        message_label.text = "Te faltan %.0f monedas" % (upgrade_cost - coins)
        return
    coins -= upgrade_cost
    pad_level += 1
    coin_value *= 1.22
    upgrade_cost = ceilf(upgrade_cost * 1.65)
    message_label.text = "Resorte mejorado · recompensa x%.2f" % coin_value
    _refresh_hud()
    _save_progress()

func _buy_coin_upgrade() -> void:
    if coins < coin_cost:
        message_label.text = "Te faltan %.0f monedas" % (coin_cost - coins)
        return
    coins -= coin_cost
    coin_level += 1
    coin_value *= 1.35
    coin_cost = ceilf(coin_cost * 1.55)
    message_label.text = "Moneda mejorada · valor x%.2f" % coin_value
    _refresh_hud()
    _save_progress()

func _refresh_hud() -> void:
    if not is_instance_valid(coins_label):
        return
    coins_label.text = "MONEDAS  %.0f" % coins
    bounce_label.text = "REBOTES  %d" % bounce_total
    combo_label.text = "RACHA  x%d  ·  RÉCORD %d" % [combo, best_combo]
    level_label.text = "PAD NIVEL %d  ·  MONEDA NIVEL %d" % [pad_level, coin_level]
    upgrade_button.text = "MEJORAR RESORTE  ·  %.0f" % upgrade_cost
    coin_upgrade_button.text = "MEJORAR MONEDA  ·  %.0f" % coin_cost

func _save_progress() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("game", "coins", coins)
    cfg.set_value("game", "bounces", bounce_total)
    cfg.set_value("game", "best_combo", best_combo)
    cfg.set_value("game", "pad_level", pad_level)
    cfg.set_value("game", "coin_value", coin_value)
    cfg.set_value("game", "upgrade_cost", upgrade_cost)
    cfg.set_value("game", "coin_cost", coin_cost)
    cfg.save(SAVE_PATH)

func _load_progress() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return
    coins = float(cfg.get_value("game", "coins", 0.0))
    bounce_total = int(cfg.get_value("game", "bounces", 0))
    best_combo = int(cfg.get_value("game", "best_combo", 0))
    pad_level = int(cfg.get_value("game", "pad_level", 1))
    coin_value = float(cfg.get_value("game", "coin_value", 1.0))
    upgrade_cost = float(cfg.get_value("game", "upgrade_cost", 25.0))
    coin_cost = float(cfg.get_value("game", "coin_cost", 10.0))
