extends Control
class_name GeometryIcon
## Tiny procedural glyphs used for cards and upgrade rows (no art assets).

var kind := "octagon"
var color := UITheme.YELLOW
var weight := 2.5


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(52, 52)
	resized.connect(queue_redraw)


func _poly(c: Vector2, r: float, sides: int, rot := -PI * 0.5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		var a := rot + TAU * float(i) / float(sides)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


func _outline(pts: PackedVector2Array, col: Color, w := 2.5) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, col, w, true)


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.43
	match kind:
		"circle":
			draw_circle(c, r, Color(color.r, color.g, color.b, 0.18))
			draw_arc(c, r, 0.0, TAU, 40, color, weight, true)
			draw_circle(c, r * 0.32, color)
		"triangle":
			var p := _poly(c, r, 3)
			draw_colored_polygon(p, Color(color.r, color.g, color.b, 0.18))
			_outline(p, color, weight)
		"pentagon":
			var p := _poly(c, r, 5)
			draw_colored_polygon(p, Color(color.r, color.g, color.b, 0.18))
			_outline(p, color, weight)
		"square":
			draw_rect(Rect2(c - Vector2(r, r) * 0.85, Vector2(r, r) * 1.7), Color(color.r, color.g, color.b, 0.18))
			draw_rect(Rect2(c - Vector2(r, r) * 0.85, Vector2(r, r) * 1.7), color, false, weight)
		"barrel":
			draw_circle(c, r * 0.55, Color(color.r, color.g, color.b, 0.16))
			draw_arc(c, r * 0.55, 0.0, TAU, 28, color, weight, true)
			draw_rect(Rect2(c + Vector2(0, -r * 0.22), Vector2(r * 1.05, r * 0.44)), color)
			draw_circle(c, r * 0.18, color)
		"lens":
			draw_arc(c, r * 0.85, 0.0, TAU, 32, color, weight, true)
			draw_arc(c, r * 0.35, 0.0, TAU, 20, color, weight * 0.7, true)
			for i in 4:
				var a := TAU * float(i) / 4.0
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.95, c + Vector2(cos(a), sin(a)) * r * 1.15, color, weight, true)
		"capacitor":
			draw_rect(Rect2(c - Vector2(r * 0.7, r), Vector2(r * 1.4, r * 2.0)), Color(color.r, color.g, color.b, 0.12))
			draw_rect(Rect2(c - Vector2(r * 0.7, r), Vector2(r * 1.4, r * 2.0)), color, false, weight)
			draw_line(c + Vector2(-r * 0.3, -r * 0.45), c + Vector2(r * 0.1, -r * 0.05), color, weight, true)
			draw_line(c + Vector2(r * 0.1, -r * 0.05), c + Vector2(-r * 0.15, r * 0.05), color, weight, true)
			draw_line(c + Vector2(-r * 0.15, r * 0.05), c + Vector2(r * 0.25, r * 0.45), color, weight, true)
		"shield":
			var p := _poly(c, r, 6, 0.0)
			draw_colored_polygon(p, Color(color.r, color.g, color.b, 0.16))
			_outline(p, color, weight)
		"sword":
			var tip := c + Vector2(r * 0.62, -r * 0.95)
			var hilt := c + Vector2(-r * 0.42, r * 0.42)
			draw_line(hilt, tip, color, weight + 1.0, true)
			draw_line(c + Vector2(-r * 0.66, r * 0.18), c + Vector2(-r * 0.16, r * 0.68), color, weight, true)
			draw_line(hilt, c + Vector2(-r * 0.8, r * 0.8), color.darkened(0.2), weight, true)
		"heart":
			var hr := r * 0.46
			draw_circle(c + Vector2(-hr * 0.78, -hr * 0.42), hr, color)
			draw_circle(c + Vector2(hr * 0.78, -hr * 0.42), hr, color)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.86, -r * 0.02),
				c + Vector2(r * 0.86, -r * 0.02),
				c + Vector2(0.0, r * 0.92),
			]), color)
		"target":
			draw_arc(c, r * 0.82, 0.0, TAU, 32, color, weight, true)
			draw_arc(c, r * 0.40, 0.0, TAU, 24, color, weight, true)
			draw_circle(c, r * 0.12, color)
			for i in 4:
				var a := TAU * float(i) / 4.0
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.9, c + Vector2(cos(a), sin(a)) * r * 1.1, color, weight, true)
		"arrow":
			draw_line(c + Vector2(0.0, r * 0.95), c + Vector2(0.0, -r * 0.7), color, weight, true)
			draw_line(c + Vector2(-r * 0.42, -r * 0.26), c + Vector2(0.0, -r * 0.72), color, weight, true)
			draw_line(c + Vector2(r * 0.42, -r * 0.26), c + Vector2(0.0, -r * 0.72), color, weight, true)
		"lightning":
			var bolt := PackedVector2Array([
				c + Vector2(r * 0.18, -r), c + Vector2(-r * 0.52, r * 0.14),
				c + Vector2(-r * 0.04, r * 0.14), c + Vector2(-r * 0.24, r),
				c + Vector2(r * 0.55, -r * 0.22), c + Vector2(r * 0.06, -r * 0.22),
			])
			draw_colored_polygon(bolt, color)
		"scrap":
			var nut := _poly(c, r * 0.90, 6, 0.0)
			draw_colored_polygon(nut, Color(color.r, color.g, color.b, 0.20))
			_outline(nut, color, weight)
			draw_circle(c, r * 0.34, Color(color.r, color.g, color.b, 0.25))
			draw_arc(c, r * 0.34, 0.0, TAU, 20, color, weight * 0.85, true)
		"medal":
			draw_line(c + Vector2(-r * 0.46, -r), c + Vector2(-r * 0.12, r * 0.05), color, weight, true)
			draw_line(c + Vector2(r * 0.46, -r), c + Vector2(r * 0.12, r * 0.05), color, weight, true)
			draw_circle(c + Vector2(0.0, r * 0.34), r * 0.6, Color(color.r, color.g, color.b, 0.2))
			draw_arc(c + Vector2(0.0, r * 0.34), r * 0.6, 0.0, TAU, 28, color, weight, true)
			draw_circle(c + Vector2(0.0, r * 0.34), r * 0.16, color)
		"crown":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.9, r * 0.55), c + Vector2(-r * 0.9, -r * 0.35),
				c + Vector2(-r * 0.42, r * 0.05), c + Vector2(0.0, -r * 0.8),
				c + Vector2(r * 0.42, r * 0.05), c + Vector2(r * 0.9, -r * 0.35),
				c + Vector2(r * 0.9, r * 0.55),
			]), color)
		"volume":
			var vs := r * 0.96
			var speaker := PackedVector2Array([
				c + Vector2(-vs * 0.78, -vs * 0.30), c + Vector2(-vs * 0.34, -vs * 0.30),
				c + Vector2(vs * 0.14, -vs * 0.76), c + Vector2(vs * 0.14, vs * 0.76),
				c + Vector2(-vs * 0.34, vs * 0.30), c + Vector2(-vs * 0.78, vs * 0.30),
			])
			draw_colored_polygon(speaker, color)
			draw_arc(c + Vector2(vs * 0.18, 0.0), vs * 0.44, -0.78, 0.78, 16, color, weight, true)
			draw_arc(c + Vector2(vs * 0.18, 0.0), vs * 0.76, -0.68, 0.68, 18, color, weight * 0.9, true)
		"mute":
			var ms := r * 0.96
			var speaker := PackedVector2Array([
				c + Vector2(-ms * 0.80, -ms * 0.30), c + Vector2(-ms * 0.36, -ms * 0.30),
				c + Vector2(ms * 0.10, -ms * 0.76), c + Vector2(ms * 0.10, ms * 0.76),
				c + Vector2(-ms * 0.36, ms * 0.30), c + Vector2(-ms * 0.80, ms * 0.30),
			])
			draw_colored_polygon(speaker, color)
			draw_line(c + Vector2(ms * 0.32, -ms * 0.34), c + Vector2(ms * 0.82, ms * 0.34), color, weight, true)
			draw_line(c + Vector2(ms * 0.82, -ms * 0.34), c + Vector2(ms * 0.32, ms * 0.34), color, weight, true)
		"profile":
			var hr := r * 0.36
			draw_circle(c + Vector2(0.0, -r * 0.38), hr, Color(color.r, color.g, color.b, 0.24))
			draw_arc(c + Vector2(0.0, -r * 0.38), hr, 0.0, TAU, 22, color, weight, true)
			draw_arc(c + Vector2(0.0, r * 0.52), r * 0.62, PI + 0.34, TAU - 0.34, 24, color, weight, true)
		"bomb":
			var bc := c + Vector2(-r * 0.08, r * 0.14)
			var br := r * 0.58
			draw_circle(bc, br, Color(color.r, color.g, color.b, 0.20))
			draw_arc(bc, br, 0.0, TAU, 28, color, weight, true)
			var cap_p := bc + Vector2(br * 0.65, -br * 0.65)
			draw_circle(cap_p, r * 0.09, color)
			var spark_p := bc + Vector2(r * 0.72, -r * 0.72)
			draw_line(cap_p, spark_p, color, weight * 0.95, true)
			draw_circle(spark_p + Vector2(r * 0.04, -r * 0.04), r * 0.12, color)
		"pause":
			var pw := r * 0.30
			var ph := r * 1.24
			var pgap := r * 0.18
			draw_rect(Rect2(c + Vector2(-pgap - pw, -ph * 0.5), Vector2(pw, ph)), color)
			draw_rect(Rect2(c + Vector2(pgap, -ph * 0.5), Vector2(pw, ph)), color)
		"gear":
			draw_circle(c, r * 0.38, Color(color.r, color.g, color.b, 0.20))
			draw_arc(c, r * 0.42, 0.0, TAU, 20, color, weight, true)
			draw_arc(c, r * 0.18, 0.0, TAU, 16, color, weight * 0.8, true)
			for i in 8:
				var a := TAU * float(i) / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.52, c + Vector2(cos(a), sin(a)) * r * 0.86, color, weight * 1.15, true)
		"info":
			draw_circle(c, r * 0.86, Color(color.r, color.g, color.b, 0.14))
			draw_arc(c, r * 0.86, 0.0, TAU, 28, color, weight, true)
			draw_circle(c + Vector2(0.0, -r * 0.36), r * 0.12, color)
			draw_line(c + Vector2(0.0, -r * 0.06), c + Vector2(0.0, r * 0.46), color, weight * 1.1, true)
		"nova":
			draw_arc(c, r * 0.72, 0.0, TAU, 24, color, weight * 0.85, true)
			draw_circle(c, r * 0.24, color)
			for i in 8:
				var a := TAU * float(i) / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.42, c + Vector2(cos(a), sin(a)) * r * 1.0, color, weight, true)
		"dual_barrel":
			draw_circle(c, r * 0.42, Color(color.r, color.g, color.b, 0.20))
			draw_arc(c, r * 0.42, 0.0, TAU, 24, color, weight, true)
			draw_rect(Rect2(c + Vector2(-r * 1.05, -r * 0.18), Vector2(r * 2.1, r * 0.36)), color)
			draw_circle(c, r * 0.18, Color("#0a111c"))
		"ricochet":
			var pts := PackedVector2Array([
				c + Vector2(-r * 0.82, r * 0.45),
				c + Vector2(-r * 0.12, -r * 0.58),
				c + Vector2(r * 0.25, r * 0.15),
				c + Vector2(r * 0.82, -r * 0.48),
			])
			draw_polyline(pts, color, weight, true)
			draw_circle(pts[3], r * 0.16, color)
		"leech":
			var pts := _poly(c, r * 0.78, 6, 0.0)
			draw_colored_polygon(pts, Color(color.r, color.g, color.b, 0.18))
			_outline(pts, color, weight)
			draw_line(c + Vector2(0, -r * 0.42), c + Vector2(0, r * 0.42), color, weight, true)
			draw_line(c + Vector2(-r * 0.42, 0), c + Vector2(r * 0.42, 0), color, weight, true)
		"instagram":
			draw_rect(Rect2(c - Vector2(r * 0.78, r * 0.78), Vector2(r * 1.56, r * 1.56)), color, false, weight)
			draw_arc(c, r * 0.36, 0.0, TAU, 22, color, weight, true)
			draw_circle(c + Vector2(r * 0.46, -r * 0.46), r * 0.11, color)
		"telegram":
			var plane := PackedVector2Array([
				c + Vector2(-r * 0.85, -r * 0.08),
				c + Vector2(r * 0.85, -r * 0.65),
				c + Vector2(r * 0.45, r * 0.72),
				c + Vector2(-r * 0.06, r * 0.22),
			])
			draw_colored_polygon(plane, Color(color.r, color.g, color.b, 0.25))
			_outline(plane, color, weight)
			draw_line(c + Vector2(-r * 0.06, r * 0.22), c + Vector2(r * 0.85, -r * 0.65), color, weight * 0.8, true)
		"share":
			var p0 := c + Vector2(-r * 0.55, 0.0)
			var p1 := c + Vector2(r * 0.55, -r * 0.55)
			var p2 := c + Vector2(r * 0.55, r * 0.55)
			draw_line(p0, p1, color, weight, true)
			draw_line(p0, p2, color, weight, true)
			for pt in [p0, p1, p2]:
				draw_circle(pt, r * 0.22, color)
		_:
			var p := _poly(c, r, 8)
			draw_colored_polygon(p, Color(color.r, color.g, color.b, 0.16))
			_outline(p, color, weight)
