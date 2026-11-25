extends Control
class_name MainMenu
## Main menu: title, play, permanent upgrades, leaderboard, profile + sound.
## Settings live in the profile / pause menu; permanent purchases are menu-only.

signal start_game

var _col: VBoxContainer
var _title: Label
var _sub: Label
var _tag: Label
var _play_btn: Button
var _perm_btn: Button
var _board_btn: Button
var _scrap_label: Label
var _profile_btn: Button
var _sound_btn: Button
var _sound_icon: GeometryIcon
var _sound_popup: PanelContainer
var _vol_slider: HSlider
var _vol_value: Label
var _mute_btn: Button
var _sound_hide := 0.0
var _status_timer := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_theme()
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	resized.connect(_on_resized)
	_build()
	_update_status()
	_on_resized()
	call_deferred("_on_resized")
	call_deferred("_maybe_register")


func _process(delta: float) -> void:
	_status_timer += delta
	if _status_timer >= 0.3:
		_status_timer = 0.0
		_update_status()
	if _sound_popup != null and _sound_popup.visible and not _is_touch():
		if _sound_hide > 0.0:
			_sound_hide -= delta
			if _sound_hide <= 0.0 and not _pointer_in_sound():
				_sound_popup.visible = false
				_save_audio()


func _build() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 16.0
	bar.offset_right = -16.0
	bar.offset_top = 10.0
	bar.offset_bottom = 54.0
	bar.add_theme_constant_override("separation", 8)
	bar.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(bar)

	_profile_btn = UIKit.glyph_btn("profile", _open_profile, 40.0, UITheme.TEXT)
	_profile_btn.tooltip_text = "پروفایل بازیکن"
	bar.add_child(_profile_btn)

	_sound_btn = UIKit.glyph_btn("volume", _toggle_sound, 40.0, UITheme.TEXT)
	_sound_btn.tooltip_text = "صدا"
	bar.add_child(_sound_btn)
	_sound_icon = _sound_btn.get_child(0) as GeometryIcon

	bar.add_child(UIKit.spacer())

	_scrap_label = UIKit.label("۰", 14, UITheme.YELLOW, "semi")
	var scrap_pill := PanelContainer.new()
	scrap_pill.add_theme_stylebox_override("panel", UITheme.pill_sb(UITheme.YELLOW))
	scrap_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scrap_row := UIKit.row(6)
	scrap_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrap_row.add_child(UIKit.glyph("scrap", UITheme.YELLOW, 16.0, 2.0))
	scrap_row.add_child(_scrap_label)
	scrap_pill.add_child(scrap_row)
	bar.add_child(scrap_pill)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 10)
	_col.custom_minimum_size = Vector2(380, 0)
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_col)

	_title = UIKit.label("YELLOWCORE", 64, UITheme.YELLOW, "bold")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", Color(1.0, 0.82, 0.29, 0.10))
	_title.add_theme_constant_override("outline_size", 16)
	_col.add_child(_title)

	_sub = UIKit.label("هستهٔ زرد", 22, UITheme.TEXT, "semi")
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(_sub)

	_tag = UIKit.label("از هسته تا آخرین موج مقاومت کن", 14, UITheme.MUTED)
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(_tag)

	_col.add_child(UIKit.gap(14))

	_play_btn = UIKit.btn("شروع بازی", func(): Snd.play("click"); start_game.emit(), true, 56)
	_play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play_btn.custom_minimum_size = Vector2(340, 56)
	_col.add_child(_play_btn)

	_perm_btn = UIKit.btn("ارتقاهای دائمی", func(): Snd.play("click"); Dialogs.permanent_upgrades(self), false, 46)
	_perm_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_perm_btn.custom_minimum_size = Vector2(340, 46)
	_col.add_child(_perm_btn)

	_board_btn = UIKit.btn("جدول امتیازات", func(): Snd.play("click"); Dialogs.leaderboard(self), false, 46)
	_board_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_board_btn.custom_minimum_size = Vector2(340, 46)
	_col.add_child(_board_btn)

	_build_sound_popup()


func _build_sound_popup() -> void:
	_sound_popup = PanelContainer.new()
	var sb := UITheme.panel_sb(UITheme.PANEL_2, 12, UITheme.LINE, 1)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	_sound_popup.add_theme_stylebox_override("panel", sb)
	_sound_popup.visible = false
	_sound_popup.custom_minimum_size = Vector2(232, 0)
	_sound_popup.position = Vector2(16, 58)
	# The menu itself is RTL, which mirrors a child's offsets to the far right;
	# keep the popup LTR so it stays under its sound button on the left.
	_sound_popup.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(_sound_popup)

	var row := UIKit.row(8)
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_mute_btn = UIKit.glyph_btn("volume", _toggle_mute, 32.0, UITheme.YELLOW)
	_mute_btn.tooltip_text = "قطع / وصل صدا"
	row.add_child(_mute_btn)

	var col := UIKit.col(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UIKit.row(4)
	var title := UIKit.label("صدای بازی", 12, UITheme.MUTED, "semi")
	head.add_child(title)
	head.add_child(UIKit.spacer())
	_vol_value = UIKit.label("", 12, UITheme.MUTED)
	head.add_child(_vol_value)
	col.add_child(head)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.value = float(Save.data["settings"]["volume"])
	_vol_slider.custom_minimum_size = Vector2(0, 22)
	_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_slider.value_changed.connect(_on_volume_changed)
	_vol_slider.drag_ended.connect(func(_c: bool): _save_audio())
	col.add_child(_vol_slider)
	row.add_child(col)
	_sound_popup.add_child(row)

	_sound_btn.mouse_entered.connect(_show_sound)
	_sound_btn.mouse_exited.connect(_schedule_sound_hide)
	_sound_popup.mouse_entered.connect(func(): _sound_hide = 0.0)
	_sound_popup.mouse_exited.connect(_schedule_sound_hide)
	_refresh_audio_controls()


func _is_touch() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _toggle_sound() -> void:
	Snd.play("click")
	_sound_popup.visible = not _sound_popup.visible
	if _sound_popup.visible:
		_refresh_audio_controls()


func _show_sound() -> void:
	if _is_touch():
		return
	_sound_hide = 0.0
	_sound_popup.visible = true
	_refresh_audio_controls()


func _schedule_sound_hide() -> void:
	if _is_touch():
		return
	_sound_hide = 0.35


func _pointer_in_sound() -> bool:
	var p := get_global_mouse_position()
	if _sound_btn.get_global_rect().has_point(p):
		return true
	return _sound_popup.get_global_rect().has_point(p)


func _refresh_audio_controls() -> void:
	if _vol_slider == null:
		return
	_vol_slider.set_value_no_signal(float(Save.data["settings"]["volume"]))
	_vol_value.text = UITheme.pct(float(Save.data["settings"]["volume"]))
	var muted := Save.is_muted()
	if _sound_icon != null:
		_sound_icon.kind = "mute" if muted else "volume"
		_sound_icon.color = UITheme.RED if muted else UITheme.TEXT
		_sound_icon.queue_redraw()
	if _mute_btn != null:
		var mi := _mute_btn.get_child(0) as GeometryIcon
		mi.kind = "mute" if muted else "volume"
		mi.color = UITheme.RED if muted else UITheme.YELLOW
		mi.queue_redraw()


func _on_volume_changed(v: float) -> void:
	Save.data["settings"]["volume"] = clampf(v, 0.0, 1.0)
	Snd.set_volume(v)
	_vol_value.text = UITheme.pct(v)


func _toggle_mute() -> void:
	var muted := Save.is_muted()
	if muted:
		Save.set_muted(false)
		Snd.play("click")
	else:
		Snd.play("click")
		Save.set_muted(true)
	_refresh_audio_controls()


func _save_audio() -> void:
	Save.save_game()


func _maybe_register() -> void:
	if Save.is_name_confirmed():
		return
	Dialogs.name_registration(self, func():
		_update_status()
		Snd.play("checkpoint")
	)


func _open_profile() -> void:
	Snd.play("click")
	Dialogs.profile(self, func(): _update_status())


func _update_status() -> void:
	if _scrap_label == null:
		return
	_scrap_label.text = UIKit.money(int(Save.data["scrap"]))
	var stage := maxi(1, Save.checkpoint())
	_play_btn.text = "شروع از مرحلهٔ %s" % UITheme.fa(stage)
	_refresh_audio_controls()


func _on_resized() -> void:
	if _col == null:
		return
	var vp := size
	var compact := UITheme.is_compact(vp)
	_col.custom_minimum_size = Vector2(minf(380.0, maxf(260.0, vp.x - 48.0)), 0)
	var w := minf(340.0, maxf(220.0, vp.x - 72.0))
	for b in [_play_btn, _perm_btn, _board_btn]:
		(b as Button).custom_minimum_size = Vector2(w, (b as Button).custom_minimum_size.y)
	_title.add_theme_font_size_override("font_size", 48 if compact else 64)
	_sub.add_theme_font_size_override("font_size", 19 if compact else 22)
	_tag.add_theme_font_size_override("font_size", 12 if compact else 14)
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x <= 1.0 or s.y <= 1.0:
		return
	draw_rect(Rect2(Vector2.ZERO, s), UITheme.BG)
	var c := Vector2(s.x * 0.5, s.y * 0.44)
	var base := minf(s.x, s.y)
	for i in range(16, 0, -1):
		var t := float(i) / 16.0
		draw_circle(c, base * 0.62 * t, Color(1.0, 0.82, 0.29, 0.010))

	var step := 76.0
	var x := fmod(s.x * 0.5, step)
	while x < s.x:
		draw_line(Vector2(x, 0.0), Vector2(x, s.y), Color(0.32, 0.45, 0.62, 0.045), 1.0)
		x += step
	var y := fmod(s.y * 0.5, step)
	while y < s.y:
		draw_line(Vector2(0.0, y), Vector2(s.x, y), Color(0.32, 0.45, 0.62, 0.045), 1.0)
		y += step

	var r := base * 0.40
	var pts := PackedVector2Array()
	for i in 8:
		var a := PI / 8.0 + TAU * float(i) / 8.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	pts.append(pts[0])
	draw_polyline(pts, Color(1.0, 0.82, 0.29, 0.10), 2.0, true)
	draw_polyline(pts, Color(1.0, 0.82, 0.29, 0.06), 12.0, true)

	var foot := "YELLOWCORE • Arvan Cloud Game Jam"
	draw_string(UITheme.font("light"), Vector2(24, s.y - 24), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.56, 0.63, 0.73, 0.5))
