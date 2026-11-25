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
	var r := minf(size.x, size.y) * 0.40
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
			var nut := _poly(c, r * 0.88, 6, 0.0)
			draw_colored_polygon(nut, Color(color.r, color.g, color.b, 0.20))
			_outline(nut, color, weight)
			draw_circle(c, r * 0.32, Color(color.r, color.g, color.b, 0.25))
			draw_arc(c, r * 0.32, 0.0, TAU, 20, color, weight * 0.8, true)
		"bomb":
			draw_circle(c + Vector2(0.0, r * 0.18), r * 0.66, Color(color.r, color.g, color.b, 0.18))
			draw_arc(c + Vector2(0.0, r * 0.18), r * 0.66, 0.0, TAU, 28, color, weight, true)
			draw_line(c + Vector2(r * 0.3, -r * 0.44), c + Vector2(r * 0.66, -r * 0.9), color, weight, true)
			draw_circle(c + Vector2(r * 0.68, -r * 0.94), r * 0.14, color)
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
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.85, -r * 0.3), c + Vector2(-r * 0.38, -r * 0.3),
				c + Vector2(r * 0.1, -r * 0.8), c + Vector2(r * 0.1, r * 0.8),
				c + Vector2(-r * 0.38, r * 0.3), c + Vector2(-r * 0.85, r * 0.3),
			]), color)
			draw_arc(c + Vector2(r * 0.12, 0.0), r * 0.48, -0.8, 0.8, 16, color, weight, true)
			draw_arc(c + Vector2(r * 0.12, 0.0), r * 0.8, -0.65, 0.65, 18, color, weight * 0.8, true)
		"mute":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.85, -r * 0.3), c + Vector2(-r * 0.42, -r * 0.3),
				c + Vector2(r * 0.02, -r * 0.75), c + Vector2(r * 0.02, r * 0.75),
				c + Vector2(-r * 0.42, r * 0.3), c + Vector2(-r * 0.85, r * 0.3),
			]), color)
			draw_line(c + Vector2(r * 0.36, -r * 0.38), c + Vector2(r * 0.92, r * 0.38), color, weight, true)
			draw_line(c + Vector2(r * 0.92, -r * 0.38), c + Vector2(r * 0.36, r * 0.38), color, weight, true)
		"profile":
			draw_circle(c + Vector2(0.0, -r * 0.36), r * 0.42, Color(color.r, color.g, color.b, 0.2))
			draw_arc(c + Vector2(0.0, -r * 0.36), r * 0.42, 0.0, TAU, 22, color, weight, true)
			draw_arc(c + Vector2(0.0, r * 0.94), r * 0.8, PI + 0.35, TAU - 0.35, 24, color, weight, true)
		"pause":
			draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.7), Vector2(r * 0.34, r * 1.4)), color)
			draw_rect(Rect2(c + Vector2(r * 0.16, -r * 0.7), Vector2(r * 0.34, r * 1.4)), color)
		_:
			var p := _poly(c, r, 8)
			draw_colored_polygon(p, Color(color.r, color.g, color.b, 0.16))
			_outline(p, color, weight)
