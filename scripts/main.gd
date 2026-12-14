extends Node2D

const COIN_SCRIPT = preload("res://scripts/coin.gd")
const MAX_VISIBLE_COINS := 18
const MERGE_REQUIREMENT := 10
const MERGE_VALUE_MULTIPLIER := 12.0
const ARENA_CENTER := Vector2(360, 515)
const ARENA_RADIUS := 270.0

var money: float = 0.0
var next_price: float = 10.0
var inventory: Dictionary = {1: 1}
var auto_merge: Dictionary = {}
var coins: Array[Node] = []
var tier_values: Dictionary = {1: 1.0}
var flash: float = 0.0
var ambient_time: float = 0.0
var bounce_count: int = 0

var money_label: Label
var owned_label: Label
var value_label: Label
var price_label: Label
var buy_button: Button
var merge_button: Button
var merge_hint: Label
var bounce_label: Label
var ui_panel: PanelContainer

func _ready() -> void:
    randomize()
    _build_ui()
    _refresh_coins()
    _refresh_ui()

func _process(delta: float) -> void:
    ambient_time += delta
    flash = maxf(0.0, flash - delta * 1.5)
    queue_redraw()

func _draw() -> void:
    var bg := Color(0.025, 0.035, 0.060)
    draw_rect(Rect2(Vector2.ZERO, Vector2(720, 1280)), bg)
    # Subtle vertical ambient glow.
    for i in range(8):
        var alpha := 0.025 - float(i) * 0.002
        draw_circle(Vector2(360, 420), 170.0 + float(i) * 42.0, Color(0.16, 0.31, 0.43, alpha))
    # Fine floor grid, fading toward the horizon.
    for i in range(13):
        var y := 680.0 + float(i) * float(i) * 3.0
        draw_line(Vector2(20, y), Vector2(700, y), Color(0.35, 0.48, 0.60, 0.055), 1.0)
    for i in range(17):
        var x := float(i) * 45.0
        draw_line(Vector2(360, 675), Vector2(x, 900), Color(0.35, 0.48, 0.60, 0.045), 1.0)

    # Floating arena: layered elliptical platform gives a 2.5D perspective.
    draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, 0.42))
    draw_circle(Vector2(360, 1280), 292.0, Color(0.0, 0.0, 0.0, 0.35))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    draw_colored_polygon(PackedVector2Array([
        Vector2(68, 560), Vector2(652, 560), Vector2(652, 710), Vector2(68, 710)
    ]), Color(0.055, 0.075, 0.105))
    draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, 0.42))
    draw_circle(Vector2(360, 1650), 292.0, Color(0.035, 0.055, 0.085))
    draw_circle(Vector2(360, 1614), 286.0, Color(0.16, 0.23, 0.31))
    draw_circle(Vector2(360, 1600), 278.0, Color(0.075, 0.105, 0.145))
    draw_circle(Vector2(360, 1600), 268.0, Color(0.12, 0.16, 0.20))
    draw_arc(Vector2(360, 1600), 274.0, 0.0, TAU, 120, Color(0.72, 0.56, 0.30, 0.82), 5.0)
    draw_arc(Vector2(360, 1600), 256.0, 0.0, TAU, 120, Color(0.45, 0.62, 0.72, 0.18), 2.0)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

    # Decorative arena lights.
    for i in range(12):
        var angle := TAU * float(i) / 12.0
        var p := ARENA_CENTER + Vector2(cos(angle) * 260.0, sin(angle) * 108.0)
        var glow := 0.45 + 0.25 * sin(ambient_time * 1.8 + float(i))
        draw_circle(p, 5.0, Color(0.92, 0.70, 0.36, glow))
        draw_circle(p, 12.0, Color(0.92, 0.70, 0.36, glow * 0.10))

    if flash > 0.0:
        draw_circle(ARENA_CENTER, 100.0 + (1.0 - flash) * 120.0, Color(1.0, 0.77, 0.36, flash * 0.10))

func _build_ui() -> void:
    var title := _make_label("BOUNCE COINS", Vector2(30, 35), Vector2(660, 46), 29)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_color_override("font_color", Color(0.94, 0.82, 0.58))
    var subtitle := _make_label("THE COIN ARENA", Vector2(30, 78), Vector2(660, 25), 12)
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_color_override("font_color", Color(0.46, 0.60, 0.68))

    money_label = _make_label("$0", Vector2(30, 125), Vector2(660, 62), 42)
    money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    money_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.58))
    owned_label = _make_label("MONEDAS EN PROPIEDAD: 1", Vector2(30, 195), Vector2(660, 30), 16)
    owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    value_label = _make_label("PRODUCCIÓN TOTAL: $1 POR REBOTE", Vector2(30, 229), Vector2(660, 28), 13)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bounce_label = _make_label("REBOTES: 0", Vector2(30, 270), Vector2(660, 25), 12)
    bounce_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bounce_label.add_theme_color_override("font_color", Color(0.48, 0.65, 0.73))

    var hint := _make_label("Cada impacto genera monedas. Mejora tu colección.", Vector2(45, 755), Vector2(630, 38), 15)
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    buy_button = _make_button("＋  COMPRAR MONEDA", Rect2(70, 835, 580, 76), Color(0.77, 0.57, 0.29))
    buy_button.pressed.connect(_buy_coin)
    price_label = _make_label("SIGUIENTE MONEDA · $10", Vector2(50, 916), Vector2(620, 30), 14)
    price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    price_label.add_theme_color_override("font_color", Color(0.72, 0.78, 0.81))

    merge_button = _make_button("FUSIONAR 10 MONEDAS", Rect2(70, 975, 580, 76), Color(0.36, 0.58, 0.65))
    merge_button.pressed.connect(_unlock_and_merge)
    merge_button.hide()
    merge_hint = _make_label("", Vector2(40, 1060), Vector2(640, 28), 13)
    merge_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    merge_hint.add_theme_color_override("font_color", Color(0.58, 0.72, 0.75))

    var footer := _make_label("BOUNCE COINS  ·  BUILD 01", Vector2(20, 1185), Vector2(680, 25), 11)
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_color_override("font_color", Color(0.35, 0.43, 0.50))

func _make_label(text_value: String, pos: Vector2, dimensions: Vector2, font_size: int) -> Label:
    var label := Label.new()
    label.text = text_value
    label.position = pos
    label.size = dimensions
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.94))
    add_child(label)
    return label

func _make_button(text_value: String, rect: Rect2, color: Color) -> Button:
    var button := Button.new()
    button.text = text_value
    button.position = rect.position
    button.size = rect.size
    button.add_theme_font_size_override("font_size", 19)
    button.add_theme_color_override("font_color", Color(0.055, 0.075, 0.09))
    button.add_theme_color_override("font_hover_color", Color(0.02, 0.03, 0.04))
    var normal := StyleBoxFlat.new()
    normal.bg_color = color
    normal.set_corner_radius_all(18)
    normal.border_width_bottom = 4
    normal.border_color = color.darkened(0.30)
    normal.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
    normal.shadow_size = 8
    normal.content_margin_top = 12
    normal.content_margin_bottom = 16
    var hover := normal.duplicate()
    hover.bg_color = color.lightened(0.10)
    var pressed := normal.duplicate()
    pressed.bg_color = color.darkened(0.12)
    pressed.shadow_size = 2
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("disabled", normal)
    add_child(button)
    return button

func _buy_coin() -> void:
    if money < next_price:
        return
    money -= next_price
    inventory[1] = int(inventory.get(1, 0)) + 1
    next_price = ceilf(next_price * 1.18 + 2.0)
    _process_merges()
    _refresh_coins()
    _refresh_ui()

func _on_coin_bounced(payout: float) -> void:
    money += payout
    bounce_count += 1
    _refresh_ui()

func _process_merges() -> void:
    var tier := 1
    while tier <= _highest_tier():
        var count := int(inventory.get(tier, 0))
        if count >= MERGE_REQUIREMENT:
            if bool(auto_merge.get(tier, false)):
                _merge_tier(tier)
                continue
            if tier == _highest_tier():
                _show_merge_prompt(tier)
        tier += 1

func _show_merge_prompt(tier: int) -> void:
    merge_button.text = "FUSIONAR 10 MONEDAS  ·  NIVEL %d" % tier
    merge_button.show()
    merge_hint.text = "La primera fusión desbloquea la automatización de este nivel."

func _unlock_and_merge() -> void:
    var tier := _highest_tier_with_merge()
    if tier < 1 or int(inventory.get(tier, 0)) < MERGE_REQUIREMENT:
        return
    auto_merge[tier] = true
    _merge_tier(tier)
    _process_merges()
    _refresh_coins()
    _refresh_ui()

func _merge_tier(tier: int) -> void:
    var count := int(inventory.get(tier, 0))
    if count < MERGE_REQUIREMENT:
        return
    inventory[tier] = count - MERGE_REQUIREMENT
    inventory[tier + 1] = int(inventory.get(tier + 1, 0)) + 1
    tier_values[tier + 1] = float(tier_values.get(tier, 1.0)) * MERGE_VALUE_MULTIPLIER
    flash = 0.7

func _highest_tier() -> int:
    var highest := 1
    for key in inventory.keys():
        if int(inventory[key]) > 0:
            highest = maxi(highest, int(key))
    return highest

func _highest_tier_with_merge() -> int:
    for tier in range(_highest_tier(), 0, -1):
        if int(inventory.get(tier, 0)) >= MERGE_REQUIREMENT and not bool(auto_merge.get(tier, false)):
            return tier
    return -1

func _refresh_coins() -> void:
    for coin in coins:
        if is_instance_valid(coin):
            coin.queue_free()
    coins.clear()
    var visible_total := 0
    for tier in inventory.keys():
        var tier_count := int(inventory[tier])
        if tier_count <= 0:
            continue
        var slots := MAX_VISIBLE_COINS - visible_total
        if slots <= 0:
            break
        var show_count := mini(tier_count, slots)
        var represented_per_coin := float(tier_count) / float(show_count)
        for i in range(show_count):
            var coin = COIN_SCRIPT.new()
            coin.position = Vector2(randf_range(150.0, 570.0), randf_range(380.0, 600.0))
            coin.value = float(tier_values.get(tier, pow(MERGE_VALUE_MULTIPLIER, tier - 1)))
            coin.level = int(tier)
            coin.payout_multiplier = represented_per_coin
            coin.bounced.connect(_on_coin_bounced)
            add_child(coin)
            coins.append(coin)
            visible_total += 1

func _refresh_ui() -> void:
    if not is_instance_valid(money_label):
        return
    var total_coins := 0
    var total_production := 0.0
    for tier in inventory.keys():
        var count := int(inventory[tier])
        total_coins += count
        total_production += count * float(tier_values.get(tier, 1.0))
    money_label.text = "$" + _format_number(money)
    owned_label.text = "MONEDAS EN PROPIEDAD: %d" % total_coins
    value_label.text = "PRODUCCIÓN TOTAL: $%s POR REBOTE" % _format_number(total_production)
    bounce_label.text = "REBOTES: %d" % bounce_count
    price_label.text = "SIGUIENTE MONEDA  ·  $%s" % _format_number(next_price)
    buy_button.disabled = money < next_price
    var merge_tier := _highest_tier_with_merge()
    if merge_tier >= 1:
        _show_merge_prompt(merge_tier)
    else:
        merge_button.hide()
        merge_hint.text = "Las fusiones desbloqueadas se realizan automáticamente."

func _format_number(value: float) -> String:
    if value >= 1000000.0:
        return "%.2fM" % (value / 1000000.0)
    if value >= 1000.0:
        return "%.1fK" % (value / 1000.0)
    return "%.1f" % value
