extends Node2D

const COIN_SCRIPT = preload("res://scripts/coin.gd")
const MAX_VISIBLE_COINS := 18
const MERGE_REQUIREMENT := 10
const MERGE_VALUE_MULTIPLIER := 12.0

var money: float = 0.0
var next_price: float = 10.0
var inventory: Dictionary = {1: 1}
var auto_merge: Dictionary = {}
var coins: Array[Node] = []
var tier_values: Dictionary = {1: 1.0}
var flash: float = 0.0

var money_label: Label
var owned_label: Label
var value_label: Label
var price_label: Label
var buy_button: Button
var merge_button: Button
var merge_hint: Label

func _ready() -> void:
    randomize()
    _build_ui()
    _refresh_coins()
    _refresh_ui()

func _process(delta: float) -> void:
    flash = maxf(0.0, flash - delta)
    queue_redraw()

func _draw() -> void:
    draw_circle(Vector2(360, 540), 270, Color(0.12, 0.19, 0.29, 0.22))
    draw_rect(Rect2(70, 690, 580, 28), Color(0.18, 0.25, 0.37), true)
    draw_rect(Rect2(70, 690, 580, 5), Color(0.40, 0.70, 1.0), true)
    if flash > 0.0:
        draw_circle(Vector2(360, 520), 85.0 * (1.0 + (0.7 - flash)), Color(1.0, 0.78, 0.25, flash * 0.3))

func _build_ui() -> void:
    var title := _make_label("BOUNCE COINS", Vector2(20, 35), Vector2(680, 55), 34)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    money_label = _make_label("$0", Vector2(20, 112), Vector2(680, 58), 34)
    money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    owned_label = _make_label("Monedas: 1", Vector2(20, 180), Vector2(680, 36), 20)
    owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    value_label = _make_label("Producción por rebote: $1", Vector2(20, 220), Vector2(680, 36), 18)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    var hint := _make_label("Cada rebote genera dinero. Compra monedas y fusiónalas para aumentar su valor.", Vector2(40, 755), Vector2(640, 55), 16)
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    buy_button = _make_button("COMPRAR MONEDA", Rect2(70, 850, 580, 78))
    buy_button.pressed.connect(_buy_coin)
    price_label = _make_label("Siguiente moneda: $10", Vector2(50, 935), Vector2(620, 35), 18)
    price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    merge_button = _make_button("REALIZAR PRIMERA FUSIÓN", Rect2(70, 1010, 580, 78))
    merge_button.pressed.connect(_unlock_and_merge)
    merge_button.hide()
    merge_hint = _make_label("", Vector2(40, 1095), Vector2(640, 32), 14)
    merge_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    var footer := _make_label("BOUNCE COINS", Vector2(20, 1170), Vector2(680, 30), 14)
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _make_label(text_value: String, pos: Vector2, dimensions: Vector2, font_size: int) -> Label:
    var label := Label.new()
    label.text = text_value
    label.position = pos
    label.size = dimensions
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(0.9, 0.93, 1.0))
    add_child(label)
    return label

func _make_button(text_value: String, rect: Rect2) -> Button:
    var button := Button.new()
    button.text = text_value
    button.position = rect.position
    button.size = rect.size
    button.add_theme_font_size_override("font_size", 22)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.95, 0.70, 0.22)
    style.set_corner_radius_all(18)
    button.add_theme_stylebox_override("normal", style)
    button.add_theme_stylebox_override("hover", style)
    button.add_theme_stylebox_override("pressed", style)
    button.add_theme_color_override("font_color", Color(0.05, 0.06, 0.1))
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
    merge_button.text = "FUSIONAR 10 MONEDAS · NIVEL %d" % tier
    merge_button.show()
    merge_hint.text = "Desbloquea la fusión automática de este nivel."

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
    var total_inventory := 0
    for tier in inventory.keys():
        total_inventory += int(inventory[tier])
    if total_inventory <= 0:
        return

    for tier in inventory.keys():
        var tier_count := int(inventory[tier])
        if tier_count <= 0:
            continue
        var remaining_slots := MAX_VISIBLE_COINS - visible_total
        if remaining_slots <= 0:
            break
        var show_count := mini(tier_count, remaining_slots)
        var represented_per_coin := float(tier_count) / float(show_count)
        for i in range(show_count):
            var coin = COIN_SCRIPT.new()
            coin.position = Vector2(randf_range(130.0, 590.0), randf_range(330.0, 610.0))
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
    owned_label.text = "Monedas en propiedad: %d" % total_coins
    value_label.text = "Producción total estimada: $%s por ciclo de rebotes" % _format_number(total_production)
    price_label.text = "Siguiente moneda: $%s" % _format_number(next_price)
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
