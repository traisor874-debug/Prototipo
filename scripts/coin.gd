extends Node2D

signal bounced(value: float)

var value: float = 1.0
var level: int = 1
var payout_multiplier: float = 1.0
var velocity := Vector2.ZERO
var radius: float = 22.0
var cooldown: float = 0.0
var pulse: float = 0.0
var rotation_angle: float = 0.0
var spin: float = 0.0
var squash: float = 0.0
var height_offset: float = 0.0
var shadow_scale: float = 1.0

func _ready() -> void:
    velocity = Vector2(randf_range(-100.0, 100.0), randf_range(-70.0, 70.0))
    spin = randf_range(-2.2, 2.2)
    rotation_angle = randf_range(-0.2, 0.2)
    z_index = int(position.y)

func _process(delta: float) -> void:
    cooldown = maxf(0.0, cooldown - delta)
    pulse = maxf(0.0, pulse - delta * 3.0)
    squash = lerpf(squash, 0.0, minf(1.0, delta * 9.0))
    velocity.y += 560.0 * delta
    velocity.x = move_toward(velocity.x, 0.0, 5.0 * delta)
    position += velocity * delta
    rotation_angle += spin * delta
    height_offset = maxf(0.0, height_offset - 130.0 * delta)

    if position.x < 112.0 or position.x > 608.0:
        position.x = clampf(position.x, 112.0, 608.0)
        velocity.x = -velocity.x * 0.82
        spin *= -0.85
    if position.y < 335.0:
        position.y = 335.0
        velocity.y = absf(velocity.y) * 0.72
    if position.y + radius >= 690.0:
        position.y = 690.0 - radius
        var impact := clampf(absf(velocity.y) / 520.0, 0.45, 1.0)
        velocity.y = -randf_range(390.0, 490.0) * impact
        velocity.x = clampf(velocity.x + randf_range(-95.0, 95.0), -250.0, 250.0)
        spin += randf_range(-1.5, 1.5)
        pulse = 0.22
        squash = 0.28
        height_offset = 12.0
        if cooldown <= 0.0:
            bounced.emit(value * payout_multiplier)
            cooldown = 0.22

    if absf(velocity.x) < 12.0:
        velocity.x += randf_range(-8.0, 8.0)
    z_index = int(position.y)
    queue_redraw()

func _tier_color() -> Color:
    var palette := [
        Color(0.88, 0.58, 0.22),
        Color(0.55, 0.75, 0.83),
        Color(0.70, 0.57, 0.91),
        Color(0.91, 0.76, 0.38),
        Color(0.48, 0.82, 0.67)
    ]
    return palette[mini(level - 1, palette.size() - 1)]

func _draw() -> void:
    var coin_color := _tier_color()
    var squash_x := 1.0 + squash * 0.35
    var squash_y := 1.0 - squash * 0.35
    var coin_transform := Transform2D(rotation_angle, Vector2.ZERO)
    draw_set_transform(Vector2(5.0, 9.0), 0.0, Vector2(1.05, 0.48))
    draw_circle(Vector2.ZERO, radius + 3.0, Color(0.0, 0.0, 0.0, 0.30))
    draw_set_transform(Vector2.ZERO, rotation_angle, Vector2(squash_x, squash_y))
    # Metallic rim and thick lower edge.
    draw_circle(Vector2(0, 4), radius, coin_color.darkened(0.48))
    draw_circle(Vector2.ZERO, radius, coin_color.darkened(0.16))
    draw_circle(Vector2.ZERO, radius - 3.0, coin_color)
    draw_arc(Vector2.ZERO, radius - 6.0, 0.0, TAU, 64, coin_color.lightened(0.55), 2.0)
    draw_arc(Vector2.ZERO, radius - 1.0, -2.8, 0.5, 32, Color(1.0, 0.96, 0.78, 0.8), 2.0)
    draw_circle(Vector2(-7.0, -8.0), 4.5, Color(1.0, 0.98, 0.86, 0.72))
    draw_string(ThemeDB.fallback_font, Vector2(-4.0, 5.0), str(level), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 13, coin_color.darkened(0.62))
    if pulse > 0.0:
        draw_arc(Vector2.ZERO, radius + 5.0 + pulse * 20.0, 0.0, TAU, 48, Color(1.0, 0.86, 0.56, pulse * 2.2), 2.0)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
