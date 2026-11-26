extends Node2D
class_name Enemy
## Shared enemy implementation for every shape and boss. Visuals are procedural
## and isolated in _draw(), so sprites can replace them later without touching
## behaviour.
##
## Shape rules:
##   square   — walks straight in and body-checks the core (unchanged).
##   circle   — flanks around the core (90° or 180°) before closing in; the
##              circle boss performs the manoeuvre twice.
##   triangle — ranged. It only fires after entering the turret's range, and
##              each triangle picks its own firing distance inside that range.
##   pentagon — carries a shield with its own hit points. The body cannot be
##              damaged until the shield is destroyed.

var game
var type_id := "red"
var display_name := ""
var shape := "square"
var color := Color.RED
var radius := 16.0
var base_radius := 16.0
var hp := 10.0
var max_hp := 10.0
var speed := 50.0
var base_speed := 50.0
var stop_frac := 0.65
var flank_trigger_frac := 0.85
var damage := 5.0
var attack_interval := 1.0
var attack_timer := 0.0
var resist := 0.0
var mass := 1.0
var reward := 3
var scrap_value := 1
var score_value := 10
var age := 0.0
var heat_stacks := 0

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
var shield_hp := 0.0
var shield_max := 0.0

# --- circle flanking & boss agility ----------------------------------------
var flank_uses := 0
var flank_trigger := 0.0
var flank_left := 0.0
var flank_radius := 0.0
var flank_sign := 1.0
var flank_cd := 0.0
var spin_angle := 0.0
var _dodge_counter := 0
var _dodge_dash_t := 0.0
var _dodge_cd := 0.0
var _dodge_vel := Vector2.ZERO

var flash := 0.0
var dead := false
var _phase := 0.0

## Where the enemy stood before its latest tick. Bullets sweep in the enemy's
## own frame, so this is what stops a fast enemy from sliding past a shot.
var prev_pos := Vector2.ZERO
var _prev_valid := false


func _ready() -> void:
	prev_pos = position
	_prev_valid = true


func motion_from() -> Vector2:
	return prev_pos if _prev_valid else position


func setup(spec: Dictionary, g) -> void:
	game = g
	type_id = str(spec.get("id", "red"))
	display_name = str(spec.get("name", ""))
	shape = str(spec.get("shape", "square"))
	color = spec.get("color", Color.RED)
	base_radius = float(spec.get("radius", spec.get("size", 16.0)))
	base_speed = float(spec.get("speed", 50.0))
	var ws := _ws()
	radius = base_radius * ws
	hp = float(spec.get("hp", 10.0))
	max_hp = float(spec.get("max_hp", hp))
	speed = base_speed * ws
	damage = float(spec.get("damage", 5.0))
	attack_interval = float(spec.get("interval", 1.0))
	attack_timer = attack_interval * 0.6
	resist = float(spec.get("resist", 0.0))
	mass = float(spec.get("mass", 1.0))
	reward = int(spec.get("reward", 3))
	scrap_value = int(spec.get("scrap", 1))
	score_value = int(spec.get("score", 10))
	age = 0.0
	heat_stacks = 0
	is_boss = bool(spec.get("is_boss", false))
	ranged = bool(spec.get("ranged", false))
	shoot_interval = float(spec.get("shoot", 2.0))
	shot_timer = shoot_interval * 0.55
	shot_damage = float(spec.get("shot_damage", damage * 0.8))
	volley = int(spec.get("volley", 1))
	shield = bool(spec.get("shield", false))
	shield_max = float(spec.get("shield_hp", 0.0))
	if shield and shield_max <= 0.0:
		shield_max = maxf(30.0, hp * 0.45)
	shield_hp = shield_max
	shield_on = shield
	_phase = randf() * TAU
	spin_angle = _phase
	_dodge_counter = 0
	_dodge_dash_t = 0.0
	_dodge_cd = 0.0
	_dodge_vel = Vector2.ZERO

	if ranged:
		var rr := _core_range()
		stop_frac = randf_range(Balance.TRIANGLE_STOP_MIN_FRAC, Balance.TRIANGLE_STOP_MAX_FRAC)
		if spec.has("stop_frac"):
			stop_frac = float(spec["stop_frac"])
		# Always strictly inside the turret's range: a triangle that stops
		# outside it could never be shot, and could never legally fire either.
		stop_dist = clampf(rr * stop_frac, 36.0 * ws, rr * 0.90)
	elif shape == "circle":
		flank_uses = 2 if is_boss else 1
		flank_trigger_frac = Balance.CIRCLE_BOSS_TRIGGER_FRAC if is_boss else Balance.CIRCLE_FLANK_TRIGGER_FRAC
		flank_trigger = _core_range() * flank_trigger_frac

	if is_boss and display_name == "":
		display_name = "رئیس"


func _ws() -> float:
	if game != null and game.get("world_scale") != null:
		return maxf(0.5, float(game.get("world_scale")))
	return 1.0


func sync_scale(ws: float) -> void:
	radius = base_radius * ws
	speed = base_speed * ws
	var rr := _core_range()
	if ranged:
		stop_dist = clampf(rr * stop_frac, 36.0 * ws, rr * 0.90)
	elif shape == "circle":
		flank_trigger = rr * flank_trigger_frac
	queue_redraw()


func _core_range() -> float:
	if game != null and is_instance_valid(game.reactor):
		return maxf(60.0, float(game.reactor.range_px))
	return 220.0


func shield_frac() -> float:
	if not shield_on or shield_max <= 0.0:
		return 0.0
	return clampf(shield_hp / shield_max, 0.0, 1.0)


func tick(dt: float) -> void:
	if dead:
		return
	prev_pos = position
	_prev_valid = true
	age += dt
	flash = maxf(0.0, flash - dt * 3.5)
	_dodge_dash_t = maxf(0.0, _dodge_dash_t - dt)
	_dodge_cd = maxf(0.0, _dodge_cd - dt)
	if shape == "circle":
		var spin_rate := 8.5 if _dodge_dash_t > 0.0 else (3.4 if is_boss else 1.8)
		spin_angle += spin_rate * dt

	var to_reactor: Vector2 = game.reactor.position - position
	var dist := to_reactor.length()
	var dir := to_reactor.normalized() if dist > 0.01 else Vector2.RIGHT

	if _dodge_dash_t > 0.0:
		position = _clamp_to_arena(position + _dodge_vel * dt, radius + 4.0)

	if shape == "circle" and _tick_flank(dt, dist):
		queue_redraw()
		return

	if ranged:
		shot_timer -= dt
		telegraph = 0.0
		var in_range := dist <= _core_range()
		if dist > stop_dist:
			position += dir * speed * dt
		elif shot_timer <= 0.42 and shot_timer > 0.0:
			telegraph = shot_timer / 0.42
		if shot_timer <= 0.0 and in_range:
			_fire(dir)
			shot_timer = shoot_interval
	else:
		var contact: float = game.reactor.radius + radius * 0.85
		if dist > contact:
			var move := dir * speed * dt
			if shape == "circle" and is_boss:
				# Agile circular boss weaves subtly laterally while approaching and rotating
				var perp := Vector2(-dir.y, dir.x)
				move += perp * sin(age * 4.2 + _phase) * speed * 0.28 * dt
			position += move
		else:
			attack_timer -= dt
			if attack_timer <= 0.0:
				attack_timer = attack_interval
				var mult := minf(1.0 + float(heat_stacks) * Balance.ENEMY_HEATUP_STEP, 1.0 + Balance.ENEMY_HEATUP_MAX)
				heat_stacks += 1
				game.damage_reactor(damage * mult, self)
				game.fx.ring(position, color, radius * 0.8, radius * 1.8, 0.25, 2.0)
				Snd.play("hit", 0.06)
	queue_redraw()


## All circle enemies evade projectiles fired from the core via agile lateral
## movement: normal circles sidestep 1 in 3 shots (cooldown-gated), while the
## circle boss dodges 2 out of every 5 shots fired at it.
func try_dodge_bullet(b_pos: Vector2, b_dir: Vector2, b_r: float, bullet: Dictionary) -> bool:
	if dead or shape != "circle":
		return false
	if bool(bullet.get("evaded_circle", false)):
		return true
	if bool(bullet.get("dodge_checked", false)):
		return false
	var ws := _ws()
	# Forward collision corridor sensor checks if this projectile will hit us
	if not BulletLayer.segment_hits_circle(b_pos, b_pos + b_dir * (95.0 * ws), position, radius + b_r + 3.0 * ws):
		return false
	bullet["dodge_checked"] = true
	_dodge_counter += 1
	var should_dodge := false
	if is_boss:
		var slot := (_dodge_counter - 1) % 5
		should_dodge = (slot == 1 or slot == 3)
	else:
		if _dodge_cd <= 0.0 and ((_dodge_counter - 1) % 3 == 0):
			should_dodge = true
	if not should_dodge:
		return false
	# Agile perpendicular dodge movement out of the bullet's path
	var perp := Vector2(-b_dir.y, b_dir.x)
	var side := 1.0 if (_dodge_counter % 2 == 0) else -1.0
	var dodge_dist := radius + (16.0 if is_boss else 14.0) * ws
	var old_pos := position
	var cand_a := position + perp * (side * dodge_dist)
	var cand_b := position - perp * (side * dodge_dist)
	var chosen := cand_a
	var chosen_dir := perp * side
	if game != null:
		var arena_rect: Rect2 = game.arena
		if arena_rect.size.x > 0.0:
			var safe := arena_rect.grow(-radius - 6.0 * ws)
			if safe.size.x > 0.0 and safe.size.y > 0.0 and not safe.has_point(cand_a) and safe.has_point(cand_b):
				chosen = cand_b
				chosen_dir = -perp * side
	position = _clamp_to_arena(chosen, radius + 6.0 * ws)
	prev_pos = position
	_dodge_dash_t = 0.16 if is_boss else 0.12
	_dodge_vel = chosen_dir * speed * (2.6 if is_boss else 2.2)
	if not is_boss:
		_dodge_cd = Balance.CIRCLE_DODGE_COOLDOWN
	spin_angle += 0.9 if is_boss else 0.6
	bullet["evaded_circle"] = true
	if game != null and game.fx != null:
		game.fx.ring(old_pos, color, radius * 0.75, radius * 1.45, 0.24, 2.0)
	queue_redraw()
	return true


func _clamp_to_arena(p: Vector2, margin: float) -> Vector2:
	if game == null:
		return p
	var arena_rect: Rect2 = game.arena
	if arena_rect.size.x <= 0.0:
		return p
	var safe := arena_rect.grow(-margin)
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return p
	return Vector2(clampf(p.x, safe.position.x, safe.end.x), clampf(p.y, safe.position.y, safe.end.y))


func apply_knockback(b_dir: Vector2, base_px: float) -> void:
	if dead:
		return
	var scale := 0.15 if is_boss else 1.0
	var push := (base_px * scale) / maxf(mass, 0.5)
	position = _clamp_to_arena(position + b_dir * push, radius + 2.0)


## Orbit around the core for 90° or 180°. Returns true while the manoeuvre is
## driving the enemy, so normal approach movement is skipped.
func _tick_flank(dt: float, dist: float) -> bool:
	if game == null or game.reactor == null:
		return false
	if flank_left > 0.0:
		var orbit := maxf(flank_radius, 20.0)
		var step := minf(flank_left, (speed / orbit) * dt)
		var off: Vector2 = position - game.reactor.position
		position = game.reactor.position + off.rotated(flank_sign * step)
		flank_left -= step
		return true
	if flank_cd > 0.0:
		flank_cd -= dt
	if flank_uses > 0 and flank_cd <= 0.0 and dist <= flank_trigger:
		flank_left = PI * 0.5 if randf() < 0.5 else PI
		flank_sign = 1.0 if randf() < 0.5 else -1.0
		flank_radius = maxf(dist, 24.0)
		flank_uses -= 1
		flank_cd = Balance.CIRCLE_FLANK_COOLDOWN
		if game.fx != null:
			game.fx.ring(position, color, radius * 0.6, radius * 1.8, 0.3, 2.0)
		return true
	return false


func _fire(dir: Vector2) -> void:
	var spread := 0.13
	var ws := _ws()
	for i in volley:
		var a := (float(i) - float(volley - 1) * 0.5) * spread
		var d := dir.rotated(a)
		game.bullets.fire_enemy(position + d * (radius + 4.0 * ws), d, shot_damage, Balance.ENEMY_BULLET_SPEED * ws)
	game.fx.ring(position, color, radius, radius * 1.5, 0.2, 1.5)
	Snd.play("enemy_shoot", 0.05)


func take_damage(amount: float) -> void:
	if dead:
		return
	if shield_on:
		shield_hp = maxf(0.0, shield_hp - amount)
		flash = 1.0
		if shield_hp <= 0.0:
			shield_on = false
			_break_shield_fx()
		else:
			if game != null and game.fx != null:
				game.fx.ring(position, Color("#46d9d2"), radius + 3.0, radius + 9.0, 0.16, 1.4)
			Snd.play("hit", 0.06)
		queue_redraw()
		return
	var dmg := amount * (1.0 - resist)
	hp -= dmg
	flash = 1.0
	if hp <= 0.0:
		die()
	else:
		Snd.play("hit", 0.06)


func _break_shield_fx() -> void:
	if game != null and game.fx != null:
		game.fx.burst(position, Color("#46d9d2"), 12, 4.4, "shard")
		game.fx.ring(position, Color("#9ff6f2"), radius + 2.0, radius * 2.6, 0.4, 3.0)
	Snd.play("shield", 0.04)


func die() -> void:
	if dead:
		return
	dead = true
	if not is_boss and age >= Balance.SCRAP_DECAY_AGE and scrap_value > 1:
		scrap_value = maxi(1, int(floor(float(scrap_value) * 0.5)))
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
		draw_circle(Vector2.ZERO, radius * (1.55 + 0.12 * pulse), Color(col.r, col.g, col.b, 0.06 + 0.04 * pulse))
		draw_arc(Vector2.ZERO, radius * 1.24, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.32), 1.5, true)

	if shield_on:
		var sp := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		var frac := shield_frac()
		draw_arc(Vector2.ZERO, radius + 6.0, 0.0, TAU, 40, Color(0.27, 0.85, 0.82, 0.16), 4.0, true)
		draw_arc(Vector2.ZERO, radius + 6.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 40, Color(0.35, 0.95, 0.92, 0.55 + 0.30 * sp), 2.6, true)

	if shape == "circle":
		draw_circle(Vector2.ZERO, radius, col)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, col.lightened(0.45), 1.6, true)
		draw_circle(Vector2.ZERO, radius * 0.34, Color(col.lightened(0.35), 0.55))
		# Rotating gyro vanes show spin as circle enemies & the boss approach
		var blades := 3 if is_boss else 2
		for i in blades:
			var ba := spin_angle + TAU * float(i) / float(blades)
			draw_arc(Vector2.ZERO, radius * 0.68, ba, ba + (0.75 if is_boss else 0.55), 10, Color(col.lightened(0.6), 0.72), 2.0 if is_boss else 1.4, true)
		if flank_uses > 0:
			var a := spin_angle * 0.7 + _phase
			draw_arc(Vector2.ZERO, radius + 4.0, a, a + PI * 0.7, 12, Color(col.r, col.g, col.b, 0.55), 1.6, true)
	else:
		var pts := _polygon()
		draw_colored_polygon(pts, col)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, col.lightened(0.45), 1.6, true)
		draw_circle(Vector2.ZERO, radius * 0.24, Color(col.darkened(0.35), 0.75))

	if telegraph > 0.0:
		draw_arc(Vector2.ZERO, radius + 9.0 + (1.0 - telegraph) * 12.0, 0.0, TAU, 28, Color(1.0, 0.45, 0.35, 0.35 + 0.5 * telegraph), 2.0, true)

	if not is_boss and hp < max_hp:
		var w := radius * 2.0
		var y := -radius - 8.0
		draw_rect(Rect2(-w * 0.5, y, w, 2.6), Color(0.0, 0.0, 0.0, 0.55))
		draw_rect(Rect2(-w * 0.5, y, w * clampf(hp / max_hp, 0.0, 1.0), 2.6), Color("#ff6b6b"))
