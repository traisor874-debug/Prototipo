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
const PAD_TARGET_WIDTH := 0.462 * FRAME_SCALE
const PAD_SCALE_X := PAD_TARGET_WIDTH / (PAD_SOURCE_HALF_WIDTH * 2.0)
# Anchura real renderizada del pad (incluye la escala global del marco).
const PAD_WORLD_WIDTH := PAD_SOURCE_HALF_WIDTH * 2.0 * PAD_SCALE_X * FRAME_SCALE
const FRAME_BEAM_HALF_THICKNESS := 0.050 * FRAME_SCALE
const PAD_SCALE_Y := 0.34
const PAD_SCALE_Z := 0.42
const PAD_BOTTOM_Y := BEAM_TOP_Y - 0.04 # Lower the pad so the spring ends meet the upper edge of the bottom beam.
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
const SAVE_VERSION := 4

var coin_visuals: Array[Node3D] = []
var coin_positions: Array[Vector3] = []
var coin_velocities: Array[Vector3] = []
var coin_spins: Array[Vector3] = []
var coin_values: Array[float] = []
var pad_visual: Node3D
var bounce_total := 0
var coins := 0.0
var best_combo := 0
var combo := 0
var pad_level := 1
var coin_level := 1
var coin_value := 1.0
var coin_count := 1
var generation_count := 0
var merge_count := 0
var pad_flash := 0.0
var pad_rng := RandomNumberGenerator.new()
var hud: CanvasLayer
var coins_label: Label
var level_label: Label
var message_label: Label
var generate_button: Button
var merge_button: Button
var coin_cost := 18.0
var generation_base_cost := 18.0
var auto_save_clock := 0.0
var auto_merge_unlocked := false
var auto_merge_cost := 250.0
var bounce_upgrade_level := 0
var bounce_upgrade_cost := 75.0
var world_index := 0
var world_unlock_cost := 500.0
var world_label: Label
var upgrade_button: Button
var auto_button: Button
var world_button: Button

func _ready() -> void:
    pad_rng.randomize()
    _load_progress()
    _build_world()
    _build_hud()
    _build_coin()
    _refresh_hud()

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
        _save_progress()

func _physics_process(delta: float) -> void:
    if coin_visuals.is_empty():
        return
    # Fixed substeps reduce tunnelling through the narrow diagonal beams during
    # frame spikes. Rendering remains frame-rate independent.
    var substeps := maxi(1, ceili(delta / (1.0 / 120.0)))
    var step_delta := delta / float(substeps)
    var reward_total := 0.0
    for i in range(coin_visuals.size()):
        var velocity := coin_velocities[i]
        var position := coin_positions[i]
        var spin := coin_spins[i]
        for step in range(substeps):
            var previous_y := position.y
            velocity.y -= GRAVITY * step_delta
            position += velocity * step_delta
            var beam_hit := _resolve_frame_beam_collision(position, velocity)
            position = beam_hit.position
            velocity = beam_hit.velocity
            position.z = FRONT_Z
            var over_active_pad := absf(position.x) <= PAD_WORLD_WIDTH * 0.5
            var crossed_pad_top := velocity.y < 0.0 and previous_y - COIN_RADIUS > PAD_TOP_Y and position.y - COIN_RADIUS <= PAD_TOP_Y
            if crossed_pad_top and over_active_pad:
                position.y = PAD_TOP_Y + COIN_RADIUS
                var height_ratio := pad_rng.randf_range(MIN_BOUNCE_HEIGHT, MAX_BOUNCE_HEIGHT) * (1.0 + float(bounce_upgrade_level) * 0.06 + float(world_index) * 0.08)
                velocity.y = sqrt(2.0 * GRAVITY * ARENA_HEIGHT * height_ratio)
                velocity.x = clampf(velocity.x + pad_rng.randf_range(-0.10, 0.10), -0.34, 0.34)
                velocity.z = 0.0
                spin += Vector3(pad_rng.randf_range(-1.4, 1.4), pad_rng.randf_range(-1.4, 1.4), pad_rng.randf_range(-1.4, 1.4))
                spin = spin.limit_length(MAX_SPIN)
                reward_total += coin_values[i]
                bounce_total += 1
                _show_bounce_reward(position, coin_values[i])
                pad_flash = 0.16
            # A coin that missed the visible pad can fall out of the arena. This is
            # recovery only; it never awards money and is not used for beam contact.
            if position.y < FRAME_BOTTOM_Y - 0.30 or absf(position.x) > FRAME_HALF_WIDTH + 0.35:
                position = Vector3(randf_range(-0.18, 0.18), PAD_TOP_Y + ARENA_HEIGHT * randf_range(0.48, 0.72), FRONT_Z)
                velocity = Vector3(randf_range(-0.12, 0.12), -0.08, 0.0)
                spin = Vector3(2.6, 1.7, 2.2)
        coin_positions[i] = position
        coin_velocities[i] = velocity
        coin_spins[i] = spin.lerp(Vector3.ZERO, delta * 0.045)
        coin_visuals[i].position = position
        coin_visuals[i].rotation += spin * delta
    if reward_total > 0.0:
        coins += reward_total
        if auto_merge_unlocked:
            _merge_all_available_groups()
        _refresh_hud()
        _save_progress()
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

func _resolve_frame_beam_collision(position: Vector3, velocity: Vector3) -> Dictionary:
    var x_outer := 0.495 * FRAME_SCALE
    var y_vertical_bottom := -0.365 * FRAME_SCALE
    var y_vertical_top := 0.600 * FRAME_SCALE
    var diagonal_inner_x := 0.245 * FRAME_SCALE
    var diagonal_bottom_y := -0.580 * FRAME_SCALE
    var segments: Array = [
        [Vector2(-x_outer, y_vertical_bottom), Vector2(-x_outer, y_vertical_top)],
        [Vector2(x_outer, y_vertical_bottom), Vector2(x_outer, y_vertical_top)],
        [Vector2(-x_outer, y_vertical_bottom), Vector2(-diagonal_inner_x, diagonal_bottom_y)],
        [Vector2(x_outer, y_vertical_bottom), Vector2(diagonal_inner_x, diagonal_bottom_y)]
    ]
    var p := Vector2(position.x, position.y)
    var v := Vector2(velocity.x, velocity.y)
    var collision_radius := COIN_RADIUS + FRAME_BEAM_HALF_THICKNESS
    for segment in segments:
        var a: Vector2 = segment[0]
        var b: Vector2 = segment[1]
        var ab := b - a
        var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
        var closest := a + ab * t
        var offset := p - closest
        var distance := offset.length()
        if distance < collision_radius:
            var normal := Vector2.ZERO
            if distance > 0.0001:
                normal = offset / distance
            else:
                normal = Vector2(-ab.y, ab.x).normalized()
                if v.dot(normal) > 0.0:
                    normal = -normal
            p = closest + normal * collision_radius
            if v.dot(normal) < 0.0:
                v = v - 2.0 * v.dot(normal) * normal
    position.x = p.x
    position.y = p.y
    velocity.x = v.x
    velocity.y = v.y
    return {"position": position, "velocity": velocity}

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
    # Lowered slightly so the springs meet the upper edge of the bottom crossbeam.
    pad_visual.position = Vector3(0.0, PAD_BOTTOM_Y - PAD_SOURCE_BOTTOM_Y * PAD_SCALE_Y * FRAME_SCALE, FRONT_Z - 0.015)
    add_child(pad_visual)

func _build_coin() -> void:
    # _load_progress() restores the individual tier of every coin. Rebuild the
    # visuals without duplicating that array, then restore each tier by index.
    var restored_values := coin_values.duplicate()
    coin_values.clear()
    for i in range(coin_count):
        _spawn_coin(i)
        if restored_values.size() == coin_count:
            coin_values[i] = maxf(1.0, float(restored_values[i]))

func _spawn_coin(index: int) -> void:
    var visual := COIN_SCENE.instantiate() as Node3D
    visual.name = "MonedaCorona_%d" % index
    visual.scale = Vector3.ONE * COIN_SCALE
    add_child(visual)
    coin_visuals.append(visual)
    var x := randf_range(-0.22, 0.22)
    var y := PAD_TOP_Y + ARENA_HEIGHT * randf_range(0.48, 0.76)
    coin_positions.append(Vector3(x, y, FRONT_Z))
    coin_velocities.append(Vector3(randf_range(-0.12, 0.12), -0.08, 0.0))
    coin_spins.append(Vector3(randf_range(1.4, 3.0), randf_range(1.0, 2.2), randf_range(1.4, 2.8)))
    coin_values.append(coin_value)
    visual.position = coin_positions.back()

func _remove_coin_visual(index: int) -> void:
    if index < 0 or index >= coin_visuals.size():
        return
    coin_visuals[index].queue_free()
    coin_visuals.remove_at(index)
    coin_positions.remove_at(index)
    coin_velocities.remove_at(index)
    coin_spins.remove_at(index)
    coin_values.remove_at(index)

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

    coins_label = _make_label(root, "DINERO  $0  ·  MONEDAS x1", 78.0, 30, 17, Color("#fff1d1"))
    level_label = _make_label(root, "SIGUIENTE MONEDA  $18", 116.0, 28, 15, Color("#ffbd55"))
    world_label = _make_label(root, "MUNDO 1 · TALLER", 148.0, 24, 13, Color("#8ecbff"))

    message_label = _make_label(root, "Cada contacto con el resorte suma monedas", 0.0, 26, 12, Color("#aeb9d2"))
    message_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    message_label.offset_top = -224.0
    message_label.offset_bottom = -198.0

    generate_button = _make_button(root, "＋ GENERAR", -166.0, Color("#f59e35"), 34.0, -((get_viewport().get_visible_rect().size.x * 0.5) + 7.0))
    generate_button.pressed.connect(_generate_coin)
    merge_button = _make_button(root, "FUSIONAR ×10", -166.0, Color("#6f82bd"), get_viewport().get_visible_rect().size.x * 0.5 + 7.0, -34.0)
    merge_button.pressed.connect(_merge_coins)
    upgrade_button = _make_button(root, "MEJORAR PAD", -222.0, Color("#4c9f9a"), 24.0, -((get_viewport().get_visible_rect().size.x / 3.0) + 8.0))
    upgrade_button.pressed.connect(_buy_bounce_upgrade)
    auto_button = _make_button(root, "AUTO FUSIÓN", -222.0, Color("#8b78c8"), get_viewport().get_visible_rect().size.x / 3.0 - 4.0, -(get_viewport().get_visible_rect().size.x / 3.0 - 4.0))
    auto_button.pressed.connect(_unlock_auto_merge)
    world_button = _make_button(root, "MUNDO", -222.0, Color("#5c86bd"), get_viewport().get_visible_rect().size.x * 2.0 / 3.0 + 4.0, -24.0)
    world_button.pressed.connect(_unlock_next_world)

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

func _make_button(parent: Control, value: String, bottom_offset: float, color: Color, left_offset: float = 34.0, right_offset: float = -34.0) -> Button:
    var button := Button.new()
    button.text = value
    button.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    button.offset_left = left_offset
    button.offset_right = right_offset
    button.offset_top = bottom_offset
    button.offset_bottom = bottom_offset + 44.0
    button.add_theme_font_size_override("font_size", 12)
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

func _show_bounce_reward(world_position: Vector3, value: float) -> void:
    var popup := Label3D.new()
    popup.text = "+%.0f" % value
    popup.font_size = 48
    popup.pixel_size = 0.0022
    popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    popup.no_depth_test = true
    popup.outline_size = 8
    popup.modulate = Color("#ffd36a")
    popup.position = world_position + Vector3(COIN_RADIUS * 1.7, 0.08, 0.04)
    add_child(popup)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(popup, "position:y", popup.position.y + 0.24, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(popup, "modulate:a", 0.0, 0.7)
    tween.chain().tween_callback(popup.queue_free)

func _generate_coin() -> void:
    coin_cost = _next_coin_cost()
    if coins < coin_cost:
        message_label.text = "Te faltan $%.0f para generar otra moneda" % (coin_cost - coins)
        return
    coins -= coin_cost
    coin_count += 1
    generation_count += 1
    _spawn_coin(coin_count - 1)
    coin_cost = _next_coin_cost()
    message_label.text = "¡Nueva moneda! Ahora tienes %d monedas de $%.0f" % [coin_count, coin_value]
    _refresh_hud()
    _save_progress()

func _has_merge_group() -> bool:
    var counts: Dictionary = {}
    for value in coin_values:
        var key := str(snappedf(value, 0.001))
        counts[key] = int(counts.get(key, 0)) + 1
        if int(counts[key]) >= 10:
            return true
    return false

func _merge_coins() -> void:
    # Find a real group of ten coins with exactly the same tier. A global
    # counter is not enough once the player owns coins from different fusions.
    var groups: Dictionary = {}
    for value in coin_values:
        var key := str(snappedf(value, 0.001))
        groups[key] = int(groups.get(key, 0)) + 1
    var selected_value := 0.0
    for key in groups.keys():
        if int(groups[key]) >= 10:
            selected_value = float(key)
            break
    if selected_value <= 0.0:
        message_label.text = "Necesitas 10 monedas del mismo valor para fusionar"
        return
    var matching_indices: Array[int] = []
    for i in range(coin_values.size()):
        if is_equal_approx(coin_values[i], selected_value):
            matching_indices.append(i)
            if matching_indices.size() == 10:
                break
    var keep_index := matching_indices[0]
    var merged_value := selected_value * 10.0 + 1.0
    for j in range(matching_indices.size() - 1, 0, -1):
        _remove_coin_visual(matching_indices[j])
        if matching_indices[j] < keep_index:
            keep_index -= 1
    coin_values[keep_index] = merged_value
    coin_count = coin_visuals.size()
    coin_value = maxf(coin_value, merged_value)
    merge_count += 1
    coin_level = maxi(coin_level, merge_count + 1)
    coin_cost = _next_coin_cost()
    message_label.text = "¡Fusión completa! 10 monedas de $%.0f → $%.0f" % [selected_value, merged_value]
    _refresh_hud()
    _save_progress()

func _buy_bounce_upgrade() -> void:
    if coins < bounce_upgrade_cost:
        message_label.text = "Te faltan $%.0f para mejorar el pad" % (bounce_upgrade_cost - coins)
        return
    coins -= bounce_upgrade_cost
    bounce_upgrade_level += 1
    bounce_upgrade_cost = ceilf(bounce_upgrade_cost * 1.62)
    message_label.text = "Pad mejorado · impulso nivel %d" % bounce_upgrade_level
    _refresh_hud()
    _save_progress()

func _unlock_auto_merge() -> void:
    if auto_merge_unlocked:
        message_label.text = "La fusión automática ya está desbloqueada"
        return
    if coins < auto_merge_cost:
        message_label.text = "Te faltan $%.0f para automatizar" % (auto_merge_cost - coins)
        return
    coins -= auto_merge_cost
    auto_merge_unlocked = true
    message_label.text = "¡Fusión automática desbloqueada permanentemente!"
    _merge_all_available_groups()
    _refresh_hud()
    _save_progress()

func _merge_all_available_groups() -> void:
    var safety := 0
    while _has_merge_group() and safety < 100:
        _merge_coins()
        safety += 1

func _unlock_next_world() -> void:
    if world_index >= 2:
        message_label.text = "Has desbloqueado todos los mundos disponibles"
        return
    if coins < world_unlock_cost:
        message_label.text = "Te faltan $%.0f para el siguiente mundo" % (world_unlock_cost - coins)
        return
    coins -= world_unlock_cost
    world_index += 1
    world_unlock_cost = ceilf(world_unlock_cost * 4.0)
    var environment_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
    if environment_node and environment_node.environment:
        environment_node.environment.background_color = [Color("#080a10"), Color("#10102a"), Color("#21120d")][world_index]
    message_label.text = "Nuevo mundo desbloqueado: %s" % ["Cámara gravitatoria", "Núcleo volcánico"][world_index - 1]
    _refresh_hud()
    _save_progress()

func _next_coin_cost() -> float:
    # Each purchase is 38% more expensive; coin tier adds a softer 0.55 power cost.
    return ceilf(generation_base_cost * pow(1.38, float(generation_count)) * pow(maxf(coin_value, 1.0), 0.55))

func _refresh_hud() -> void:
    if not is_instance_valid(coins_label):
        return
    # Keep all parallel coin arrays aligned even after load, merge, or purchase.
    coin_count = coin_visuals.size()
    coins_label.text = "DINERO  $%.0f  ·  MONEDAS x%d" % [coins, coin_count]
    level_label.text = "SIGUIENTE MONEDA  $%.0f" % coin_cost
    world_label.text = "MUNDO %d · %s" % [world_index + 1, ["TALLER", "CÁMARA GRAVITATORIA", "NÚCLEO VOLCÁNICO"][world_index]]
    generate_button.text = "＋ GENERAR"
    generate_button.disabled = coins < coin_cost
    merge_button.text = "FUSIONAR ×10"
    merge_button.disabled = not _has_merge_group()
    upgrade_button.text = "PAD $%.0f" % bounce_upgrade_cost
    upgrade_button.disabled = coins < bounce_upgrade_cost
    auto_button.text = "AUTO ✓" if auto_merge_unlocked else "AUTO $%.0f" % auto_merge_cost
    auto_button.disabled = auto_merge_unlocked or coins < auto_merge_cost
    world_button.text = "MUNDO $%.0f" % world_unlock_cost if world_index < 2 else "MUNDOS ✓"
    world_button.disabled = world_index >= 2 or coins < world_unlock_cost

func _save_progress() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("game", "save_version", SAVE_VERSION)
    cfg.set_value("game", "coins", coins)
    cfg.set_value("game", "pad_level", pad_level)
    cfg.set_value("game", "coin_value", coin_value)
    cfg.set_value("game", "coin_count", coin_count)
    cfg.set_value("game", "coin_values", coin_values)
    cfg.set_value("game", "auto_merge_unlocked", auto_merge_unlocked)
    cfg.set_value("game", "auto_merge_cost", auto_merge_cost)
    cfg.set_value("game", "bounce_upgrade_level", bounce_upgrade_level)
    cfg.set_value("game", "bounce_upgrade_cost", bounce_upgrade_cost)
    cfg.set_value("game", "world_index", world_index)
    cfg.set_value("game", "world_unlock_cost", world_unlock_cost)
    cfg.set_value("game", "generation_count", generation_count)
    cfg.set_value("game", "merge_count", merge_count)
    cfg.set_value("game", "coin_cost", coin_cost)
    cfg.set_value("game", "generation_base_cost", generation_base_cost)
    cfg.save(SAVE_PATH)

func _load_progress() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return
    var loaded_version := int(cfg.get_value("game", "save_version", 0))
    if loaded_version < 2 or loaded_version > SAVE_VERSION:
        return
    coins = float(cfg.get_value("game", "coins", 0.0))
    pad_level = int(cfg.get_value("game", "pad_level", 1))
    coin_value = float(cfg.get_value("game", "coin_value", 1.0))
    coin_count = maxi(1, int(cfg.get_value("game", "coin_count", 1)))
    coin_values.clear()
    var saved_values: Array = cfg.get_value("game", "coin_values", [])
    if saved_values.size() == coin_count:
        for saved_value in saved_values:
            coin_values.append(maxf(1.0, float(saved_value)))
    else:
        for coin_index in range(coin_count):
            coin_values.append(coin_value)
    auto_merge_unlocked = bool(cfg.get_value("game", "auto_merge_unlocked", false))
    auto_merge_cost = float(cfg.get_value("game", "auto_merge_cost", 250.0))
    bounce_upgrade_level = maxi(0, int(cfg.get_value("game", "bounce_upgrade_level", 0)))
    bounce_upgrade_cost = float(cfg.get_value("game", "bounce_upgrade_cost", 75.0))
    world_index = clampi(int(cfg.get_value("game", "world_index", 0)), 0, 2)
    world_unlock_cost = float(cfg.get_value("game", "world_unlock_cost", 500.0))
    generation_count = maxi(0, int(cfg.get_value("game", "generation_count", 0)))
    merge_count = maxi(0, int(cfg.get_value("game", "merge_count", 0)))
    var previous_coin_cost := float(cfg.get_value("game", "coin_cost", 18.0))
    var previous_spring_cost := float(cfg.get_value("game", "upgrade_cost", 18.0))
    generation_base_cost = float(cfg.get_value("game", "generation_base_cost", maxf(18.0, maxf(coins * 0.25, maxf(previous_coin_cost, previous_spring_cost)))))
    coin_cost = _next_coin_cost()
