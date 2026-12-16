extends Node3D
## Bounce Coins v2 — incremental activo.
##
## Núcleo: las monedas rebotan en el pad y pagan su valor multiplicado por el
## pad y el mundo. El jugador participa con el "pulso" (tocar la arena o
## Espacio): recompensa inmediata, impulso a las monedas y combo con ventana
## de tiempo. Diez monedas iguales se fusionan en una que vale x12.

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
const FRONT_Z := 0.19
const MAX_SPIN := 8.0

# --- Balance (v2) -----------------------------------------------------------
const SAVE_PATH := "user://bounce_coins_save.cfg"
const SAVE_VERSION := 5
const MAX_COINS := 40 # Tope de monedas en pantalla: protege el rendimiento.
const COIN_BASE_COST := 10.0 # Primera moneda alcanzable en ~10 s jugando.
const COIN_COST_GROWTH := 1.22 # Antes x1.38: muro demasiado rápido.
const PAD_BASE_COST := 40.0
const PAD_COST_GROWTH := 1.55
const PAD_REWARD_PER_LEVEL := 0.25 # +25 % de recompensa por nivel de pad.
const AUTO_MERGE_COST := 200.0
const MERGE_COUNT := 10
const MERGE_MULTIPLIER := 12.0 # Fusionar 10 -> x12: vale la pena frente a conservarlas.
const WORLD_NAMES := ["TALLER", "CÁMARA GRAVITATORIA", "NÚCLEO VOLCÁNICO"]
const WORLD_MULTIPLIERS := [1.0, 2.0, 4.0]
const WORLD_UNLOCK_COSTS := [0.0, 400.0, 4000.0]
const WORLD_BACKGROUNDS := [Color("#080a10"), Color("#10102a"), Color("#21120d")]
const WORLD_AMBIENTS := [Color("#b9c6e8"), Color("#a8b8ff"), Color("#ffc9a3")]
const WORLD_FILL_LIGHTS := [Color("#6c91ff"), Color("#8f7bff"), Color("#ff8a4c")]
const COMBO_WINDOW := 2.5 # Segundos para encadenar el siguiente pulso.
const COMBO_BONUS_PER_HIT := 0.04 # +4 % por golpe de combo...
const COMBO_MAX_BONUS := 2.0 # ...hasta x3 en total.
const PULSE_MIN_INTERVAL := 0.09 # Evita doble registro toque+ratón y autoclick extremo.
const AVG_BOUNCE_PERIOD := 1.6 # s por rebote aprox.; para ingreso/s y offline.
const OFFLINE_MIN_SECONDS := 120.0
const OFFLINE_MAX_SECONDS := 8.0 * 3600.0
const OFFLINE_RATE := 0.5 # 50 % del ingreso estimado mientras no juegas.
const SAVE_INTERVAL := 5.0 # Guardado con throttle, no en cada rebote.
const MAX_POPUPS := 14
const TIER_TINTS := [
    Color(0, 0, 0, 0),
    Color(0.35, 0.85, 1.0, 0.38),
    Color(0.72, 0.45, 1.0, 0.42),
    Color(1.0, 0.45, 0.25, 0.42),
    Color(1.0, 0.95, 0.75, 0.5),
]

# Cadena de objetivos: siempre hay una siguiente meta visible con recompensa.
const GOALS := [
    {"kind": "pulses", "target": 5.0, "reward": 5.0, "text": "Pulsa la arena 5 veces"},
    {"kind": "bounces", "target": 10.0, "reward": 10.0, "text": "Consigue 10 rebotes"},
    {"kind": "coin_count", "target": 3.0, "reward": 25.0, "text": "Ten 3 monedas en la arena"},
    {"kind": "combo", "target": 15.0, "reward": 40.0, "text": "Alcanza un combo de 15"},
    {"kind": "bounces", "target": 60.0, "reward": 75.0, "text": "Consigue 60 rebotes"},
    {"kind": "pad_level", "target": 2.0, "reward": 100.0, "text": "Mejora el pad al nivel 2"},
    {"kind": "merges", "target": 1.0, "reward": 150.0, "text": "Haz tu primera fusión (10 iguales)"},
    {"kind": "coin_count", "target": 12.0, "reward": 250.0, "text": "Ten 12 monedas en la arena"},
    {"kind": "world", "target": 1.0, "reward": 400.0, "text": "Desbloquea la Cámara gravitatoria"},
    {"kind": "bounces", "target": 300.0, "reward": 600.0, "text": "Consigue 300 rebotes"},
    {"kind": "combo", "target": 40.0, "reward": 800.0, "text": "Alcanza un combo de 40"},
    {"kind": "merges", "target": 5.0, "reward": 1200.0, "text": "Haz 5 fusiones en total"},
    {"kind": "pad_level", "target": 6.0, "reward": 2000.0, "text": "Mejora el pad al nivel 6"},
    {"kind": "world", "target": 2.0, "reward": 3000.0, "text": "Desbloquea el Núcleo volcánico"},
    {"kind": "bounces", "target": 1500.0, "reward": 5000.0, "text": "Consigue 1.500 rebotes"},
]

# --- Estado -----------------------------------------------------------------
var coin_visuals: Array[Node3D] = []
var coin_positions: Array[Vector3] = []
var coin_velocities: Array[Vector3] = []
var coin_spins: Array[Vector3] = []
var coin_values: Array[float] = []
var pad_visual: Node3D
var camera: Camera3D
var environment: Environment
var fill_light: OmniLight3D

var coins := 0.0
var coin_count := 1
var generation_count := 0
var merge_count := 0
var bounce_upgrade_level := 0
var auto_merge_unlocked := false
var world_index := 0

var bounce_total := 0
var total_pulses := 0
var total_earned := 0.0
var combo := 0
var best_combo := 0
var combo_timer := 0.0
var goal_index := 0
var muted := false

var pad_flash := 0.0
var pad_rng := RandomNumberGenerator.new()
var save_clock := 0.0
var save_dirty := false
var hud_clock := 0.0
var last_pulse_msec := -1000
var pending_offline_earnings := 0.0
var pending_offline_seconds := 0.0

# HUD
var coins_label: Label
var income_label: Label
var combo_label: Label
var objective_label: Label
var stats_label: Label
var message_label: Label
var progress_bar: ProgressBar
var generate_button: Button
var merge_button: Button
var upgrade_button: Button
var auto_button: Button
var world_button: Button
var sound_button: Button
var reset_dialog: ConfirmationDialog

# Juice reutilizable (pools con tope, sin crear nodos sin límite)
var popup_pool: Array[Label3D] = []
var popup_index := 0
var particle_pool: Array[CPUParticles3D] = []
var particle_index := 0
var ring_pool: Array[MeshInstance3D] = []
var ring_index := 0
var audio_players: Array[AudioStreamPlayer] = []
var audio_index := 0
var sound_bounce: AudioStreamWAV
var sound_pulse: AudioStreamWAV
var sound_buy: AudioStreamWAV
var sound_goal: AudioStreamWAV


# --- Fórmulas puras (probadas en tests/logic_test.gd) -----------------------
static func format_number(value: float) -> String:
    var sign_text := "-" if value < 0.0 else ""
    var amount := absf(value)
    var units := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx"]
    var unit_index := 0
    while amount >= 1000.0 and unit_index < units.size() - 1:
        amount /= 1000.0
        unit_index += 1
    if unit_index == 0:
        if is_equal_approx(amount, roundf(amount)):
            return sign_text + str(int(roundf(amount)))
        return sign_text + ("%.1f" % amount)
    if amount >= 100.0:
        return sign_text + ("%.0f%s" % [amount, units[unit_index]])
    if amount >= 10.0:
        return sign_text + _trim_decimal("%.1f" % amount) + units[unit_index]
    return sign_text + _trim_decimal("%.2f" % amount) + units[unit_index]


static func _trim_decimal(text: String) -> String:
    if text.contains("."):
        text = text.rstrip("0").rstrip(".")
    return text


static func money(value: float) -> String:
    return "$" + format_number(value)


static func coin_cost_for(generations: int) -> float:
    return ceilf(COIN_BASE_COST * pow(COIN_COST_GROWTH, float(maxi(generations, 0))))


static func pad_cost_for(level: int) -> float:
    return ceilf(PAD_BASE_COST * pow(PAD_COST_GROWTH, float(maxi(level, 0))))


static func pad_multiplier(level: int) -> float:
    return 1.0 + PAD_REWARD_PER_LEVEL * float(maxi(level, 0))


static func world_multiplier(index: int) -> float:
    return WORLD_MULTIPLIERS[clampi(index, 0, WORLD_MULTIPLIERS.size() - 1)]


static func merge_result(value: float) -> float:
    return value * MERGE_MULTIPLIER


static func combo_multiplier(combo_count: int) -> float:
    return 1.0 + minf(float(maxi(combo_count, 0)) * COMBO_BONUS_PER_HIT, COMBO_MAX_BONUS)


static func tier_for_value(value: float) -> int:
    if value < MERGE_MULTIPLIER:
        return 0
    return int(floor(log(value) / log(MERGE_MULTIPLIER)))


static func offline_earnings(income_per_second: float, elapsed_seconds: float) -> float:
    if elapsed_seconds < OFFLINE_MIN_SECONDS or income_per_second <= 0.0:
        return 0.0
    return income_per_second * minf(elapsed_seconds, OFFLINE_MAX_SECONDS) * OFFLINE_RATE


# --- Ciclo de vida ----------------------------------------------------------
func _ready() -> void:
    pad_rng.randomize()
    _load_progress()
    _build_world()
    _build_juice_pools()
    _build_audio()
    _build_hud()
    _build_coins()
    _apply_world_theme()
    _refresh_hud()
    if pending_offline_earnings > 0.0:
        coins += pending_offline_earnings
        total_earned += pending_offline_earnings
        var hours := pending_offline_seconds / 3600.0
        _set_message("Mientras no estabas (%.1f h) tus monedas ganaron %s" % [hours, money(pending_offline_earnings)])
        pending_offline_earnings = 0.0
        _refresh_hud()
        _save_progress()
    elif bounce_total == 0 and total_pulses == 0:
        _set_message("Toca la arena o pulsa Espacio para dar un pulso y encadenar combo")


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
            or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _save_progress()


func _process(delta: float) -> void:
    if combo > 0:
        combo_timer -= delta
        if combo_timer <= 0.0:
            combo = 0
            _refresh_hud()
    save_clock += delta
    if save_dirty and save_clock >= SAVE_INTERVAL:
        save_clock = 0.0
        _save_progress()
    hud_clock += delta
    if hud_clock >= 0.25:
        hud_clock = 0.0
        _check_goals()
        _refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
    # Los botones consumen su propio clic (gui_input), así que aquí solo llegan
    # toques sobre la arena: el pulso nunca se activa al comprar.
    if event is InputEventMouseButton:
        var mouse := event as InputEventMouseButton
        if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
            _trigger_pulse(mouse.position)
    elif event is InputEventScreenTouch:
        var touch := event as InputEventScreenTouch
        if touch.pressed:
            _trigger_pulse(touch.position)
    elif event is InputEventKey:
        var key := event as InputEventKey
        if key.pressed and not key.echo and key.keycode == KEY_SPACE:
            _trigger_pulse(get_viewport().get_visible_rect().size * 0.5)
            get_viewport().set_input_as_handled()


# --- Física (núcleo original, con recompensas multiplicadas) ----------------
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
                # El pad/mundo ya no alargan el periodo de forma apreciable: su
                # efecto real es el multiplicador de recompensa (ver abajo). La
                # altura solo sube un poco como efecto visual, con tope.
                var height_boost := minf(1.0 + float(bounce_upgrade_level) * 0.015 + float(world_index) * 0.03, 1.12)
                var height_ratio := pad_rng.randf_range(MIN_BOUNCE_HEIGHT, MAX_BOUNCE_HEIGHT) * height_boost
                velocity.y = sqrt(2.0 * GRAVITY * ARENA_HEIGHT * height_ratio)
                velocity.x = clampf(velocity.x + pad_rng.randf_range(-0.10, 0.10), -0.34, 0.34)
                velocity.z = 0.0
                spin += Vector3(pad_rng.randf_range(-1.4, 1.4), pad_rng.randf_range(-1.4, 1.4), pad_rng.randf_range(-1.4, 1.4))
                spin = spin.limit_length(MAX_SPIN)
                var reward := coin_values[i] * _reward_multiplier()
                reward_total += reward
                bounce_total += 1
                _show_popup(position, "+" + money(reward), Color("#ffd36a"))
                _burst(position + Vector3(0.0, -COIN_RADIUS, 0.02), Color("#ffbd55"))
                _play_sound(sound_bounce, randf_range(0.92, 1.12))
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
        total_earned += reward_total
        if auto_merge_unlocked:
            _merge_all_available_groups()
        _mark_dirty() # Guardado con throttle en _process, no en cada rebote.
        _refresh_hud()
    if pad_flash > 0.0:
        pad_flash = maxf(0.0, pad_flash - delta)
        var pulse := 1.0 + sin((0.16 - pad_flash) / 0.16 * PI) * 0.035
        pad_visual.scale = Vector3(PAD_SCALE_X * FRAME_SCALE, PAD_SCALE_Y * FRAME_SCALE * pulse, PAD_SCALE_Z * FRAME_SCALE)
    else:
        pad_visual.scale = Vector3(PAD_SCALE_X * FRAME_SCALE, PAD_SCALE_Y * FRAME_SCALE, PAD_SCALE_Z * FRAME_SCALE)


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


# --- Economía ---------------------------------------------------------------
func _reward_multiplier() -> float:
    return pad_multiplier(bounce_upgrade_level) * world_multiplier(world_index)


func _total_coin_value() -> float:
    var total := 0.0
    for value in coin_values:
        total += value
    return total


func _estimated_income_per_second() -> float:
    return _total_coin_value() * _reward_multiplier() / AVG_BOUNCE_PERIOD


func _trigger_pulse(screen_position: Vector2) -> void:
    var now := Time.get_ticks_msec()
    if now - last_pulse_msec < int(PULSE_MIN_INTERVAL * 1000.0):
        return
    last_pulse_msec = now
    combo = combo + 1 if combo_timer > 0.0 else 1
    combo_timer = COMBO_WINDOW
    best_combo = maxi(best_combo, combo)
    total_pulses += 1
    # La base del pulso crece con la raíz del valor total: útil al principio y
    # sin romper la economía al final.
    var pulse_base := maxf(1.0, sqrt(_total_coin_value()))
    var reward := pulse_base * _reward_multiplier() * combo_multiplier(combo)
    coins += reward
    total_earned += reward
    # Impulso visual: todas las monedas reciben un empujón hacia arriba.
    for i in range(coin_visuals.size()):
        var velocity := coin_velocities[i]
        velocity.y = maxf(velocity.y, randf_range(0.55, 0.95))
        velocity.x = clampf(velocity.x + randf_range(-0.08, 0.08), -0.38, 0.38)
        coin_velocities[i] = velocity
        coin_spins[i] = (coin_spins[i] + Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))).limit_length(MAX_SPIN)
    pad_flash = 0.16
    var world_position := _screen_to_arena(screen_position)
    _show_popup(world_position, "+" + money(reward), Color("#8ecbff"))
    _show_ring(world_position)
    _play_sound(sound_pulse, 1.0 + minf(float(combo), 50.0) * 0.008)
    _mark_dirty()
    _check_goals()
    _refresh_hud()


func _screen_to_arena(screen_position: Vector2) -> Vector3:
    if camera == null:
        return Vector3(0.0, 0.1, FRONT_Z + 0.05)
    var point := camera.project_position(screen_position, camera.position.z - FRONT_Z)
    point.x = clampf(point.x, -FRAME_HALF_WIDTH, FRAME_HALF_WIDTH)
    point.y = clampf(point.y, FRAME_BOTTOM_Y, FRAME_TOP_Y)
    point.z = FRONT_Z + 0.05
    return point


func _generate_coin() -> void:
    if coin_visuals.size() >= MAX_COINS:
        _set_message("Arena llena (%d/%d): fusiona 10 monedas iguales para liberar espacio" % [MAX_COINS, MAX_COINS])
        return
    var cost := coin_cost_for(generation_count)
    if coins < cost:
        _set_message("Te faltan %s para generar otra moneda" % money(cost - coins))
        return
    coins -= cost
    generation_count += 1
    # Las monedas nuevas siempre nacen en tier base ($1): la fusión es la única
    # vía a valores altos y la economía se mantiene sana.
    _spawn_coin(coin_visuals.size(), 1.0)
    _set_message("¡Nueva moneda de $1! Ahora tienes %d en la arena" % coin_visuals.size())
    _play_sound(sound_buy, 1.0)
    _check_goals()
    _refresh_hud()
    _save_progress()


func _has_merge_group() -> bool:
    return _find_merge_value() > 0.0


func _find_merge_value() -> float:
    # Grupo de 10 iguales de menor valor: predecible y libera la arena antes.
    var counts: Dictionary = {}
    for value in coin_values:
        var key := snappedf(value, 0.001)
        counts[key] = int(counts.get(key, 0)) + 1
    var best := 0.0
    for key in counts.keys():
        if int(counts[key]) >= MERGE_COUNT and (best == 0.0 or float(key) < best):
            best = float(key)
    return best


func _merge_coins(quiet: bool = false) -> bool:
    var selected_value := _find_merge_value()
    if selected_value <= 0.0:
        if not quiet:
            _set_message("Necesitas 10 monedas del mismo valor para fusionar")
        return false
    var matching_indices: Array[int] = []
    for i in range(coin_values.size()):
        if is_equal_approx(coin_values[i], selected_value):
            matching_indices.append(i)
            if matching_indices.size() == MERGE_COUNT:
                break
    var keep_index := matching_indices[0]
    var merged_value := merge_result(selected_value)
    for j in range(matching_indices.size() - 1, 0, -1):
        _remove_coin_visual(matching_indices[j])
        if matching_indices[j] < keep_index:
            keep_index -= 1
    coin_values[keep_index] = merged_value
    _apply_coin_tier_visual(keep_index)
    merge_count += 1
    _show_popup(coin_positions[keep_index], "¡FUSIÓN %s!" % money(merged_value), Color("#c9a7ff"))
    _burst(coin_positions[keep_index], Color("#c9a7ff"))
    if not quiet:
        _set_message("¡Fusión! 10 monedas de %s → una de %s (x%d)" % [money(selected_value), money(merged_value), int(MERGE_MULTIPLIER)])
        _play_sound(sound_buy, 1.25)
    _check_goals()
    _refresh_hud()
    _save_progress()
    return true


func _merge_all_available_groups() -> void:
    var safety := 0
    while _has_merge_group() and safety < 100:
        if not _merge_coins(true):
            break
        safety += 1


func _buy_bounce_upgrade() -> void:
    var cost := pad_cost_for(bounce_upgrade_level)
    if coins < cost:
        _set_message("Te faltan %s para mejorar el pad" % money(cost - coins))
        return
    coins -= cost
    bounce_upgrade_level += 1
    _set_message("Pad nivel %d: recompensas x%.2f (+%d %% por nivel)" % [bounce_upgrade_level, pad_multiplier(bounce_upgrade_level), int(PAD_REWARD_PER_LEVEL * 100.0)])
    _play_sound(sound_buy, 1.1)
    _check_goals()
    _refresh_hud()
    _save_progress()


func _unlock_auto_merge() -> void:
    if auto_merge_unlocked:
        _set_message("La fusión automática ya está desbloqueada")
        return
    if coins < AUTO_MERGE_COST:
        _set_message("Te faltan %s para automatizar la fusión" % money(AUTO_MERGE_COST - coins))
        return
    coins -= AUTO_MERGE_COST
    auto_merge_unlocked = true
    _set_message("¡Fusión automática desbloqueada permanentemente!")
    _play_sound(sound_buy, 1.2)
    _merge_all_available_groups()
    _refresh_hud()
    _save_progress()


func _unlock_next_world() -> void:
    if world_index >= WORLD_NAMES.size() - 1:
        _set_message("Has desbloqueado todos los mundos disponibles")
        return
    var cost: float = WORLD_UNLOCK_COSTS[world_index + 1]
    if coins < cost:
        _set_message("Te faltan %s para el siguiente mundo" % money(cost - coins))
        return
    coins -= cost
    world_index += 1
    _apply_world_theme()
    _set_message("Nuevo mundo: %s · ingresos x%d" % [WORLD_NAMES[world_index], int(world_multiplier(world_index))])
    _play_sound(sound_goal, 1.0)
    _check_goals()
    _refresh_hud()
    _save_progress()


func _apply_world_theme() -> void:
    if environment != null:
        environment.background_color = WORLD_BACKGROUNDS[world_index]
        environment.ambient_light_color = WORLD_AMBIENTS[world_index]
    if fill_light != null:
        fill_light.light_color = WORLD_FILL_LIGHTS[world_index]


# --- Objetivos --------------------------------------------------------------
func _goal_progress(kind: String) -> float:
    match kind:
        "pulses":
            return float(total_pulses)
        "bounces":
            return float(bounce_total)
        "coin_count":
            return float(coin_visuals.size())
        "combo":
            return float(best_combo)
        "pad_level":
            return float(bounce_upgrade_level)
        "merges":
            return float(merge_count)
        "world":
            return float(world_index)
    return 0.0


func _check_goals() -> void:
    var completed_any := false
    while goal_index < GOALS.size():
        var goal: Dictionary = GOALS[goal_index]
        if _goal_progress(String(goal["kind"])) < float(goal["target"]):
            break
        goal_index += 1
        completed_any = true
        var reward := float(goal["reward"])
        coins += reward
        total_earned += reward
        _set_message("Objetivo cumplido: %s · +%s" % [String(goal["text"]), money(reward)])
        _play_sound(sound_goal, 1.0)
    if completed_any:
        _mark_dirty()
        _refresh_hud()


# --- Construcción de la escena ----------------------------------------------
func _build_world() -> void:
    var environment_node := WorldEnvironment.new()
    environment_node.name = "WorldEnvironment"
    environment = Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = WORLD_BACKGROUNDS[world_index]
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = WORLD_AMBIENTS[world_index]
    environment.ambient_light_energy = 0.82
    environment_node.environment = environment
    add_child(environment_node)

    camera = Camera3D.new()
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

    fill_light = OmniLight3D.new()
    fill_light.position = Vector3(-1.1, 0.65, 1.8)
    fill_light.light_color = WORLD_FILL_LIGHTS[world_index]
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


func _build_coins() -> void:
    # _load_progress() ya restauró el valor de cada moneda en coin_values.
    var restored_values := coin_values.duplicate()
    coin_values.clear()
    for i in range(restored_values.size()):
        _spawn_coin(i, maxf(1.0, float(restored_values[i])))


func _spawn_coin(index: int, value: float) -> void:
    var visual := COIN_SCENE.instantiate() as Node3D
    visual.name = "MonedaCorona_%d" % index
    add_child(visual)
    coin_visuals.append(visual)
    var x := randf_range(-0.22, 0.22)
    var y := PAD_TOP_Y + ARENA_HEIGHT * randf_range(0.48, 0.76)
    coin_positions.append(Vector3(x, y, FRONT_Z))
    coin_velocities.append(Vector3(randf_range(-0.12, 0.12), -0.08, 0.0))
    coin_spins.append(Vector3(randf_range(1.4, 3.0), randf_range(1.0, 2.2), randf_range(1.4, 2.8)))
    coin_values.append(value)
    visual.position = coin_positions.back()
    _apply_coin_tier_visual(coin_visuals.size() - 1)


func _apply_coin_tier_visual(index: int) -> void:
    # Cada tier se distingue por escala y tinte: se lee el valor de un vistazo.
    var tier := tier_for_value(coin_values[index])
    var scale_factor := 1.0 + minf(float(tier) * 0.14, 0.56)
    coin_visuals[index].scale = Vector3.ONE * COIN_SCALE * scale_factor
    var tint: Color = TIER_TINTS[mini(tier, TIER_TINTS.size() - 1)]
    for node in coin_visuals[index].find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if tier == 0:
            mesh_instance.material_overlay = null
        else:
            var overlay := StandardMaterial3D.new()
            overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            overlay.albedo_color = tint
            mesh_instance.material_overlay = overlay


func _remove_coin_visual(index: int) -> void:
    if index < 0 or index >= coin_visuals.size():
        return
    coin_visuals[index].queue_free()
    coin_visuals.remove_at(index)
    coin_positions.remove_at(index)
    coin_velocities.remove_at(index)
    coin_spins.remove_at(index)
    coin_values.remove_at(index)


# --- Juice: popups, partículas, anillos y sonido sintetizado -----------------
func _build_juice_pools() -> void:
    for i in range(MAX_POPUPS):
        var popup := Label3D.new()
        popup.font_size = 48
        popup.pixel_size = 0.0022
        popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        popup.no_depth_test = true
        popup.outline_size = 8
        popup.visible = false
        add_child(popup)
        popup_pool.append(popup)
    for i in range(3):
        var particles := CPUParticles3D.new()
        particles.amount = 22
        particles.lifetime = 0.55
        particles.one_shot = true
        particles.explosiveness = 0.9
        particles.direction = Vector3(0.0, 1.0, 0.0)
        particles.spread = 55.0
        particles.gravity = Vector3(0.0, -1.6, 0.0)
        particles.initial_velocity_min = 0.45
        particles.initial_velocity_max = 0.95
        particles.scale_amount_min = 0.008
        particles.scale_amount_max = 0.02
        particles.emitting = false
        add_child(particles)
        particle_pool.append(particles)
    for i in range(4):
        var ring := MeshInstance3D.new()
        var torus := TorusMesh.new()
        torus.inner_radius = 0.085
        torus.outer_radius = 0.1
        ring.mesh = torus
        var material := StandardMaterial3D.new()
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        material.albedo_color = Color(0.55, 0.8, 1.0, 0.85)
        ring.material_override = material
        ring.visible = false
        add_child(ring)
        ring_pool.append(ring)


func _show_popup(world_position: Vector3, text: String, color: Color) -> void:
    if popup_pool.is_empty():
        return
    var popup := popup_pool[popup_index]
    popup_index = (popup_index + 1) % popup_pool.size()
    popup.text = text
    popup.modulate = color
    popup.position = world_position + Vector3(COIN_RADIUS * 1.7, 0.08, 0.04)
    popup.visible = true
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(popup, "position:y", popup.position.y + 0.24, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(popup, "modulate:a", 0.0, 0.7)
    tween.chain().tween_callback(popup.hide)


func _burst(world_position: Vector3, color: Color) -> void:
    if particle_pool.is_empty():
        return
    var particles := particle_pool[particle_index]
    particle_index = (particle_index + 1) % particle_pool.size()
    particles.position = world_position
    particles.color = color
    particles.restart()


func _show_ring(world_position: Vector3) -> void:
    if ring_pool.is_empty():
        return
    var ring := ring_pool[ring_index]
    ring_index = (ring_index + 1) % ring_pool.size()
    ring.position = world_position
    ring.scale = Vector3.ONE * 0.6
    ring.visible = true
    var material := ring.material_override as StandardMaterial3D
    material.albedo_color.a = 0.85
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(ring, "scale", Vector3.ONE * 2.6, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(material, "albedo_color:a", 0.0, 0.4)
    tween.chain().tween_callback(ring.hide)


func _make_tone(frequency: float, duration: float, volume: float) -> AudioStreamWAV:
    # Tono senoidal sintetizado con envolvente: sonido sin assets externos.
    var mix_rate := 22050
    var frames := int(duration * float(mix_rate))
    var data := PackedByteArray()
    data.resize(frames * 2)
    for i in range(frames):
        var t := float(i) / float(mix_rate)
        var envelope := 1.0 - float(i) / float(frames)
        var sample := sin(TAU * frequency * t) * envelope * envelope * volume
        data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = mix_rate
    stream.stereo = false
    stream.data = data
    return stream


func _build_audio() -> void:
    sound_bounce = _make_tone(660.0, 0.09, 0.35)
    sound_pulse = _make_tone(880.0, 0.11, 0.4)
    sound_buy = _make_tone(540.0, 0.16, 0.45)
    sound_goal = _make_tone(990.0, 0.22, 0.45)
    for i in range(4):
        var player := AudioStreamPlayer.new()
        add_child(player)
        audio_players.append(player)


func _play_sound(stream: AudioStreamWAV, pitch: float) -> void:
    if muted or stream == null or audio_players.is_empty():
        return
    var player := audio_players[audio_index]
    audio_index = (audio_index + 1) % audio_players.size()
    player.stream = stream
    player.pitch_scale = pitch
    player.play()


# --- HUD responsivo con contenedores -----------------------------------------
func _build_hud() -> void:
    var hud := CanvasLayer.new()
    add_child(hud)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 20)
    margin.add_theme_constant_override("margin_right", 20)
    margin.add_theme_constant_override("margin_top", 18)
    margin.add_theme_constant_override("margin_bottom", 18)
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud.add_child(margin)

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 10)
    layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
    margin.add_child(layout)

    # Panel superior: dinero, ingreso, combo, objetivo y estadísticas.
    var panel := PanelContainer.new()
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.05, 0.06, 0.10, 0.82)
    panel_style.corner_radius_top_left = 16
    panel_style.corner_radius_top_right = 16
    panel_style.corner_radius_bottom_left = 16
    panel_style.corner_radius_bottom_right = 16
    panel_style.content_margin_left = 18
    panel_style.content_margin_right = 18
    panel_style.content_margin_top = 12
    panel_style.content_margin_bottom = 12
    panel.add_theme_stylebox_override("panel", panel_style)
    layout.add_child(panel)

    var top := VBoxContainer.new()
    top.add_theme_constant_override("separation", 3)
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_child(top)

    var title := _make_label("BOUNCE COINS", 27, Color("#ffbd55"))
    top.add_child(title)
    coins_label = _make_label("DINERO  $0  ·  MONEDAS x1", 24, Color("#fff1d1"))
    top.add_child(coins_label)
    income_label = _make_label("", 15, Color("#8ecbff"))
    top.add_child(income_label)
    combo_label = _make_label("", 17, Color("#ffd36a"))
    top.add_child(combo_label)
    objective_label = _make_label("", 15, Color("#b8f0c8"))
    objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    top.add_child(objective_label)

    progress_bar = ProgressBar.new()
    progress_bar.min_value = 0.0
    progress_bar.max_value = 1.0
    progress_bar.value = 0.0
    progress_bar.show_percentage = false
    progress_bar.custom_minimum_size = Vector2(0, 12)
    progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var bar_bg := StyleBoxFlat.new()
    bar_bg.bg_color = Color(1, 1, 1, 0.14)
    bar_bg.corner_radius_top_left = 6
    bar_bg.corner_radius_top_right = 6
    bar_bg.corner_radius_bottom_left = 6
    bar_bg.corner_radius_bottom_right = 6
    var bar_fill := StyleBoxFlat.new()
    bar_fill.bg_color = Color("#f59e35")
    bar_fill.corner_radius_top_left = 6
    bar_fill.corner_radius_top_right = 6
    bar_fill.corner_radius_bottom_left = 6
    bar_fill.corner_radius_bottom_right = 6
    progress_bar.add_theme_stylebox_override("background", bar_bg)
    progress_bar.add_theme_stylebox_override("fill", bar_fill)
    top.add_child(progress_bar)

    stats_label = _make_label("", 13, Color("#aeb9d2"))
    stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    top.add_child(stats_label)

    # Espaciador: la arena queda libre y recibe los toques del pulso.
    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layout.add_child(spacer)

    message_label = _make_label("Cada rebote en el resorte suma dinero. Toca la arena para pulsar.", 14, Color("#d7deef"))
    message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    message_label.custom_minimum_size = Vector2(0, 40)
    layout.add_child(message_label)

    var upgrades_row := HBoxContainer.new()
    upgrades_row.add_theme_constant_override("separation", 10)
    upgrades_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layout.add_child(upgrades_row)
    upgrade_button = _make_button(Color("#4c9f9a"))
    upgrade_button.pressed.connect(_buy_bounce_upgrade)
    upgrades_row.add_child(upgrade_button)
    auto_button = _make_button(Color("#8b78c8"))
    auto_button.pressed.connect(_unlock_auto_merge)
    upgrades_row.add_child(auto_button)
    world_button = _make_button(Color("#5c86bd"))
    world_button.pressed.connect(_unlock_next_world)
    upgrades_row.add_child(world_button)

    var main_row := HBoxContainer.new()
    main_row.add_theme_constant_override("separation", 10)
    main_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layout.add_child(main_row)
    generate_button = _make_button(Color("#f59e35"), 68)
    generate_button.pressed.connect(_generate_coin)
    main_row.add_child(generate_button)
    merge_button = _make_button(Color("#6f82bd"), 68)
    merge_button.pressed.connect(func() -> void: _merge_coins())
    main_row.add_child(merge_button)

    var options_row := HBoxContainer.new()
    options_row.add_theme_constant_override("separation", 10)
    options_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layout.add_child(options_row)
    sound_button = _make_button(Color("#3a4358"), 44)
    sound_button.pressed.connect(_toggle_sound)
    options_row.add_child(sound_button)
    var reset_button := _make_button(Color("#3a4358"), 44)
    reset_button.text = "REINICIAR PARTIDA"
    reset_button.pressed.connect(func() -> void: reset_dialog.popup_centered())
    options_row.add_child(reset_button)

    reset_dialog = ConfirmationDialog.new()
    reset_dialog.title = "Reiniciar partida"
    reset_dialog.dialog_text = "Se borrará todo tu progreso (dinero, monedas, mejoras y mundos). ¿Seguro?"
    reset_dialog.ok_button_text = "Sí, reiniciar"
    reset_dialog.cancel_button_text = "Cancelar"
    reset_dialog.confirmed.connect(_reset_game)
    hud.add_child(reset_dialog)


func _make_label(text: String, size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return label


func _make_button(color: Color, min_height: int = 60) -> Button:
    var button := Button.new()
    button.custom_minimum_size = Vector2(0, min_height)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 15)
    button.add_theme_color_override("font_color", Color("#10131b"))
    button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.corner_radius_top_left = 14
    style.corner_radius_top_right = 14
    style.corner_radius_bottom_left = 14
    style.corner_radius_bottom_right = 14
    style.content_margin_top = 8
    style.content_margin_bottom = 8
    button.add_theme_stylebox_override("normal", style)
    var hover_style := style.duplicate() as StyleBoxFlat
    hover_style.bg_color = color.lightened(0.1)
    button.add_theme_stylebox_override("hover", hover_style)
    var pressed_style := style.duplicate() as StyleBoxFlat
    pressed_style.bg_color = color.darkened(0.18)
    button.add_theme_stylebox_override("pressed", pressed_style)
    var disabled_style := style.duplicate() as StyleBoxFlat
    disabled_style.bg_color = Color(0.16, 0.18, 0.24, 0.9)
    button.add_theme_stylebox_override("disabled", disabled_style)
    return button


func _set_message(text: String) -> void:
    if is_instance_valid(message_label):
        message_label.text = text


func _refresh_hud() -> void:
    if not is_instance_valid(coins_label):
        return
    coin_count = coin_visuals.size()
    var next_cost := coin_cost_for(generation_count)
    coins_label.text = "DINERO  %s  ·  MONEDAS x%d/%d" % [money(coins), coin_count, MAX_COINS]
    income_label.text = "Ingreso ≈ %s/s · Mundo %d %s (x%d) · Pad x%.2f" % [
        money(_estimated_income_per_second()), world_index + 1, WORLD_NAMES[world_index],
        int(world_multiplier(world_index)), pad_multiplier(bounce_upgrade_level)]
    if combo >= 2:
        combo_label.text = "¡COMBO x%d!  Pulso x%.2f  (%.1f s)" % [combo, combo_multiplier(combo), maxf(combo_timer, 0.0)]
        combo_label.visible = true
    else:
        combo_label.visible = false
    if goal_index < GOALS.size():
        var goal: Dictionary = GOALS[goal_index]
        objective_label.text = "Objetivo: %s (%s/%s) · Recompensa %s" % [
            String(goal["text"]), format_number(_goal_progress(String(goal["kind"]))),
            format_number(float(goal["target"])), money(float(goal["reward"]))]
    else:
        objective_label.text = "Objetivos completados. ¡A por la siguiente fusión!"
    progress_bar.value = clampf(coins / next_cost, 0.0, 1.0)
    stats_label.text = "Rebotes %s · Ganado %s · Mejor combo x%d · Fusiones %d · Pulsos %s" % [
        format_number(float(bounce_total)), money(total_earned), best_combo, merge_count,
        format_number(float(total_pulses))]

    if coin_count >= MAX_COINS:
        generate_button.text = "GENERAR\nArena llena: fusiona"
        generate_button.disabled = true
    else:
        generate_button.text = "＋ GENERAR MONEDA\n%s · nace en $1" % money(next_cost)
        generate_button.disabled = coins < next_cost
    var merge_value := _find_merge_value()
    if merge_value > 0.0:
        merge_button.text = "FUSIONAR 10 × %s\n→ una de %s" % [money(merge_value), money(merge_result(merge_value))]
        merge_button.disabled = false
    else:
        merge_button.text = "FUSIONAR ×10\nNecesitas 10 iguales"
        merge_button.disabled = true
    upgrade_button.text = "PAD Nv.%d\n%s · +25 %% recompensa" % [bounce_upgrade_level, money(pad_cost_for(bounce_upgrade_level))]
    upgrade_button.disabled = coins < pad_cost_for(bounce_upgrade_level)
    if auto_merge_unlocked:
        auto_button.text = "AUTO-FUSIÓN ✓\nActivada"
        auto_button.disabled = true
    else:
        auto_button.text = "AUTO-FUSIÓN\n%s · permanente" % money(AUTO_MERGE_COST)
        auto_button.disabled = coins < AUTO_MERGE_COST
    if world_index >= WORLD_NAMES.size() - 1:
        world_button.text = "MUNDOS ✓\nTodos desbloqueados"
        world_button.disabled = true
    else:
        world_button.text = "MUNDO %d\n%s · ingresos x%d" % [world_index + 2, money(WORLD_UNLOCK_COSTS[world_index + 1]), int(world_multiplier(world_index + 1))]
        world_button.disabled = coins < WORLD_UNLOCK_COSTS[world_index + 1]
    sound_button.text = "SONIDO: NO" if muted else "SONIDO: SÍ"


func _toggle_sound() -> void:
    muted = not muted
    _refresh_hud()
    _save_progress()
    if not muted:
        _play_sound(sound_pulse, 1.0)


func _reset_game() -> void:
    for visual in coin_visuals:
        visual.queue_free()
    coin_visuals.clear()
    coin_positions.clear()
    coin_velocities.clear()
    coin_spins.clear()
    coin_values.clear()
    coins = 0.0
    generation_count = 0
    merge_count = 0
    bounce_upgrade_level = 0
    auto_merge_unlocked = false
    world_index = 0
    bounce_total = 0
    total_pulses = 0
    total_earned = 0.0
    combo = 0
    best_combo = 0
    combo_timer = 0.0
    goal_index = 0
    pending_offline_earnings = 0.0
    _spawn_coin(0, 1.0)
    _apply_world_theme()
    _set_message("Partida nueva. Toca la arena o pulsa Espacio para dar un pulso.")
    _refresh_hud()
    _save_progress()


# --- Guardado v5 con migración desde v2-v4 -----------------------------------
func _mark_dirty() -> void:
    save_dirty = true


func _save_progress() -> void:
    save_dirty = false
    save_clock = 0.0
    var cfg := ConfigFile.new()
    cfg.set_value("game", "save_version", SAVE_VERSION)
    cfg.set_value("game", "coins", coins)
    cfg.set_value("game", "coin_count", coin_visuals.size() if not coin_visuals.is_empty() else coin_values.size())
    cfg.set_value("game", "coin_values", coin_values)
    cfg.set_value("game", "generation_count", generation_count)
    cfg.set_value("game", "merge_count", merge_count)
    cfg.set_value("game", "bounce_upgrade_level", bounce_upgrade_level)
    cfg.set_value("game", "auto_merge_unlocked", auto_merge_unlocked)
    cfg.set_value("game", "world_index", world_index)
    cfg.set_value("game", "bounce_total", bounce_total)
    cfg.set_value("game", "total_pulses", total_pulses)
    cfg.set_value("game", "total_earned", total_earned)
    cfg.set_value("game", "best_combo", best_combo)
    cfg.set_value("game", "goal_index", goal_index)
    cfg.set_value("game", "muted", muted)
    cfg.set_value("game", "saved_at_unix", Time.get_unix_time_from_system())
    cfg.save(SAVE_PATH)


func _load_progress() -> void:
    coin_values = [1.0]
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return
    var loaded_version := int(cfg.get_value("game", "save_version", 0))
    if loaded_version < 2 or loaded_version > SAVE_VERSION:
        return
    # Migración: se conservan dinero, monedas con su valor, mejoras y mundo.
    # Los costos se recalculan con las fórmulas v2 (más suaves), así que nadie
    # pierde progreso: como mucho, la siguiente compra sale más barata.
    coins = maxf(0.0, float(cfg.get_value("game", "coins", 0.0)))
    coin_count = clampi(int(cfg.get_value("game", "coin_count", 1)), 1, MAX_COINS)
    var saved_values: Array = cfg.get_value("game", "coin_values", [])
    coin_values.clear()
    if saved_values.size() >= coin_count:
        for i in range(coin_count):
            coin_values.append(maxf(1.0, float(saved_values[i])))
    else:
        var legacy_value := maxf(1.0, float(cfg.get_value("game", "coin_value", 1.0)))
        for i in range(coin_count):
            coin_values.append(legacy_value)
    generation_count = maxi(0, int(cfg.get_value("game", "generation_count", coin_count - 1)))
    merge_count = maxi(0, int(cfg.get_value("game", "merge_count", 0)))
    bounce_upgrade_level = maxi(0, int(cfg.get_value("game", "bounce_upgrade_level", 0)))
    auto_merge_unlocked = bool(cfg.get_value("game", "auto_merge_unlocked", false))
    world_index = clampi(int(cfg.get_value("game", "world_index", 0)), 0, WORLD_NAMES.size() - 1)
    bounce_total = maxi(0, int(cfg.get_value("game", "bounce_total", 0)))
    total_pulses = maxi(0, int(cfg.get_value("game", "total_pulses", 0)))
    total_earned = maxf(0.0, float(cfg.get_value("game", "total_earned", 0.0)))
    best_combo = maxi(0, int(cfg.get_value("game", "best_combo", 0)))
    goal_index = clampi(int(cfg.get_value("game", "goal_index", 0)), 0, GOALS.size())
    muted = bool(cfg.get_value("game", "muted", false))
    # Ganancias offline solo desde guardados v5 (los antiguos no traen fecha).
    var saved_at := float(cfg.get_value("game", "saved_at_unix", 0.0))
    if saved_at > 0.0:
        var elapsed := Time.get_unix_time_from_system() - saved_at
        pending_offline_seconds = minf(maxf(elapsed, 0.0), OFFLINE_MAX_SECONDS)
        pending_offline_earnings = offline_earnings(_estimated_income_per_second(), elapsed)
