extends Node2D
class_name Enemy
## Shared enemy implementation for every shape and boss. Visuals are procedural
## and isolated in _draw(), so sprites can replace them later without touching
## behaviour.

var game
var type_id := "red"
var display_name := ""
var shape := "square"
var color := Color.RED
var radius := 16.0
var hp := 10.0
var max_hp := 10.0
var speed := 50.0
var damage := 5.0
var attack_interval := 1.0
var attack_timer := 0.0
var resist := 0.0
var reward := 3
var score_value := 10

var ranged := false
var stop_dist := 200.0
var shoot_interval := 2.0
var shot_timer := 0.0
var shot_damage := 5.0
var volley := 1
var telegraph := 0.0

var is_boss := false
var shield := false
var shield_on := false
var shield_reduction := 0.4
var shield_timer := 2.5

var flash := 0.0
var dead := false
var _phase := 0.0


func setup(spec: Dictionary, g) -> void:
	game = g
	type_id = str(spec.get("id", "red"))
	display_name = str(spec.get("name", ""))
	shape = str(spec.get("shape", "square"))
	color = spec.get("color", Color.RED)
	radius = float(spec.get("radius", spec.get("size", 16.0)))
	hp = float(spec.get("hp", 10.0))
	max_hp = float(spec.get("max_hp", hp))
	speed = float(spec.get("speed", 50.0))
	damage = float(spec.get("damage", 5.0))
	attack_interval = float(spec.get("interval", 1.0))
	attack_timer = attack_interval * 0.6
	resist = float(spec.get("resist", 0.0))
	reward = int(spec.get("reward", 3))
	score_value = int(spec.get("score", 10))
	is_boss = bool(spec.get("is_boss", false))
	ranged = bool(spec.get("ranged", false))
	stop_dist = float(spec.get("stop", 200.0))
	shoot_interval = float(spec.get("shoot", 2.0))
	shot_timer = shoot_interval * 0.55
	shot_damage = float(spec.get("shot_damage", damage * 0.8))
	volley = int(spec.get("volley", 1))
	shield = bool(spec.get("shield", false))
	shield_reduction = float(spec.get("shield_reduction", 0.4))
	shield_timer = 2.5
	_phase = randf() * TAU
	if is_boss and display_name == "":
		display_name = "رئیس"


func tick(dt: float) -> void:
	if dead:
		return
	flash = maxf(0.0, flash - dt * 3.5)

	if shield:
		shield_timer -= dt
		if shield_timer <= 0.0:
			if shield_on:
				shield_on = false
				shield_timer = 4.5
			else:
				shield_on = true
				shield_timer = 2.2
				if game != null:
					game.fx.ring(position, Color("#46d9d2"), radius, radius * 1.6, 0.3, 2.0)

	var to_reactor: Vector2 = game.reactor.position - position
	var dist := to_reactor.length()
	var dir := to_reactor.normalized() if dist > 0.01 else Vector2.RIGHT

	if ranged:
		shot_timer -= dt
		telegraph = 0.0
		if dist > stop_dist:
			position += dir * speed * dt
		elif shot_timer <= 0.42 and shot_timer > 0.0:
			telegraph = shot_timer / 0.42
		if shot_timer <= 0.0 and dist <= stop_dist + 48.0:
			_fire(dir)
			shot_timer = shoot_interval
	else:
		var contact: float = game.reactor.radius + radius * 0.85
		if dist > contact:
			position += dir * speed * dt
		else:
			attack_timer -= dt
			if attack_timer <= 0.0:
				attack_timer = attack_interval
				game.damage_reactor(damage)
				game.fx.ring(position, color, radius * 0.8, radius * 1.8, 0.25, 2.0)
				Snd.play("hit", 0.06)
	queue_redraw()


func _fire(dir: Vector2) -> void:
	var spread := 0.13
	for i in volley:
		var a := (float(i) - float(volley - 1) * 0.5) * spread
		var d := dir.rotated(a)
		game.bullets.fire_enemy(position + d * (radius + 4.0), d, shot_damage, Balance.ENEMY_BULLET_SPEED)
	game.fx.ring(position, color, radius, radius * 1.5, 0.2, 1.5)
	Snd.play("enemy_shoot", 0.05)


func take_damage(amount: float) -> void:
	if dead:
		return
	var dmg := amount
	if shield_on:
		dmg *= 1.0 - shield_reduction
	dmg *= 1.0 - resist
	hp -= dmg
	flash = 1.0
	if hp <= 0.0:
		die()
	else:
		Snd.play("hit", 0.06)


func die() -> void:
	if dead:
		return
	dead = true
	if game != null:
		game.on_enemy_died(self)
	queue_free()


func _polygon() -> PackedVector2Array:
	var pts := PackedVector2Array()
	if shape == "square":
		var s := radius * 0.88
		pts.append(Vector2(-s, -s))
		pts.append(Vector2(s, -s))
		pts.append(Vector2(s, s))
		pts.append(Vector2(-s, s))
		return pts
	var n := 3
	var rot := -PI * 0.5
	if shape == "pentagon":
		n = 5
	for i in n:
		var a := rot + TAU * float(i) / float(n)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


func _draw() -> void:
	var col := color
	if flash > 0.0:
		col = col.lerp(Color.WHITE, clampf(flash * 0.85, 0.0, 0.9))

	if is_boss:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.003 + _phase)
		draw_circle(Vector2.ZERO, radius * (1.7 + 0.15 * pulse), Color(col.r, col.g, col.b, 0.07 + 0.05 * pulse))
		draw_arc(Vector2.ZERO, radius * 1.32, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.35), 1.5, true)

	if shield_on:
		var sp := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		draw_arc(Vector2.ZERO, radius + 7.0, 0.0, TAU, 40, Color(0.27, 0.85, 0.82, 0.55 + 0.35 * sp), 2.4, true)

	if shape == "circle":
		draw_circle(Vector2.ZERO, radius, col)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, col.lightened(0.45), 1.6, true)
		draw_circle(Vector2.ZERO, radius * 0.34, Color(col.lightened(0.35), 0.55))
	else:
		var pts := _polygon()
		draw_colored_polygon(pts, col)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, col.lightened(0.45), 1.6, true)
		draw_circle(Vector2.ZERO, radius * 0.24, Color(col.darkened(0.35), 0.75))

	if telegraph > 0.0:
		draw_arc(Vector2.ZERO, radius + 10.0 + (1.0 - telegraph) * 14.0, 0.0, TAU, 28, Color(1.0, 0.45, 0.35, 0.35 + 0.5 * telegraph), 2.0, true)

	if not is_boss and hp < max_hp:
		var w := radius * 2.0
		var y := -radius - 9.0
		draw_rect(Rect2(-w * 0.5, y, w, 3.0), Color(0.0, 0.0, 0.0, 0.55))
		draw_rect(Rect2(-w * 0.5, y, w * clampf(hp / max_hp, 0.0, 1.0), 3.0), Color("#ff6b6b"))
