extends Node2D

const COIN = preload("res://scripts/coin.gd")
var money := 0.0
var owned := 1
var coin_value := 1.0
var price := 10.0
var level := 1
var coins: Array[Node2D] = []
var auto_merge: Dictionary = {1:false}
var money_label: Label
var owned_label: Label
var value_label: Label
var price_label: Label
var buy_button: Button
var merge_button: Button
var flash := 0.0

func _ready():
    randomize()
    _ui()
    _spawn_coin()
    _refresh()

func _process(delta):
    flash = maxf(0.0, flash - delta)
    queue_redraw()

func _draw():
    draw_circle(Vector2(360, 560), 260, Color(0.12,0.19,0.29,0.22))
    draw_rect(Rect2(70,690,580,28), Color(0.18,0.25,0.37), true)
    draw_rect(Rect2(70,690,580,5), Color(0.40,0.70,1.0), true)
    if flash > 0:
        draw_circle(Vector2(360,520), 85.0 * (1.0 + (0.7-flash)), Color(1.0,0.78,0.25,flash*0.3))

func _ui():
    var title = _label("BOUNCE COINS", Vector2(20,35), Vector2(680,55), 34)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    money_label = _label("$0", Vector2(20,115), Vector2(680,55), 32)
    money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    owned_label = _label("Monedas: 1", Vector2(20,185), Vector2(680,35), 20)
    owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    value_label = _label("Valor por rebote: $1", Vector2(20,225), Vector2(680,35), 18)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var hint = _label("Cada rebote genera dinero. Compra monedas para aumentar tu producción.", Vector2(40,755), Vector2(640,55), 16)
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    buy_button = _button("COMPRAR MONEDA", Rect2(70,850,580,78))
    buy_button.pressed.connect(_buy)
    price_label = _label("Siguiente moneda: $10", Vector2(50,935), Vector2(620,35), 18)
    price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    merge_button = _button("REALIZAR PRIMERA FUSIÓN", Rect2(70,1010,580,78))
    merge_button.pressed.connect(_manual_merge)
    merge_button.hide()
    var foot = _label("BOUNCE COINS · PROTOTIPO", Vector2(20,1165), Vector2(680,35), 14)
    foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _label(t:String, p:Vector2, s:Vector2, fs:int) -> Label:
    var l=Label.new(); l.text=t; l.position=p; l.size=s
    l.add_theme_font_size_override("font_size",fs)
    l.add_theme_color_override("font_color",Color(0.9,0.93,1))
    add_child(l); return l

func _button(t:String, r:Rect2) -> Button:
    var b=Button.new(); b.text=t; b.position=r.position; b.size=r.size
    b.add_theme_font_size_override("font_size",22)
    var st=StyleBoxFlat.new(); st.bg_color=Color(0.95,0.70,0.22)
    st.set_corner_radius_all(18)
    b.add_theme_stylebox_override("normal",st)
    b.add_theme_color_override("font_color",Color(0.05,0.06,0.1))
    add_child(b); return b

func _spawn_coin():
    var c=Node2D.new(); c.set_script(COIN)
    c.position=Vector2(randf_range(130,590),randf_range(330,610))
    c.value=coin_value; c.level=level
    c.bounced.connect(_on_bounce)
    add_child(c); coins.append(c)

func _buy():
    if money < price: return
    money -= price; owned += 1; price=ceil(price*1.18+2.0)
    if coins.size() < 18: _spawn_coin()
    _check_merge(); _refresh()

func _on_bounce(v:float):
    money += v; _refresh()

func _check_merge():
    if owned >= 10 and not auto_merge.get(level,false):
        merge_button.show()
    elif owned >= 10 and auto_merge.get(level,false):
        while owned >= 10 and auto_merge.get(level,false): _merge()

func _manual_merge():
    if owned < 10: return
    _merge()
    auto_merge[level-1]=true
    merge_button.hide()
    _refresh()

func _merge():
    owned -= 10
    level += 1
    coin_value = snappedf(coin_value*12.0,0.01)
    money += 2.0
    flash=0.7
    for c in coins:
        if is_instance_valid(c): c.queue_free()
    coins.clear()
    for i in range(mini(owned,18)): _spawn_coin()
    if not auto_merge.has(level): auto_merge[level]=false
    _refresh()

func _refresh():
    if not is_instance_valid(money_label): return
    money_label.text="$"+_fmt(money)
    owned_label.text="Monedas en propiedad: %d    ·    Nivel: %d" % [owned,level]
    value_label.text="Valor por rebote: $"+_fmt(coin_value)
    price_label.text="Siguiente moneda: $"+_fmt(price)
    buy_button.disabled=money < price
    if owned < 10 or auto_merge.get(level,false): merge_button.hide()

func _fmt(v:float)->String:
    if v>=1000000: return "%.2fM" % (v/1000000)
    if v>=1000: return "%.1fK" % (v/1000)
    return "%.1f" % v
