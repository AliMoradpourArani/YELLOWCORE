extends Node2D
class_name BulletLayer
## One node draws and simulates every bullet — no per-shot node allocation.
## Collision is a cheap circle distance check, which is plenty for this scale.

var game
var arena := Rect2()
var bullets: Array = []


func fire_player(pos: Vector2, dir: Vector2, dmg: float) -> void:
	bullets.append({
		"p": pos, "v": dir * Balance.BULLET_SPEED, "dmg": dmg,
		"r": Balance.BULLET_RADIUS, "friendly": true, "life": 2.2, "trail": [],
	})


func fire_enemy(pos: Vector2, dir: Vector2, dmg: float, spd := 300.0) -> void:
	bullets.append({
		"p": pos, "v": dir * spd, "dmg": dmg,
		"r": 5.0, "friendly": false, "life": 4.0, "trail": [],
	})


func clear_all() -> void:
	bullets.clear()
	queue_redraw()


func tick(dt: float, enemies: Array, reactor_pos: Vector2, reactor_r: float) -> void:
	var bounds := arena.grow(80.0)
	var i := bullets.size() - 1
	while i >= 0:
		var b: Dictionary = bullets[i]
		var trail: Array = b["trail"]
		trail.append(b["p"])
		if trail.size() > 4:
			trail.pop_front()
		b["p"] = b["p"] + b["v"] * dt
		b["life"] = float(b["life"]) - dt
		var hit := false
		var bp: Vector2 = b["p"]
		if b["friendly"]:
			for e in enemies.duplicate():
				if not is_instance_valid(e) or e.dead:
					continue
				var reach: float = e.radius + float(b["r"])
				if bp.distance_squared_to(e.position) <= reach * reach:
					e.take_damage(float(b["dmg"]))
					if game != null:
						game.fx.burst(bp, Color("#ffe9a8"), 4, 2.8, "circle")
					hit = true
					break
		else:
			var cr: float = reactor_r + float(b["r"])
			if bp.distance_squared_to(reactor_pos) <= cr * cr:
				if game != null:
					game.damage_reactor(float(b["dmg"]))
					game.fx.ring(bp, Color("#ff5a5f"), 4.0, 20.0, 0.25, 2.0)
				hit = true
		if hit or float(b["life"]) <= 0.0 or not bounds.has_point(bp):
			bullets.remove_at(i)
		i -= 1
	queue_redraw()


func _draw() -> void:
	for b in bullets:
		var friendly: bool = b["friendly"]
		var col := Color("#ffd24a") if friendly else Color("#ff5a5f")
		var bp: Vector2 = b["p"]
		var trail: Array = b["trail"]
		for t in trail.size():
			var tp: Vector2 = trail[t]
			var a := float(t + 1) / float(trail.size() + 1)
			draw_circle(tp, float(b["r"]) * (0.4 + 0.5 * a), Color(col.r, col.g, col.b, 0.10 + 0.16 * a))
		draw_circle(bp, float(b["r"]), col)
		draw_circle(bp, float(b["r"]) * 0.45, Color(1.0, 1.0, 1.0, 0.9))
