extends Node2D
signal bounced(value:float)
var value:=1.0
var level:=1
var velocity:=Vector2(randf_range(-100,100),randf_range(-80,80))
var radius:=23.0
var cooldown:=0.0
var pulse:=0.0
func _process(delta):
    cooldown=maxf(0,cooldown-delta); pulse=maxf(0,pulse-delta*2.5)
    position += velocity*delta
    velocity.y += 210*delta
    if position.x<108 or position.x>612:
        velocity.x *= -1; position.x=clampf(position.x,108,612)
    if position.y<313: velocity.y=absf(velocity.y)*0.92
    if position.y+radius>=690:
        position.y=690-radius; velocity.y=-randf_range(260,390)
        velocity.x += randf_range(-45,45); pulse=0.18
        if cooldown<=0:
            bounced.emit(value); cooldown=0.25
    if absf(velocity.x)<45: velocity.x=45*signf(velocity.x if velocity.x!=0 else 1)
    queue_redraw()
func _draw():
    draw_circle(Vector2(2,4),radius+2,Color(0,0,0,0.22))
    draw_circle(Vector2.ZERO,radius+pulse*18,Color(1,0.78,0.25,pulse*0.5))
    draw_circle(Vector2.ZERO,radius,Color(0.95,0.68,0.18))
    draw_arc(Vector2.ZERO,radius-4,0,TAU,48,Color(1,0.88,0.43),3)
    draw_circle(Vector2(-7,-8),5,Color(1,0.95,0.72,0.8))
    draw_string(ThemeDB.fallback_font,Vector2(-5,6),str(level),HORIZONTAL_ALIGNMENT_CENTER,-1,14,Color(0.28,0.17,0.04))
