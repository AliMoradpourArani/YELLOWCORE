extends Control
class_name MainMenu
## Main menu: title, play, Core Upgrades, leaderboard, profile + sound.
## Deliberately quiet: no stat readouts, no glow blobs, no grid wallpaper.

signal start_game(endless: bool)
signal reset_to_intro

const TutorialScript := preload("res://scripts/ui/tutorial_overlay.gd")

var _col: VBoxContainer
var _title: Label
var _sub: Label
var _continue_btn: Button
var _play_btn: Button
var _perm_btn: Button
var _board_btn: Button
var _goal_lbl: Label
var _scrap_label: Label
var _profile_btn: Button
var _sound_btn: Button
var _settings_btn: Button
var _about_btn: Button
var _sound_icon: GeometryIcon
var _tutorial: Control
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
	call_deferred("_maybe_workshop_tutorial")


func _process(delta: float) -> void:
	_status_timer += delta
	if _status_timer >= 0.3:
		_status_timer = 0.0
		_update_status()


func _build() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = UITheme.S4
	bar.offset_right = -UITheme.S4
	bar.offset_top = UITheme.S2
	bar.offset_bottom = 56.0
	bar.add_theme_constant_override("separation", UITheme.S2)
	bar.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(bar)

	_profile_btn = UIKit.glyph_btn("profile", _open_profile, UITheme.TOUCH, UITheme.TEXT)
	_profile_btn.tooltip_text = "پروفایل بازیکن"
	bar.add_child(_profile_btn)

	_sound_btn = UIKit.glyph_btn("volume", _toggle_mute, UITheme.TOUCH, UITheme.TEXT)
	_sound_btn.tooltip_text = "قطع / وصل صدا"
	bar.add_child(_sound_btn)
	_sound_icon = (_sound_btn.get_child(0) as Control).get_child(0) as GeometryIcon

	_settings_btn = UIKit.glyph_btn("gear", _open_settings, UITheme.TOUCH, UITheme.MUTED)
	_settings_btn.tooltip_text = "تنظیمات"
	bar.add_child(_settings_btn)

	bar.add_child(UIKit.spacer())

	_scrap_label = UIKit.label("۰", UITheme.FS_SM, UITheme.CURRENCY, "semi")
	var scrap_pill := PanelContainer.new()
	scrap_pill.add_theme_stylebox_override("panel", UITheme.pill_sb(UITheme.CURRENCY))
	scrap_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scrap_row := UIKit.row(UITheme.S2)
	scrap_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrap_row.add_child(UIKit.glyph("scrap", UITheme.CURRENCY, 22.0, 2.3))
	scrap_row.add_child(_scrap_label)
	scrap_pill.add_child(scrap_row)
	bar.add_child(scrap_pill)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", UITheme.S2)
	_col.custom_minimum_size = Vector2(380, 0)
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_col)

	_title = UIKit.label("هستهٔ زرد", 54, UITheme.YELLOW, "bold")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(_title)

	_sub = UIKit.label("نبرد بیکران دفاعی", 18, UITheme.MUTED, "semi")
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(_sub)

	var rule := ColorRect.new()
	rule.color = Color(UITheme.YELLOW, 0.55)
	rule.custom_minimum_size = Vector2(56, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(rule)
	_col.add_child(UIKit.gap(UITheme.S4))

	var endless_ready := Save.is_endless_unlocked()
	if endless_ready:
		_continue_btn = UIKit.btn("ادامه", func(): Snd.play("click"); start_game.emit(true), true, 54)
		_continue_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_continue_btn.custom_minimum_size = Vector2(340, 54)
		_col.add_child(_continue_btn)

		_play_btn = UIKit.btn("شروع از مرحله ۱", func(): Snd.play("click"); start_game.emit(false), false, 46)
		_play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_play_btn.custom_minimum_size = Vector2(340, 46)
		_col.add_child(_play_btn)
	else:
		_play_btn = UIKit.btn("شروع", func(): Snd.play("click"); start_game.emit(false), true, 54)
		_play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_play_btn.custom_minimum_size = Vector2(340, 54)
		_col.add_child(_play_btn)

	_perm_btn = UIKit.btn("ارتقاهای هسته", func():
		Snd.play("click")
		if _tutorial != null and is_instance_valid(_tutorial):
			_tutorial.queue_free()
			_tutorial = null
		Save.mark_tutorial("first_defeat_menu")
		Dialogs.permanent_upgrades(self)
	, false, 46)
	_perm_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_perm_btn.custom_minimum_size = Vector2(340, 46)
	_col.add_child(_perm_btn)

	_board_btn = UIKit.btn("جدول امتیازات", func(): Snd.play("click"); Dialogs.leaderboard(self), false, 46)
	_board_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_board_btn.custom_minimum_size = Vector2(340, 46)
	_col.add_child(_board_btn)

	_goal_lbl = UIKit.label("", 12, UITheme.MUTED)
	_goal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(_goal_lbl)

	# Corner "About Us" button opposite version footer
	_about_btn = UIKit.btn("", _open_about, false, 34)
	_about_btn.tooltip_text = "درباره ما و راه‌های ارتباطی"
	var ab_row := UIKit.row(6)
	ab_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ab_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ab_row.add_child(UIKit.glyph("info", UITheme.CYAN, 15.0, 2.0))
	ab_row.add_child(UIKit.label("درباره ما", 12, UITheme.MUTED, "semi"))
	_about_btn.add_child(ab_row)
	_about_btn.size = Vector2(108, 34)
	add_child(_about_btn)


func _toggle_mute() -> void:
	var muted := Save.is_muted()
	if muted:
		Save.set_muted(false)
		Snd.play("click")
	else:
		Snd.play("click")
		Save.set_muted(true)
	_refresh_sound()


func _refresh_sound() -> void:
	if _sound_icon == null:
		return
	var muted := Save.is_muted()
	_sound_icon.kind = "mute" if muted else "volume"
	_sound_icon.color = UITheme.RED if muted else UITheme.TEXT
	_sound_icon.queue_redraw()
	_sound_btn.tooltip_text = "وصل صدا" if muted else "قطع صدا"


func _maybe_register() -> void:
	if Save.is_name_confirmed():
		return
	Dialogs.name_registration(self, func():
		_update_status()
		Snd.play("checkpoint")
		_maybe_workshop_tutorial()
	)


func _maybe_workshop_tutorial() -> void:
	if not Save.is_name_confirmed() or not Save.is_first_run_done() or Save.tutorial_done("first_defeat_menu"):
		return
	if _perm_btn == null:
		return
	await get_tree().process_frame
	if not is_inside_tree() or _perm_btn == null:
		return
	if _tutorial != null and is_instance_valid(_tutorial):
		_tutorial.queue_free()
	_tutorial = TutorialScript.new()
	add_child(_tutorial)
	var getter := func() -> Rect2: return _perm_btn.get_global_rect()
	_tutorial.show_step(
		getter.call(), "اینجا قوی‌تر شو!",
		"خوش اومدی به منوی اصلی! اینجا روی «ارتقاهای هسته» بزن تا با اعتبار طلایی‌ای که جمع کردی، قدرت، سرعت و جان هسته رو برای همیشه بالا ببری.",
		false, "متوجه شدم", Callable(), getter
	)


func _open_profile() -> void:
	Snd.play("click")
	Dialogs.profile(self, func(): _update_status())


func _open_settings() -> void:
	Snd.play("click")
	Dialogs.settings(self, func(): reset_to_intro.emit())


func _open_about() -> void:
	Snd.play("click")
	Dialogs.about_us(self)


func _update_status() -> void:
	if _scrap_label == null:
		return
	_scrap_label.text = UIKit.money(int(Save.data["scrap"]))
	if _goal_lbl != null:
		if Save.is_endless_unlocked():
			var bw := int(Save.data.get("endless_best_wave", 0))
			_goal_lbl.text = "بهترین رکورد بی‌نهایت: موج %s" % UITheme.fa(bw) if bw > 0 else "حالت بی‌نهایت آماده است!"
		else:
			var next_cost := Balance.perm_cost(Save.perm_level("damage"), "damage")
			var diff := maxi(0, next_cost - int(Save.data["scrap"]))
			if diff > 0 and Save.is_first_run_done():
				_goal_lbl.text = "فقط %s اعتبار تا ارتقای بعدی هسته" % UITheme.fa(diff)
			else:
				_goal_lbl.text = ""
	_refresh_sound()


func _on_resized() -> void:
	if _col == null:
		return
	var vp := size
	var compact := UITheme.is_compact(vp)
	_col.custom_minimum_size = Vector2(minf(380.0, maxf(260.0, vp.x - 48.0)), 0)
	var w := minf(340.0, maxf(220.0, vp.x - 72.0))
	var btns: Array = [_play_btn, _perm_btn, _board_btn]
	if _continue_btn != null:
		btns.append(_continue_btn)
	for b in btns:
		(b as Button).custom_minimum_size = Vector2(w, (b as Button).custom_minimum_size.y)
	if _about_btn != null:
		_about_btn.position = Vector2(vp.x - _about_btn.size.x - 18.0, vp.y - _about_btn.size.y - 14.0)
	_title.add_theme_font_size_override("font_size", 40 if compact else 56)
	_sub.add_theme_font_size_override("font_size", 16 if compact else 19)
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x <= 1.0 or s.y <= 1.0:
		return
	draw_rect(Rect2(Vector2.ZERO, s), UITheme.BG)

	# One quiet octagon — the core silhouette — behind the title. No glow, no
	# gradient, no grid: the geometry carries the identity on its own.
	var c := Vector2(s.x * 0.5, s.y * 0.44)
	var base := minf(s.x, s.y)
	var r := base * 0.34
	var pts := PackedVector2Array()
	for i in 8:
		var a := PI / 8.0 + TAU * float(i) / 8.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	pts.append(pts[0])
	draw_polyline(pts, Color(1.0, 0.82, 0.29, 0.07), 1.5, true)

	var foot := "هستهٔ زرد · نسخهٔ ۱٫۰"
	draw_string(UITheme.font("light"), Vector2(24, s.y - 24), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.56, 0.63, 0.73, 0.45))
