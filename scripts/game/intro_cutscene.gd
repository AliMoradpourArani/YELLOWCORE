extends Node2D
class_name IntroCutscene
## Animated opening sequence: an armored transporter rolls in, small green
## engineers mount the glowing uranium core inside the containment chamber, a
## radio message types out with electronic bleeps, and the crew departs.

signal finished

const MESSAGE := "رئیس، اورانیوم را درون محفظه نصب کردیم؛ از این لحظه محافظت از آن بر عهدهٔ شماست."

var reactor_pos := Vector2.ZERO
var arena_rect := Rect2()

var elapsed := 0.0
var done := false
var active := false
var core_installed := false
var shown_chars := 0

var _layer: CanvasLayer
var _radio_panel: PanelContainer
var _radio_lbl: Label
var _beacon: ColorRect
var _sparks: Array = []
var _last_type_char := 0


func _ready() -> void:
	_build_radio_ui()


func _build_radio_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 7
	add_child(_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_layer.add_child(root)

	_radio_panel = PanelContainer.new()
	_radio_panel.visible = false
	_radio_panel.modulate.a = 0.0
	_radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UITheme.panel_sb(Color(0.04, 0.07, 0.12, 0.94), UITheme.RADIUS_MD, Color("#3fe07d"), 2)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 15
	sb.content_margin_bottom = 15
	_radio_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_radio_panel)

	var col := UIKit.col(6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_panel.add_child(col)

	var head := UIKit.row(8)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beacon = ColorRect.new()
	_beacon.custom_minimum_size = Vector2(8, 8)
	_beacon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_beacon.color = Color("#3fe07d")
	head.add_child(_beacon)
	var head_lbl := UIKit.label("پیام مهندسان محفظه", 12, Color("#3fe07d"), "bold")
	head_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT # visually right-aligned under RTL layout
	head_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	head.add_child(head_lbl)
	col.add_child(head)

	_radio_lbl = UIKit.label("", 15, UITheme.TEXT, "semi")
	_radio_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_radio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT # visually right-aligned under RTL layout
	_radio_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	col.add_child(_radio_lbl)


func start(pos: Vector2, arena: Rect2) -> void:
	reactor_pos = pos
	arena_rect = arena
	elapsed = 0.0
	done = false
	active = true
	core_installed = false
	shown_chars = 0
	_last_type_char = 0
	_sparks.clear()
	if _radio_panel != null:
		_radio_panel.visible = false
		_radio_panel.modulate.a = 0.0
		_radio_lbl.text = ""
	_layout_radio()
	queue_redraw()


func _layout_radio() -> void:
	if _radio_panel == null or _layer == null:
		return
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0:
		vp = Vector2(1280, 720)
	var pw := minf(480.0, vp.x - 36.0)
	var inner_w := pw - 36.0
	_radio_lbl.custom_minimum_size = Vector2(inner_w, 0)
	var ph := clampf(68.0 + _radio_lbl.get_combined_minimum_size().y, 88.0, 160.0)
	_radio_panel.size = Vector2(pw, ph)
	_radio_panel.position = Vector2((vp.x - pw) * 0.5, vp.y - ph - 34.0)


func finish_now() -> void:
	if done:
		return
	done = true
	active = false
	core_installed = true
	if _radio_panel != null:
		_radio_panel.visible = false
	queue_redraw()
	finished.emit()


func _process(delta: float) -> void:
	if not active or done:
		return
	elapsed += delta

	# Weld sparks burst on uranium core lock (t ~ 2.15s)
	if not core_installed and elapsed >= 2.15:
		core_installed = true
		Snd.play("buy", 0.02)
		for i in 16:
			var ang := float(i) / 16.0 * TAU + randf_range(-0.1, 0.1)
			var spd := randf_range(45.0, 125.0)
			_sparks.append({
				"p": reactor_pos,
				"v": Vector2(cos(ang), sin(ang)) * spd,
				"life": randf_range(0.35, 0.65),
				"max": 0.65,
				"col": Color("#5cff9a") if i % 2 == 0 else UITheme.YELLOW,
			})

	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta
		s["v"] = (s["v"] as Vector2) * pow(0.15, delta)
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			_sparks.remove_at(i)

	# Radio typewriter sequence: 2.75s -> 5.25s
	if elapsed >= 2.75 and _radio_panel != null:
		if not _radio_panel.visible:
			_radio_panel.visible = true
			_layout_radio()
		_radio_panel.modulate.a = clampf((elapsed - 2.75) / 0.25, 0.0, 1.0)
		if elapsed >= 6.45:
			_radio_panel.modulate.a = clampf(1.0 - (elapsed - 6.45) / 0.35, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(elapsed * 8.0)
		_beacon.modulate.a = 0.45 + 0.55 * pulse

		var total_len := MESSAGE.length()
		var type_t := clampf((elapsed - 2.85) / 2.2, 0.0, 1.0)
		var target_chars := int(round(type_t * float(total_len)))
		if target_chars > shown_chars:
			shown_chars = target_chars
			_radio_lbl.text = MESSAGE.substr(0, shown_chars)
			_layout_radio()
			if shown_chars - _last_type_char >= 2:
				_last_type_char = shown_chars
				Snd.play("type", 0.06)

	queue_redraw()
	if elapsed >= 6.85:
		finish_now()


func _ease_out(t: float) -> float:
	var inv := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - inv * inv * inv


func _ease_in(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * c


func _draw() -> void:
	if not active or done:
		return
	var ws := clampf((arena_rect.size.y if arena_rect.size.y > 0.0 else 720.0) / 720.0, 0.72, 2.4)
	var start_x := (arena_rect.position.x - 130.0 * ws) if arena_rect.size.x > 0.0 else (reactor_pos.x - 380.0 * ws)
	var exit_x := (arena_rect.end.x + 150.0 * ws) if arena_rect.size.x > 0.0 else (reactor_pos.x + 380.0 * ws)
	var park_pos := reactor_pos + Vector2(-78.0, 14.0) * ws

	# 1. Empty Containment Unit glow / install flash around core
	if not core_installed:
		var pulse := 0.5 + 0.5 * sin(elapsed * 5.0)
		draw_arc(reactor_pos, 26.0, 0.0, TAU, 32, Color(0.25, 0.88, 0.96, 0.25 + 0.2 * pulse), 2.0)
	else:
		var lock_t := clampf((elapsed - 2.15) / 0.55, 0.0, 1.0)
		if lock_t < 1.0:
			draw_arc(reactor_pos, lerpf(16.0, 68.0, lock_t), 0.0, TAU, 36, Color(0.38, 1.0, 0.62, 1.0 - lock_t), 3.0)
		# Uranium inner shimmer
		draw_circle(reactor_pos, 10.5, Color(0.45, 1.0, 0.55, 0.28))

	# 2. Vehicle position: arrive (0 -> 1.25), wait (1.25 -> 5.55), depart (5.55 -> 6.85)
	var truck_pos := park_pos
	var wheel_spin := 0.0
	if elapsed < 1.25:
		var p := _ease_out(elapsed / 1.25)
		truck_pos = Vector2(lerpf(start_x, park_pos.x, p), park_pos.y)
		wheel_spin = elapsed * 14.0
	elif elapsed >= 5.55:
		var p := _ease_in((elapsed - 5.55) / 1.25)
		truck_pos = Vector2(lerpf(park_pos.x, exit_x, p), park_pos.y)
		wheel_spin = (elapsed - 5.55) * 16.0
	_draw_vehicle(truck_pos, wheel_spin, not core_installed and elapsed < 1.35)

	# 3. Uranium rod while being transported from truck bed to reactor socket
	if not core_installed:
		var rod_pos := truck_pos + Vector2(-6.0, -12.0)
		if elapsed >= 1.35:
			var carry_t := clampf((elapsed - 1.35) / 0.80, 0.0, 1.0)
			rod_pos = (truck_pos + Vector2(18.0, -8.0)).lerp(reactor_pos, _ease_out(carry_t))
		_draw_uranium_rod(rod_pos)

	# 4. Three small green workers
	var worker_offsets := [Vector2(-10.0, 12.0), Vector2(0.0, -14.0), Vector2(12.0, 10.0)]
	for i in 3:
		var wpos := Vector2.ZERO
		var visible_w := false
		var bounce := absf(sin(elapsed * 14.0 + float(i) * 1.4)) * 2.5
		if elapsed >= 1.25 and elapsed < 2.20:
			visible_w = true
			var t := _ease_out((elapsed - 1.25) / 0.85)
			var dest: Vector2 = reactor_pos + Vector2(-26.0, 0.0) + worker_offsets[i]
			wpos = (truck_pos + Vector2(16.0, 6.0)).lerp(dest, t) + Vector2(0.0, -bounce)
		elif elapsed >= 2.20 and elapsed < 4.75:
			visible_w = true
			var idle_bob := sin(elapsed * 4.5 + float(i)) * 1.2
			wpos = reactor_pos + Vector2(-28.0, 2.0) + worker_offsets[i] + Vector2(0.0, idle_bob)
		elif elapsed >= 4.75 and elapsed < 5.50:
			visible_w = true
			var t := _ease_in((elapsed - 4.75) / 0.72)
			var src: Vector2 = reactor_pos + Vector2(-28.0, 2.0) + worker_offsets[i]
			wpos = src.lerp(truck_pos + Vector2(12.0, 4.0), t) + Vector2(0.0, -bounce)
		if visible_w:
			_draw_worker(wpos, elapsed < 4.75)

	# 5. Sparks
	for s in _sparks:
		var alpha := clampf(float(s["life"]) / float(s["max"]), 0.0, 1.0)
		var c: Color = s["col"]
		draw_circle(s["p"], 2.3 * alpha + 0.7, Color(c.r, c.g, c.b, alpha))


func _draw_vehicle(center: Vector2, wheel_spin: float, show_cargo_bay: bool) -> void:
	# Soft headlight cone
	var beam := PackedVector2Array([
		center + Vector2(26.0, -2.0),
		center + Vector2(72.0, -14.0),
		center + Vector2(72.0, 10.0),
	])
	draw_colored_polygon(beam, Color(1.0, 0.94, 0.55, 0.14))

	# Main hull
	var hull := Rect2(center + Vector2(-28.0, -14.0), Vector2(46.0, 22.0))
	draw_rect(hull, Color("#1d2b3f"))
	draw_rect(hull, Color("#ffd24a"), false, 1.8)
	if not show_cargo_bay:
		draw_rect(Rect2(center + Vector2(-24.0, -10.0), Vector2(24.0, 14.0)), Color("#111a28"))

	# Cab front
	var cab := PackedVector2Array([
		center + Vector2(18.0, -12.0),
		center + Vector2(28.0, -5.0),
		center + Vector2(28.0, 8.0),
		center + Vector2(18.0, 8.0),
	])
	draw_colored_polygon(cab, Color("#243854"))
	draw_polyline(cab + PackedVector2Array([cab[0]]), Color("#ffd24a"), 1.6)
	# Windshield
	draw_line(center + Vector2(20.0, -9.0), center + Vector2(26.0, -3.5), Color("#59e0ff"), 2.0)

	# Wheels
	for wx in [-17.0, 4.0, 20.0]:
		var wc := center + Vector2(wx, 10.0)
		draw_circle(wc, 5.5, Color("#0a0f18"))
		draw_arc(wc, 5.5, 0.0, TAU, 16, Color("#7d8ea6"), 1.6)
		draw_circle(wc + Vector2(cos(wheel_spin), sin(wheel_spin)) * 2.2, 1.4, Color("#ffd24a"))


func _draw_uranium_rod(pos: Vector2) -> void:
	draw_circle(pos, 11.0, Color(0.32, 1.0, 0.52, 0.25))
	draw_circle(pos, 6.2, Color("#3fe07d"))
	draw_circle(pos, 3.0, Color("#d9ff70"))


func _draw_worker(pos: Vector2, facing_right: bool) -> void:
	# Small green engineer silhouette + helmet visor
	draw_circle(pos + Vector2(0.0, 2.5), 4.8, Color("#2eb865"))
	draw_circle(pos + Vector2(0.0, -3.5), 4.0, Color("#5cff9a"))
	draw_arc(pos + Vector2(0.0, -4.0), 4.2, PI, TAU, 12, Color("#ffd24a"), 1.6)
	var vx := 2.2 if facing_right else -2.2
	draw_circle(pos + Vector2(vx, -3.2), 1.3, Color("#0a111c"))
