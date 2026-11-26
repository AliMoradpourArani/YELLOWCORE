extends Node2D
class_name BulletLayer
## One node draws and simulates every bullet — no per-shot node allocation.
## Collision is a swept segment test, so a fast bullet can never tunnel through
## a small enemy between two frames (the old point check could).

var game
var arena := Rect2()
var world_scale := 1.0
var bullets: Array = []


func fire_player(pos: Vector2, dir: Vector2, dmg: float, crit := false, nova := false, can_ricochet := true) -> void:
	var ric_lvl := Save.card_level("ricochet") if can_ricochet else 0
	var do_ric := ric_lvl > 0 and ric_lvl < Balance.CARD_RICOCHET_CHANCE.size() and randf() < float(Balance.CARD_RICOCHET_CHANCE[ric_lvl])
	bullets.append({
		"p": pos, "v": dir * (Balance.BULLET_SPEED * world_scale), "dmg": dmg,
		"r": (Balance.BULLET_RADIUS * world_scale) * (1.25 if crit else (0.9 if nova else 1.0)),
		"friendly": true, "crit": crit, "nova": nova, "ricochet": do_ric,
		"life": 2.2, "trail": [],
	})


func fire_enemy(pos: Vector2, dir: Vector2, dmg: float, spd := 300.0) -> void:
	bullets.append({
		"p": pos, "v": dir * spd, "dmg": dmg,
		"r": 4.0 * world_scale, "friendly": false, "life": 4.0, "trail": [],
	})


func clear_all() -> void:
	bullets.clear()
	queue_redraw()


func tick(dt: float, enemies: Array, reactor_pos: Vector2, reactor_r: float) -> void:
	if bullets.is_empty():
		return
	var bounds := arena.grow(80.0 * world_scale)
	var i := bullets.size() - 1
	while i >= 0:
		var b: Dictionary = bullets[i]
		var prev: Vector2 = b["p"]
		var trail: Array = b["trail"]
		trail.append(prev)
		if trail.size() > Balance.trail_len():
			trail.pop_front()
		var next: Vector2 = prev + b["v"] * dt
		b["p"] = next
		b["life"] = float(b["life"]) - dt
		var hit := false
		if b["friendly"]:
			var bdir := (b["v"] as Vector2).normalized()
			for idx in enemies.size():
				var e: Enemy = enemies[idx]
				if not is_instance_valid(e) or e.dead:
					continue
				if e.has_method("try_dodge_bullet") and e.try_dodge_bullet(prev, bdir, float(b["r"]), b):
					continue
				var reach: float = e.radius + float(b["r"])
				# Sweep in the enemy's own frame: the enemy moved too, so testing
				# the relative path is what makes crossing shots land.
				var from: Vector2 = prev - e.motion_from()
				var to: Vector2 = next - e.position
				if segment_hits_circle(from, to, Vector2.ZERO, reach):
					var is_crit := bool(b.get("crit", false))
					var is_nova := bool(b.get("nova", false))
					e.take_damage(float(b["dmg"]))
					if not e.dead and e.has_method("apply_knockback"):
						e.apply_knockback(bdir, Balance.KNOCKBACK_PX * world_scale)
					if bool(b.get("ricochet", false)):
						_try_ricochet(e, enemies, float(b["dmg"]) * Balance.CARD_RICOCHET_MULT)
					if game != null:
						if game.has_method("award_hit_charge"):
							game.award_hit_charge(e.position)
						var fx_col := Color("#46d9d2") if is_nova else (Color("#ffd24a") if is_crit else Color("#ffe9a8"))
						game.fx.burst(e.position, fx_col, 8 if is_crit else 4, 4.0 if is_crit else 2.8, "shard" if (is_crit or is_nova) else "circle")
						if is_crit:
							game.fx.pop_text(e.position, "×۲!", Color("#ffd24a"), 13)
					hit = true
					break
		else:
			if segment_hits_circle(prev, next, reactor_pos, reactor_r + float(b["r"])):
				if game != null:
					game.damage_reactor(float(b["dmg"]))
					game.fx.ring(next, Color("#ff5a5f"), 4.0, 20.0, 0.25, 2.0)
				hit = true
		if hit or float(b["life"]) <= 0.0 or not bounds.has_point(next):
			bullets[i] = bullets[bullets.size() - 1]
			bullets.pop_back()
		i -= 1
	queue_redraw()


## True when the segment `a`–`b` comes within `r` of `center` at any point.
static func segment_hits_circle(a: Vector2, b: Vector2, center: Vector2, r: float) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(center, a, b)
	return closest.distance_squared_to(center) <= r * r


func _try_ricochet(hit_enemy: Enemy, enemies: Array, dmg: float) -> void:
	var best: Enemy = null
	var rr := 165.0 * world_scale
	var best_d2 := rr * rr
	for other in enemies:
		if not is_instance_valid(other) or other.dead or other == hit_enemy:
			continue
		var d2 := hit_enemy.position.distance_squared_to(other.position)
		if d2 < best_d2:
			best_d2 = d2
			best = other
	if best != null:
		var dir := (best.position - hit_enemy.position).normalized()
		fire_player(hit_enemy.position + dir * (6.0 * world_scale), dir, dmg, false, false, false)
		if game != null and game.fx != null:
			game.fx.ring(hit_enemy.position, Color("#46d9d2"), 4.0 * world_scale, 18.0 * world_scale, 0.2, 1.8)


func _draw() -> void:
	for b in bullets:
		var friendly: bool = b["friendly"]
		var is_crit: bool = bool(b.get("crit", false))
		var is_nova: bool = bool(b.get("nova", false))
		var col := (Color("#46d9d2") if is_nova else (Color("#ff9a3d") if is_crit else Color("#ffd24a"))) if friendly else Color("#ff5a5f")
		var bp: Vector2 = b["p"]
		var trail: Array = b["trail"]
		for t in trail.size():
			var tp: Vector2 = trail[t]
			var a := float(t + 1) / float(trail.size() + 1)
			draw_circle(tp, float(b["r"]) * (0.4 + 0.5 * a), Color(col.r, col.g, col.b, 0.10 + 0.16 * a))
		draw_circle(bp, float(b["r"]), col)
		draw_circle(bp, float(b["r"]) * 0.45, Color(1.0, 1.0, 1.0, 0.95))
