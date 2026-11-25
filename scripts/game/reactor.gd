extends Node2D
class_name Reactor
## The reactor is the visual focal point, the defence objective and the turret.
## The range ring is drawn from the exact gameplay range value.

var game
var hp := 100.0
var max_hp := 100.0
var radius := 42.0
var range_px := 300.0
var damage := 9.0
var interval := 0.58
var regen := 0.0
var cooldown := 0.0
var aim := Vector2.RIGHT
var flash := 0.0
var pulse := 0.0
var target: Enemy = null

var destroyed := false
var destroy_t := 0.0

var _muzzle := 0.0

const AIM_TOLERANCE := 0.10
const TURN_RATE := 20.0


func tick(dt: float, enemies: Array) -> void:
	pulse += dt * 2.0
	flash = maxf(0.0, flash - dt * 2.5)
	_muzzle = maxf(0.0, _muzzle - dt * 7.0)
	cooldown -= dt

	if target != null and (not is_instance_valid(target) or target.dead or position.distance_to(target.position) > range_px):
		target = null
	if target == null:
		target = _nearest(enemies)

	if target != null:
		var dir := (target.position - position).normalized()
		# A target exactly behind the barrel makes lerp() collapse onto itself;
		# nudge the aim sideways so the turret can swing around.
		if aim.dot(dir) < -0.999:
			aim = aim.rotated(0.05)
		aim = aim.lerp(dir, minf(1.0, dt * TURN_RATE))
		if aim.length() < 0.01:
			aim = dir
		aim = aim.normalized()
		# Never fire while the barrel is still swinging across a wide arc.
		if cooldown <= 0.0 and is_aligned(aim, dir):
			_fire()
	queue_redraw()


static func is_aligned(aim: Vector2, dir: Vector2, tol := AIM_TOLERANCE) -> bool:
	return aim.angle_to(dir) <= tol


func tick_destruction(dt: float) -> void:
	destroy_t += dt
	flash = maxf(0.0, flash - dt * 1.5)
	_muzzle = 0.0
	queue_redraw()


func begin_destruction() -> void:
	destroyed = true
	destroy_t = 0.0
	target = null
	queue_redraw()


func reset_destruction() -> void:
	destroyed = false
	destroy_t = 0.0
	queue_redraw()


func _nearest(enemies: Array) -> Enemy:
	var best: Enemy = null
	var best_d := INF
	var r2 := range_px * range_px
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var d: float = position.distance_squared_to(e.position)
		if d <= r2 and d < best_d:
			best_d = d
			best = e
	return best


func _fire() -> void:
	cooldown = interval
	_muzzle = 1.0
	var muzzle := position + aim * (radius + 9.0)
	game.bullets.fire_player(muzzle, aim, damage)
	Snd.play("shoot", 0.06)


func _octagon(r: float, start := PI / 8.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 8:
		var a := start + TAU * float(i) / 8.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


func _draw() -> void:
	if destroyed:
		var t := clampf(destroy_t / 0.9, 0.0, 1.0)
		var fade := 1.0 - t
		draw_circle(Vector2.ZERO, radius * (2.2 + 4.5 * t), Color(1.0, 0.82, 0.29, 0.22 * fade))
		draw_circle(Vector2.ZERO, radius * (1.6 + 2.6 * t), Color(1.0, 0.97, 0.82, 0.30 * fade))
		draw_arc(Vector2.ZERO, radius * (1.0 + 4.2 * t), 0.0, TAU, 64, Color(1.0, 0.82, 0.29, 0.75 * fade), 4.0 * fade + 1.0, true)
		if t < 0.7:
			var body := _octagon(radius * (1.0 + 0.25 * t))
			draw_colored_polygon(body, Color(0.23, 0.18, 0.06, fade))
			var outline := body.duplicate()
			outline.append(body[0])
			draw_polyline(outline, Color(1.0, 0.82, 0.29, 0.7 * fade), 2.4, true)
		else:
			draw_arc(Vector2.ZERO, radius * 0.9, 0.0, TAU, 24, Color(0.35, 0.3, 0.2, 0.5), 2.0, true)
		return

	# --- attack range (exact gameplay radius) ---
	draw_circle(Vector2.ZERO, range_px, Color(1.0, 0.82, 0.29, 0.035))
	draw_arc(Vector2.ZERO, range_px, 0.0, TAU, 128, Color(1.0, 0.82, 0.29, 0.16), 1.5, true)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI / 4.0
		var p0 := Vector2(cos(a), sin(a)) * (range_px - 7.0)
		var p1 := Vector2(cos(a), sin(a)) * (range_px + 7.0)
		draw_line(p0, p1, Color(1.0, 0.82, 0.29, 0.22), 1.5, true)

	# --- glow / pulse ---
	var breathe := 0.5 + 0.5 * sin(pulse)
	draw_circle(Vector2.ZERO, radius * (1.9 + 0.12 * breathe), Color(1.0, 0.82, 0.29, 0.05))
	draw_circle(Vector2.ZERO, radius * 1.45, Color(1.0, 0.82, 0.29, 0.07))
	var ring_t := fmod(pulse * 0.35, 1.0)
	draw_arc(Vector2.ZERO, radius * (1.05 + ring_t * 0.7), 0.0, TAU, 40, Color(1.0, 0.82, 0.29, 0.16 * (1.0 - ring_t)), 1.5, true)

	# --- body ---
	var body := _octagon(radius)
	draw_colored_polygon(body, Color("#3a2f10"))
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, Color(1.0, 0.82, 0.29, 0.85), 2.4, true)

	var inner := _octagon(radius * 0.66)
	draw_colored_polygon(inner, Color(1.0, 0.82, 0.29, 0.18))
	var core := _octagon(radius * 0.40)
	draw_colored_polygon(core, Color(1.0, 0.86, 0.42, 0.55 + 0.35 * breathe))
	draw_circle(Vector2.ZERO, radius * 0.16, Color(1.0, 0.97, 0.82, 0.95))

	# --- turret barrel ---
	var tip := aim * (radius + 10.0)
	draw_line(aim * (radius * 0.35), tip, Color("#101722"), 9.0, true)
	draw_line(aim * (radius * 0.35), tip, Color(1.0, 0.82, 0.29), 4.0, true)
	draw_circle(tip, 4.5 + 4.0 * _muzzle, Color(1.0, 0.95, 0.75, 0.9))

	# --- hp arc ---
	var frac := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var hp_col := Color("#46d9d2").lerp(Color("#ff5a5f"), 1.0 - frac)
	draw_arc(Vector2.ZERO, radius + 9.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 64, hp_col, 3.0, true)

	if flash > 0.0:
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.45, 0.45, 0.45 * flash))
