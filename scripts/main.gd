extends Node2D

const COIN_SCRIPT = preload("res://scripts/coin.gd")
const MAX_VISIBLE_COINS := 18
const MERGE_REQUIREMENT := 10
const MERGE_VALUE_MULTIPLIER := 12.0
const ARENA_LEFT := 42.0
const ARENA_RIGHT := 678.0
const ARENA_TOP := 350.0
const ARENA_BOTTOM := 900.0
const PAD_CENTERS := [150.0, 360.0, 570.0]
const PAD_WIDTH := 190.0
const PAD_TOP := 858.0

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
    draw_rect(Rect2(Vector2.ZERO, Vector2(720, 1280)), Color(0.025, 0.027, 0.055))
    for i in range(9):
        var alpha := 0.022 - float(i) * 0.0017
        draw_circle(Vector2(360, 610), 170.0 + float(i) * 42.0, Color(0.28, 0.16, 0.48, alpha))

    # Arena interior: open at the top, with only two side rails and a bottom rail.
    draw_rect(Rect2(55, ARENA_TOP + 8.0, 610, ARENA_BOTTOM - ARENA_TOP - 12.0), Color(0.045, 0.040, 0.085))
    for x in range(75, 680, 75):
        draw_line(Vector2(x, ARENA_TOP + 12.0), Vector2(x, ARENA_BOTTOM - 16.0), Color(0.40, 0.33, 0.60, 0.07), 1.0)
    for y in range(400, 900, 75):
        draw_line(Vector2(55, y), Vector2(665, y), Color(0.40, 0.33, 0.60, 0.07), 1.0)

    # Side walls: continuous collision rails, deliberately no top bar.
    draw_rect(Rect2(ARENA_LEFT - 13.0, ARENA_TOP, 24.0, ARENA_BOTTOM - ARENA_TOP + 7.0), Color(0.22, 0.13, 0.34))
    draw_rect(Rect2(ARENA_LEFT - 8.0, ARENA_TOP, 9.0, ARENA_BOTTOM - ARENA_TOP), Color(1.0, 0.43, 0.08))
    draw_rect(Rect2(ARENA_RIGHT - 11.0, ARENA_TOP, 24.0, ARENA_BOTTOM - ARENA_TOP + 7.0), Color(0.22, 0.13, 0.34))
    draw_rect(Rect2(ARENA_RIGHT - 1.0, ARENA_TOP, 9.0, ARENA_BOTTOM - ARENA_TOP), Color(1.0, 0.43, 0.08))

    # Bottom rail closes the U. Pads sit across nearly the entire floor.
    draw_rect(Rect2(ARENA_LEFT - 12.0, ARENA_BOTTOM - 3.0, ARENA_RIGHT - ARENA_LEFT + 24.0, 25.0), Color(0.20, 0.12, 0.31))
    draw_rect(Rect2(ARENA_LEFT, ARENA_BOTTOM - 2.0, ARENA_RIGHT - ARENA_LEFT, 7.0), Color(1.0, 0.48, 0.08))
    for i in range(3):
        var cx: float = PAD_CENTERS[i]
        var left := cx - PAD_WIDTH * 0.5
        var pad_rect := Rect2(left, PAD_TOP, PAD_WIDTH, 42.0)
        draw_rect(pad_rect, Color(0.10, 0.07, 0.17), false, 3.0)
        draw_rect(Rect2(left + 5.0, PAD_TOP + 3.0, PAD_WIDTH - 10.0, 11.0), Color(0.35, 0.18, 0.31))
        draw_rect(Rect2(left + 7.0, PAD_TOP, PAD_WIDTH - 14.0, 10.0), Color(1.0, 0.56, 0.10))
        draw_line(Vector2(left + 14.0, PAD_TOP + 1.0), Vector2(left + PAD_WIDTH - 14.0, PAD_TOP + 1.0), Color(1.0, 0.88, 0.42), 2.0)
        draw_string(ThemeDB.fallback_font, Vector2(cx - 10.0, PAD_TOP + 34.0), "⌃", HORIZONTAL_ALIGNMENT_CENTER, 20.0, 22, Color(1.0, 0.67, 0.12))

    # Subtle pad glow and impact pulse.
    for i in range(3):
        var cx: float = PAD_CENTERS[i]
        var glow := 0.10 + 0.05 * sin(ambient_time * 2.0 + float(i))
        draw_rect(Rect2(cx - 80.0, PAD_TOP - 4.0, 160.0, 4.0), Color(1.0, 0.48, 0.08, glow))
    if flash > 0.0:
        draw_circle(Vector2(360, PAD_TOP), 35.0 + (1.0 - flash) * 55.0, Color(1.0, 0.68, 0.20, flash * 0.16))

func _build_ui() -> void:
    var title := _make_label("BOUNCE COINS", Vector2(30, 24), Vector2(660, 48), 31)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
    var level_label := _make_label("NIVEL 1", Vector2(35, 83), Vector2(150, 30), 17)
    level_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.22))

    money_label = _make_label("$0", Vector2(35, 125), Vector2(315, 58), 38)
    money_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.58))
    owned_label = _make_label("MONEDAS: 1 / 3", Vector2(375, 128), Vector2(310, 28), 17)
    owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    value_label = _make_label("$1 POR REBOTE", Vector2(375, 160), Vector2(310, 25), 14)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    value_label.add_theme_color_override("font_color", Color(0.75, 0.64, 0.94))
    bounce_label = _make_label("REBOTES: 0", Vector2(35, 205), Vector2(300, 26), 14)
    bounce_label.add_theme_color_override("font_color", Color(0.72, 0.66, 0.84))

    var arena_caption := _make_label("ZONA DE REBOTE  ·  3 PADS", Vector2(35, 315), Vector2(650, 24), 12)
    arena_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    arena_caption.add_theme_color_override("font_color", Color(0.63, 0.56, 0.76))

    buy_button = _make_button("COMPRAR MONEDA", Rect2(28, 950, 208, 92), Color(1.0, 0.58, 0.10))
    buy_button.pressed.connect(_buy_coin)
    price_label = _make_label("SIGUIENTE · $10", Vector2(28, 1047), Vector2(208, 24), 13)
    price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    merge_button = _make_button("FUSIONAR 10", Rect2(256, 950, 208, 92), Color(0.56, 0.25, 0.94))
    merge_button.pressed.connect(_unlock_and_merge)
    merge_button.hide()
    merge_hint = _make_label("Fusiona 10 monedas del mismo nivel", Vector2(245, 1047), Vector2(230, 24), 11)
    merge_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    var upgrades_button := _make_button("MEJORAS", Rect2(484, 950, 208, 92), Color(0.31, 0.25, 0.48))
    upgrades_button.pressed.connect(_show_upgrades)

    var footer := _make_label("PAREDES LATERALES + BASE INFERIOR · SIN TECHO", Vector2(24, 1145), Vector2(672, 25), 11)
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_color_override("font_color", Color(0.42, 0.39, 0.52))

func _make_label(text_value: String, pos: Vector2, dimensions: Vector2, font_size: int) -> Label:
    var label := Label.new()
    label.text = text_value
    label.position = pos
    label.size = dimensions
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.98))
    add_child(label)
    return label

func _make_button(text_value: String, rect: Rect2, color: Color) -> Button:
    var button := Button.new()
    button.text = text_value
    button.position = rect.position
    button.size = rect.size
    button.add_theme_font_size_override("font_size", 17)
    button.add_theme_color_override("font_color", Color(0.07, 0.05, 0.10))
    var normal := StyleBoxFlat.new()
    normal.bg_color = color
    normal.set_corner_radius_all(18)
    normal.border_width_bottom = 4
    normal.border_color = color.darkened(0.30)
    normal.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
    normal.shadow_size = 8
    normal.content_margin_top = 10
    normal.content_margin_bottom = 14
    var hover = normal.duplicate()
    hover.bg_color = color.lightened(0.10)
    var pressed = normal.duplicate()
    pressed.bg_color = color.darkened(0.12)
    pressed.shadow_size = 2
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("disabled", normal)
    add_child(button)
    return button

func _show_upgrades() -> void:
    merge_hint.text = "Mejoras de pads y potencia: próximamente."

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
    merge_button.text = "FUSIONAR NIVEL %d" % tier
    merge_button.show()
    merge_hint.text = "La primera fusión desbloquea la automática."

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
            coin.position = Vector2(randf_range(100.0, 620.0), randf_range(420.0, 720.0))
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
    owned_label.text = "MONEDAS: %d / %d" % [total_coins, MAX_VISIBLE_COINS]
    value_label.text = "$%s POR REBOTE" % _format_number(total_production)
    bounce_label.text = "REBOTES: %d" % bounce_count
    price_label.text = "SIGUIENTE · $%s" % _format_number(next_price)
    buy_button.disabled = money < next_price
    var merge_tier := _highest_tier_with_merge()
    if merge_tier >= 1:
        _show_merge_prompt(merge_tier)
    else:
        merge_button.hide()
        merge_hint.text = "Fusiona 10 monedas del mismo nivel"

func _format_number(value: float) -> String:
    if value >= 1000000.0:
        return "%.2fM" % (value / 1000000.0)
    if value >= 1000.0:
        return "%.1fK" % (value / 1000.0)
    return "%.1f" % value
