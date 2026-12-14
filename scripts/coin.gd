extends Node2D

signal bounced(value: float)

const WALL_LEFT := 42.0
const WALL_RIGHT := 678.0
const ARENA_TOP := 350.0
const PAD_TOP := 858.0
const PAD_WIDTH := 190.0
const PAD_CENTERS := [150.0, 360.0, 570.0]

var value: float = 1.0
var level: int = 1
var payout_multiplier: float = 1.0
var velocity := Vector2.ZERO
var radius: float = 11.0
var cooldown: float = 0.0
var pulse: float = 0.0
var rotation_angle: float = 0.0
var spin: float = 0.0
var squash: float = 0.0
var trail_points: Array[Vector2] = []

func _ready() -> void:
    velocity = Vector2(randf_range(-95.0, 95.0), randf_range(-20.0, 90.0))
    spin = randf_range(-2.2, 2.2)
    rotation_angle = randf_range(-0.2, 0.2)
    radius = 10.0 + minf(float(level - 1) * 0.7, 4.0)
    z_index = 10

func _process(delta: float) -> void:
    cooldown = maxf(0.0, cooldown - delta)
    pulse = maxf(0.0, pulse - delta * 3.0)
    squash = lerpf(squash, 0.0, minf(1.0, delta * 9.0))
    velocity.y += 610.0 * delta
    velocity.x = move_toward(velocity.x, 0.0, 3.0 * delta)
    position += velocity * delta
    rotation_angle += spin * delta

    if position.x - radius < WALL_LEFT + 10.0:
        position.x = WALL_LEFT + 10.0 + radius
        velocity.x = absf(velocity.x) * 0.88
        spin *= -0.85
    elif position.x + radius > WALL_RIGHT - 10.0:
        position.x = WALL_RIGHT - 10.0 - radius
        velocity.x = -absf(velocity.x) * 0.88
        spin *= -0.85

    # Three wide pads span almost the whole bottom; the base rail is a safety bumper in the tiny seams.
    var hit_pad := false
    for i in range(3):
        var cx: float = PAD_CENTERS[i]
        var left := cx - PAD_WIDTH * 0.5
        var right := cx + PAD_WIDTH * 0.5
        if position.y + radius >= PAD_TOP and position.y - radius <= PAD_TOP + 22.0 and position.x >= left - radius and position.x <= right + radius and velocity.y > 0.0:
            position.y = PAD_TOP - radius
            var offset := clampf((position.x - cx) / (PAD_WIDTH * 0.5), -1.0, 1.0)
            velocity.y = -randf_range(390.0, 470.0)
            velocity.x = clampf(velocity.x + offset * 135.0 + randf_range(-35.0, 35.0), -280.0, 280.0)
            _pad_impact()
            hit_pad = true
            break

    if not hit_pad and position.y + radius >= 898.0 and velocity.y > 0.0:
        position.y = 898.0 - radius
        velocity.y = -randf_range(370.0, 430.0)
        velocity.x += randf_range(-55.0, 55.0)
        _pad_impact()

    # Open top: no ceiling collision. Gravity naturally brings the coin back into the U.
    if position.y < ARENA_TOP - 70.0:
        velocity.y += 360.0 * delta
    if absf(velocity.x) < 10.0:
        velocity.x += randf_range(-9.0, 9.0)

    trail_points.append(position)
    if trail_points.size() > 7:
        trail_points.pop_front()
    z_index = 10
    queue_redraw()

func _pad_impact() -> void:
    velocity.y = minf(velocity.y, -380.0)
    spin += randf_range(-1.1, 1.1)
    pulse = 0.24
    squash = 0.30
    if cooldown <= 0.0:
        bounced.emit(value * payout_multiplier)
        cooldown = 0.20

func _tier_color() -> Color:
    var palette := [
        Color(1.0, 0.64, 0.12),
        Color(0.70, 0.80, 0.92),
        Color(0.72, 0.42, 1.0),
        Color(1.0, 0.82, 0.36),
        Color(0.42, 0.88, 0.68)
    ]
    return palette[mini(level - 1, palette.size() - 1)]

func _draw() -> void:
    var coin_color := _tier_color()
    for i in range(trail_points.size()):
        var alpha := float(i + 1) / float(trail_points.size()) * 0.16
        draw_circle(trail_points[i] - position, radius * 0.55, Color(1.0, 0.57, 0.18, alpha))
    var squash_x := 1.0 + squash * 0.35
    var squash_y := 1.0 - squash * 0.35
    draw_set_transform(Vector2(2.0, 4.0), 0.0, Vector2(1.0, 0.45))
    draw_circle(Vector2.ZERO, radius + 2.0, Color(0.0, 0.0, 0.0, 0.36))
    draw_set_transform(Vector2.ZERO, rotation_angle, Vector2(squash_x, squash_y))
    draw_circle(Vector2(0, 2), radius, coin_color.darkened(0.50))
    draw_circle(Vector2.ZERO, radius, coin_color.darkened(0.16))
    draw_circle(Vector2.ZERO, radius - 1.6, coin_color)
    draw_arc(Vector2.ZERO, radius - 2.7, 0.0, TAU, 40, coin_color.lightened(0.55), 1.4)
    draw_arc(Vector2.ZERO, radius - 0.8, -2.8, 0.5, 24, Color(1.0, 0.96, 0.78, 0.85), 1.2)
    draw_circle(Vector2(-3.0, -3.0), 1.5, Color(1.0, 0.98, 0.86, 0.75))
    draw_string(ThemeDB.fallback_font, Vector2(-3.0, 3.5), str(level), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 8, coin_color.darkened(0.62))
    if pulse > 0.0:
        draw_arc(Vector2.ZERO, radius + 2.0 + pulse * 12.0, 0.0, TAU, 32, Color(1.0, 0.86, 0.56, pulse * 2.2), 1.2)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
