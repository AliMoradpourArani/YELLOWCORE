extends Node2D
class_name Reactor
## The reactor is the visual focal point, the defence objective and the turret.
## The range ring is drawn from the exact gameplay range value.
##
## Aiming: the barrel points at the centre of the densest enemy group inside
## range, not at whichever single enemy happens to be first in the list. That
## keeps the turret from flipping between targets, and the alignment test uses
## the target's angular size so point-blank enemies are still hit.

var game
var world_scale := 1.0
var hp := 100.0
var max_hp := 100.0
var radius := 30.0
var range_px := 300.0
var damage := 5.0
var interval := 1.0
var crit_chance := 0.06
var regen := 0.0
var cooldown := 0.0
var aim := Vector2.RIGHT
var flash := 0.0
var pulse := 0.0
var target: Enemy = null
## Point the barrel is currently tracking (group centre or target centre).
var aim_point := Vector2.ZERO

var destroyed := false
var destroy_t := 0.0

var _muzzle := 0.0
var _recoil := 0.0
var _nova_cd := 2.0
var _nova_phase := 0.0
var _retarget_cd := 0.0
var _enemies: Array = []

## The barrel is drawn from the hub to `radius + MUZZLE_LEN * world_scale`; the projectile must
## leave from that exact point, and the aim test must be measured there too.
const MUZZLE_LEN := 9.0
const AIM_TOLERANCE := 0.02
const TURN_RATE := 28.0
const RETARGET_INTERVAL := 0.45


func muzzle_position() -> Vector2:
	return position + aim * (radius + MUZZLE_LEN * world_scale)


## Direction from the reactor center to a point.
func barrel_dir_to(point: Vector2) -> Vector2:
	var d := point - position
	return d.normalized() if d.length_squared() > 0.0001 else aim


## Stable aiming direction from the center of the reactor.
func _desired_dir(point: Vector2) -> Vector2:
	var from_center := point - position
	return from_center.normalized() if from_center.length_squared() > 0.0001 else aim


func aim_error() -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	return absf(aim.angle_to(_desired_dir(target.position)))


func tick(dt: float, enemies: Array) -> void:
	_enemies = enemies
	pulse += dt * 2.0
	flash = maxf(0.0, flash - dt * 2.5)
	_muzzle = maxf(0.0, _muzzle - dt * 7.0)
	_recoil = maxf(0.0, _recoil - dt * 8.0)
	cooldown = maxf(cooldown - dt, -interval * 0.5)
	_retarget_cd -= dt

	var nova_lvl := Save.card_level("nova")
	if nova_lvl > 0:
		_nova_cd -= dt
		if _nova_cd <= 0.0 and not enemies.is_empty():
			_fire_nova(nova_lvl)

	# Keep focusing the locked enemy until it is destroyed or leaves turret range
	# so the core eliminates enemies cleanly one by one without directional jitter.
	if target != null and (not is_instance_valid(target) or target.dead or position.distance_to(target.position) > range_px + target.radius):
		target = null

	if target == null:
		target = _closest_in_range(enemies)
		_retarget_cd = RETARGET_INTERVAL
	elif _retarget_cd <= 0.0:
		_retarget_cd = RETARGET_INTERVAL
		var cur_d := position.distance_to(target.position)
		# Only switch early if our locked target is still far out while another
		# enemy has entered urgent close-threat range.
		if cur_d > radius + 54.0 * world_scale:
			var urgent := _closest_in_range(enemies)
			if urgent != null and urgent != target and position.distance_to(urgent.position) <= radius + 42.0 * world_scale:
				target = urgent

	if target != null:
		aim_point = target.position
		var desired := _desired_dir(aim_point)
		var cur_angle := aim.angle()
		var des_angle := desired.angle()
		var new_angle := rotate_toward(cur_angle, des_angle, TURN_RATE * dt)
		aim = Vector2.from_angle(new_angle)
		if cooldown <= 0.0 and _can_fire(aim_point, target, enemies):
			_fire()
			if cooldown <= 0.0 and _can_fire(aim_point, target, enemies):
				_fire()
	queue_redraw()


func _closest_in_range(enemies: Array) -> Enemy:
	var best: Enemy = null
	var best_d2 := INF
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var max_r: float = range_px + e.radius
		var d2 := position.distance_squared_to(e.position)
		if d2 <= max_r * max_r and d2 < best_d2:
			best_d2 = d2
			best = e
	return best


## Firing test: barrel must be cleanly aligned toward the locked target and cross an enemy.
func _can_fire(point: Vector2, tgt: Enemy, enemies: Array) -> bool:
	var tol := _tolerance(tgt, muzzle_position())
	var dir_to_target := _desired_dir(point)
	if not is_aligned(aim, dir_to_target, tol):
		return false
	return _ray_hits(point, enemies)


func _tolerance(tgt: Enemy, _muzzle: Vector2) -> float:
	var d := position.distance_to(tgt.position)
	var angular := asin(clampf(tgt.radius / maxf(d, 1.0), 0.0, 0.92))
	return maxf(AIM_TOLERANCE * 2.0, angular * 0.95)


## True when a shot from the reactor along aim crosses at least one enemy.
func _ray_hits(_point: Vector2, enemies: Array) -> bool:
	var from := position
	var to := from + aim * (range_px + 60.0)
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		if BulletLayer.segment_hits_circle(from, to, e.position, e.radius + Balance.BULLET_RADIUS + 2.0):
			return true
	return false


func _aim_point(tgt: Enemy, _enemies: Array) -> Vector2:
	return tgt.position


static func is_aligned(aim_dir: Vector2, dir: Vector2, tol := AIM_TOLERANCE) -> bool:
	return absf(aim_dir.angle_to(dir)) <= tol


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
	target = null
	queue_redraw()


func _fire() -> void:
	cooldown += interval
	_muzzle = 1.0
	_recoil = 1.0
	var muzzle := muzzle_position()
	var is_crit := randf() < crit_chance
	var dmg := damage * (Balance.CRIT_MULT if is_crit else 1.0)
	# The projectile always leaves along the drawn barrel direction.
	game.bullets.fire_player(muzzle, aim, dmg, is_crit)
	var dual_lvl := Save.card_level("dual_barrel")
	if dual_lvl > 0 and dual_lvl < Balance.CARD_DUAL_MULT.size():
		var rear_dir := -aim
		var rear_muzzle := position + rear_dir * (radius + MUZZLE_LEN * 0.9 * world_scale)
		game.bullets.fire_player(rear_muzzle, rear_dir, dmg * float(Balance.CARD_DUAL_MULT[dual_lvl]), is_crit)
	Snd.play("shoot", 0.06)


func _fire_nova(lvl: int) -> void:
	var idx := clampi(lvl, 1, Balance.CARD_NOVA_COOLDOWN.size() - 1)
	_nova_cd = float(Balance.CARD_NOVA_COOLDOWN[idx])
	_nova_phase += 0.25
	var bolts := int(Balance.CARD_NOVA_BOLTS[idx])
	var dmg := damage * Balance.CARD_NOVA_DMG_MULT
	for i in bolts:
		var a := _nova_phase + TAU * float(i) / float(bolts)
		var d := Vector2(cos(a), sin(a))
		game.bullets.fire_player(position + d * (radius + 6.0 * world_scale), d, dmg, false, true)
	if game != null and game.fx != null:
		game.fx.ring(position, Color("#46d9d2"), radius * 0.9, range_px * 0.72, 0.42, 3.2)
		game.fx.ring(position, UITheme.YELLOW, radius * 0.8, radius * 2.5, 0.28, 2.2)
		game.fx.burst(position, Color("#46d9d2"), 12, 3.6, "shard")
	Snd.play("emp", 0.14)


func _tower_poly(r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := -PI * 0.5 + TAU * float(i) / 6.0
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
			var body := _tower_poly(radius * (1.0 + 0.25 * t))
			draw_colored_polygon(body, Color(0.23, 0.18, 0.06, fade))
			var outline := body.duplicate()
			outline.append(body[0])
			draw_polyline(outline, Color(1.0, 0.82, 0.29, 0.7 * fade), 2.4, true)
		else:
			draw_arc(Vector2.ZERO, radius * 0.9, 0.0, TAU, 24, Color(0.35, 0.3, 0.2, 0.5), 2.0, true)
		return

	# --- attack range (The Tower precision dashed perimeter + reticle ticks) ---
	var segs := 48
	for i in segs:
		if i % 2 == 0:
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			draw_arc(Vector2.ZERO, range_px, a0, a1, 3, Color(0.28, 0.85, 0.82, 0.36), 1.3, true)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI / 4.0
		var p0 := Vector2(cos(a), sin(a)) * (range_px - 5.0)
		var p1 := Vector2(cos(a), sin(a)) * (range_px + 5.0)
		draw_line(p0, p1, Color(1.0, 0.82, 0.29, 0.42), 1.3, true)

	# --- 1. HEALTH BAR LAYER (drawn around hexagon core, behind pipe) ---
	var hp_r := radius + 4.5
	draw_arc(Vector2.ZERO, hp_r, 0.0, TAU, 48, Color("#0b121e"), 3.2, true)
	var frac := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var hp_col := Color("#46d9d2").lerp(Color("#ff5a5f"), 1.0 - frac)
	if frac > 0.0:
		draw_arc(Vector2.ZERO, hp_r, -PI * 0.5, -PI * 0.5 + TAU * frac, 48, hp_col, 3.2, true)

	# --- 2. HEXAGON TOWER CORE (The Tower iconic geometry) ---
	var breathe := 0.5 + 0.5 * sin(pulse)
	var body := _tower_poly(radius)
	draw_colored_polygon(body, Color("#0c1524"))
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, Color(0.32, 0.92, 0.90, 0.92), 2.1, true)

	var inner := _tower_poly(radius * 0.62)
	var inner_out := inner.duplicate()
	inner_out.append(inner[0])
	draw_colored_polygon(inner, Color(1.0, 0.82, 0.29, 0.16))
	draw_polyline(inner_out, Color(1.0, 0.82, 0.29, 0.55 + 0.25 * breathe), 1.4, true)
	draw_circle(Vector2.ZERO, radius * 0.18, Color(1.0, 0.88, 0.48, 0.95))

	# --- Shooter Circle aura telegraph ---
	if Save.card_level("nova") > 0 and _nova_cd < 0.75:
		var charge_t := 1.0 - clampf(_nova_cd / 0.75, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius + 9.0 + 4.0 * charge_t, 0.0, TAU, 36, Color(0.28, 0.85, 0.96, 0.25 + 0.5 * charge_t), 2.0, true)

	# --- 3. CORE PIPE / TURRET BARREL (drawn IN FRONT OF the health bar and body) ---
	var ws := world_scale
	var kick := _recoil * 3.0 * ws
	var tip := aim * (radius + MUZZLE_LEN * ws - kick)
	var barrel_base := aim * (radius * 0.20)
	var lw := clampf(sqrt(ws), 0.85, 2.0)
	if Save.card_level("dual_barrel") > 0:
		var rear_tip := -aim * (radius + MUZZLE_LEN * 0.9 * ws - kick * 0.7)
		var rear_base := -aim * (radius * 0.20)
		draw_line(rear_base, rear_tip, Color("#080d16"), 6.8 * lw, true)
		draw_line(rear_base, rear_tip, Color("#46d9d2"), 3.2 * lw, true)
		draw_circle(rear_tip, (2.6 + 2.5 * _muzzle) * lw, Color(0.55, 0.96, 1.0, 0.95))
	# Turret barrel dark outline
	draw_line(barrel_base, tip, Color("#080d16"), 7.5 * lw, true)
	# Core pipe main line
	draw_line(barrel_base, tip, Color(1.0, 0.82, 0.29), 3.8 * lw, true)
	# Turret pivot / hub in center
	draw_circle(barrel_base, 4.6 * lw, Color("#080d16"))
	draw_circle(barrel_base, 3.2 * lw, Color(1.0, 0.82, 0.29))
	# Muzzle tip
	draw_circle(tip, (3.2 + 3.0 * _muzzle) * lw, Color(1.0, 0.96, 0.80, 0.95))

	if flash > 0.0:
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.45, 0.45, 0.45 * flash))
