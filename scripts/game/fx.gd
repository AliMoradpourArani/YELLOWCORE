extends Node2D
class_name FxLayer
## Pooled, allocation-light 2D particles: fragments, rings and flashes drawn in
## a single canvas item. No node is created per death effect.

var parts: Array = []
var rings: Array = []

const MAX_PARTS := 420
const MAX_RINGS := 90


func burst(pos: Vector2, color: Color, count: int, size: float, kind: String) -> void:
	var room := MAX_PARTS - parts.size()
	if room <= 0:
		return
	count = mini(count, room)
	for i in count:
		var a := randf() * TAU
		var spd := randf_range(45.0, 165.0)
		parts.append({
			"p": pos, "v": Vector2(cos(a), sin(a)) * spd,
			"life": randf_range(0.22, 0.5), "max": 0.5,
			"c": color, "s": size * randf_range(0.6, 1.35), "k": kind,
			"rot": randf() * TAU, "spin": randf_range(-7.0, 7.0),
		})
	queue_redraw()


func ring(pos: Vector2, color: Color, r0: float, r1: float, dur: float, width: float) -> void:
	if rings.size() >= MAX_RINGS:
		rings.remove_at(0)
	rings.append({"p": pos, "c": color, "r0": r0, "r1": r1, "life": dur, "max": dur, "w": width})
	queue_redraw()


func tick(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var p: Dictionary = parts[i]
		p["life"] = float(p["life"]) - dt
		if float(p["life"]) <= 0.0:
			parts.remove_at(i)
		else:
			p["p"] = p["p"] + p["v"] * dt
			p["v"] = p["v"] * maxf(0.0, 1.0 - 3.2 * dt)
			p["rot"] = float(p["rot"]) + float(p["spin"]) * dt
		i -= 1
	i = rings.size() - 1
	while i >= 0:
		var r: Dictionary = rings[i]
		r["life"] = float(r["life"]) - dt
		if float(r["life"]) <= 0.0:
			rings.remove_at(i)
		i -= 1
	queue_redraw()


func clear_all() -> void:
	parts.clear()
	rings.clear()
	queue_redraw()


func _shape_points(pos: Vector2, size: float, rot: float, sides: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		var a := rot + TAU * float(i) / float(sides)
		pts.append(pos + Vector2(cos(a), sin(a)) * size)
	return pts


func _draw() -> void:
	for p in parts:
		var t: float = clampf(float(p["life"]) / float(p["max"]), 0.0, 1.0)
		var col: Color = p["c"]
		col.a *= t
		var s: float = float(p["s"]) * (0.45 + 0.55 * t)
		var pos: Vector2 = p["p"]
		var rot: float = p["rot"]
		match String(p["k"]):
			"circle":
				draw_circle(pos, s * 0.75, col)
			"tri":
				draw_colored_polygon(_shape_points(pos, s, rot, 3), col)
			"shard":
				draw_colored_polygon(_shape_points(pos, s, rot, 4), col)
			_:
				draw_rect(Rect2(pos - Vector2(s, s) * 0.5, Vector2(s, s)), col)
	for r in rings:
		var t: float = 1.0 - clampf(float(r["life"]) / float(r["max"]), 0.0, 1.0)
		var col: Color = r["c"]
		col.a *= (1.0 - t) * 0.9
		var rad := lerpf(float(r["r0"]), float(r["r1"]), t)
		draw_arc(r["p"], rad, 0.0, TAU, 44, col, float(r["w"]), true)
