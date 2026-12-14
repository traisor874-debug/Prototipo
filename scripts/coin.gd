extends Node2D

signal bounced(value: float)

var value: float = 1.0
var level: int = 1
var payout_multiplier: float = 1.0
var velocity: Vector2 = Vector2(randf_range(-100.0, 100.0), randf_range(-80.0, 80.0))
var radius: float = 23.0
var cooldown: float = 0.0
var pulse: float = 0.0

func _ready() -> void:
    velocity.x = randf_range(-110.0, 110.0)
    velocity.y = randf_range(-90.0, 90.0)

func _process(delta: float) -> void:
    cooldown = maxf(0.0, cooldown - delta)
    pulse = maxf(0.0, pulse - delta * 2.5)
    position += velocity * delta
    velocity.y += 210.0 * delta

    if position.x < 108.0 or position.x > 612.0:
        velocity.x *= -1.0
        position.x = clampf(position.x, 108.0, 612.0)
    if position.y < 313.0:
        velocity.y = absf(velocity.y) * 0.92
    if position.y + radius >= 690.0:
        position.y = 690.0 - radius
        velocity.y = -randf_range(260.0, 390.0)
        velocity.x = clampf(velocity.x + randf_range(-45.0, 45.0), -220.0, 220.0)
        pulse = 0.18
        if cooldown <= 0.0:
            bounced.emit(value * payout_multiplier)
            cooldown = 0.25

    if absf(velocity.x) < 45.0:
        velocity.x = 45.0 * signf(velocity.x if velocity.x != 0.0 else 1.0)
    queue_redraw()

func _draw() -> void:
    draw_circle(Vector2(2.0, 4.0), radius + 2.0, Color(0.0, 0.0, 0.0, 0.22))
    draw_circle(Vector2.ZERO, radius + pulse * 18.0, Color(1.0, 0.78, 0.25, pulse * 0.5))
    draw_circle(Vector2.ZERO, radius, Color(0.95, 0.68, 0.18))
    draw_arc(Vector2.ZERO, radius - 4.0, 0.0, TAU, 48, Color(1.0, 0.88, 0.43), 3.0)
    draw_circle(Vector2(-7.0, -8.0), 5.0, Color(1.0, 0.95, 0.72, 0.8))
    draw_string(ThemeDB.fallback_font, Vector2(-5.0, 6.0), str(level), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 14, Color(0.28, 0.17, 0.04))
