extends CanvasLayer
class_name GameHUD
## Three-zone gameplay HUD: top status rail (pause / wave progress / currency),
## unobstructed playfield, bottom rail (health + EMP above the in-run upgrades).
## Hosts every modal screen on the shared overlay layer.
##
## The wave rail is centred on the playfield itself, and on compact screens it
## moves to its own row so it can never slide under the currency buttons.

var game
var root: Control
var overlays: Control

var top_zone: Control
var bottom_zone: Control
var pause_btn: Button
var speed_btn: Button
var currencies: HBoxContainer
var stage_label: Label
var wave_label: Label
var wave_meter: WaveMeter
var wave_block: VBoxContainer
var hp_label: Label
var hp_bar: ProgressBar
var hp_panel: PanelContainer
var hp_icon: GeometryIcon
var scrap_label: Label
var charge_label: Label
var scrap_pill: PanelContainer
var charge_pill: PanelContainer
var upgrade_panel: UpgradePanel

var emp_btn: Button
var emp_icon: GeometryIcon
var emp_cd_label: Label

var boss_box: VBoxContainer
var boss_name: Label
var boss_hp_label: Label
var boss_bar: ProgressBar
var boss_shield_bar: ProgressBar

const TutorialScript := preload("res://scripts/ui/tutorial_overlay.gd")

var banner_label: Label
var banner_sub_label: Label
var banner_holder: VBoxContainer
var tutorial_overlay: Control

var _banner_tween: Tween
var _hp_style: StyleBoxFlat
var _hp_style_warn: StyleBoxFlat
var _hp_style_low: StyleBoxFlat
var _fill_ok: StyleBoxFlat
var _fill_warn: StyleBoxFlat
var _fill_low: StyleBoxFlat
var _last_boss := false
var _compact := false
var _layout_sig := ""


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	add_child(root)
	_build()
	sync()
	if not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)


func _build() -> void:
	_build_top()
	_build_bottom()
	_build_boss()
	_build_banner()

	overlays = Control.new()
	overlays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlays)

	tutorial_overlay = TutorialScript.new()
	tutorial_overlay.visible = false
	root.add_child(tutorial_overlay)


func _build_top() -> void:
	top_zone = Control.new()
	top_zone.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_zone.offset_left = 12.0
	top_zone.offset_right = -12.0
	top_zone.offset_top = 8.0
	top_zone.offset_bottom = 64.0
	top_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_zone)

	pause_btn = UIKit.glyph_btn("pause", func(): game.pause_game(), 44.0, UITheme.TEXT)
	pause_btn.tooltip_text = "توقف"
	pause_btn.position = Vector2(0, 4)
	pause_btn.layout_direction = Control.LAYOUT_DIRECTION_LTR
	top_zone.add_child(pause_btn)

	wave_block = VBoxContainer.new()
	wave_block.add_theme_constant_override("separation", 1)
	wave_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_block.custom_minimum_size = Vector2(120, 56)
	wave_block.position = Vector2(60, 0)
	wave_block.size = Vector2(300, 56)
	top_zone.add_child(wave_block)

	stage_label = UIKit.label("مرحله ۱", 11, UITheme.YELLOW, "semi")
	stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_block.add_child(stage_label)

	wave_meter = WaveMeter.new()
	wave_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wave_meter.custom_minimum_size = Vector2(0, 22)
	wave_block.add_child(wave_meter)

	wave_label = UIKit.label("موج ۱ از ۱۰", 10, UITheme.MUTED)
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_block.add_child(wave_label)

	currencies = HBoxContainer.new()
	currencies.add_theme_constant_override("separation", 6)
	currencies.layout_direction = Control.LAYOUT_DIRECTION_LTR
	currencies.mouse_filter = Control.MOUSE_FILTER_IGNORE
	currencies.position = Vector2(0, 6)
	top_zone.add_child(currencies)

	speed_btn = UIKit.icon_btn("×۱", func(): game.toggle_speed(), 36.0)
	speed_btn.custom_minimum_size = Vector2(38, 30)
	speed_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speed_btn.tooltip_text = "سرعت بازی"
	speed_btn.add_theme_font_size_override("font_size", 12)
	currencies.add_child(speed_btn)

	charge_label = UIKit.label("۰", 13, UITheme.CYAN, "semi")
	charge_pill = _currency("lightning", charge_label, UITheme.CYAN)
	currencies.add_child(charge_pill)
	scrap_label = UIKit.label("۰", 13, UITheme.YELLOW, "semi")
	scrap_pill = _currency("scrap", scrap_label, UITheme.YELLOW)
	currencies.add_child(scrap_pill)


func _currency(kind: String, l: Label, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.pill_sb(accent))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size = Vector2(18, 0)
	var h := UIKit.row(7)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UIKit.glyph(kind, accent, 20.0, 2.2))
	h.add_child(l)
	p.add_child(h)
	return p


func _build_bottom() -> void:
	bottom_zone = Control.new()
	bottom_zone.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_zone.offset_left = 12.0
	bottom_zone.offset_right = -12.0
	bottom_zone.offset_top = -190.0
	bottom_zone.offset_bottom = -10.0
	bottom_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_zone)

	_hp_style = _hp_panel_sb(UITheme.LINE)
	_hp_style_warn = _hp_panel_sb(UITheme.YELLOW)
	_hp_style_low = _hp_panel_sb(UITheme.RED)
	_fill_ok = UITheme.panel_sb(UITheme.CYAN, 5)
	_fill_warn = UITheme.panel_sb(UITheme.YELLOW, 5)
	_fill_low = UITheme.panel_sb(UITheme.RED, 5)

	hp_panel = PanelContainer.new()
	hp_panel.add_theme_stylebox_override("panel", _hp_style)
	hp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_panel.position = Vector2(0, 0)
	hp_panel.size = Vector2(300, 44)
	bottom_zone.add_child(hp_panel)

	var hp_row := UIKit.row(UITheme.S2)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_icon = UIKit.glyph("heart", UITheme.CYAN, 22.0, 2.2)
	hp_row.add_child(hp_icon)
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(80, 12)
	hp_bar.show_percentage = false
	hp_bar.max_value = 100
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.add_theme_stylebox_override("fill", _fill_ok)
	hp_row.add_child(hp_bar)
	hp_label = UIKit.label("۱۰۰/۱۰۰", UITheme.FS_SM, UITheme.TEXT, "semi")
	hp_label.custom_minimum_size = Vector2(74, 0)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_row.add_child(hp_label)
	hp_panel.add_child(hp_row)

	# بمب انرژی بیرون از کادر سلامت قرار می‌گیرد و پس از باس اول باز می‌شود.
	emp_btn = UIKit.glyph_btn("bomb", func(): game.arm_emp(), 44.0, UITheme.YELLOW)
	emp_btn.tooltip_text = "بمب مغناطیسی"
	emp_btn.layout_direction = Control.LAYOUT_DIRECTION_LTR
	emp_btn.size = Vector2(44, 44)
	bottom_zone.add_child(emp_btn)
	emp_icon = (emp_btn.get_child(0) as Control).get_child(0) as GeometryIcon
	emp_cd_label = UIKit.label("", 10, UITheme.TEXT, "bold")
	emp_cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emp_cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	emp_cd_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	emp_cd_label.offset_bottom = 1.0
	emp_cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emp_cd_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.9))
	emp_cd_label.add_theme_constant_override("outline_size", 4)
	emp_btn.add_child(emp_cd_label)

	upgrade_panel = UpgradePanel.new()
	upgrade_panel.game = game
	upgrade_panel.position = Vector2(0, 56)
	upgrade_panel.size = Vector2(300, 122)
	bottom_zone.add_child(upgrade_panel)


func _hp_panel_sb(border: Color) -> StyleBoxFlat:
	var sb := UITheme.panel_sb(Color("#0a111c"), UITheme.RADIUS_SM, border, UITheme.BORDER)
	sb.content_margin_left = UITheme.S3
	sb.content_margin_right = UITheme.S3
	sb.content_margin_top = UITheme.S1 + 4
	sb.content_margin_bottom = UITheme.S1 + 4
	return sb


func _build_boss() -> void:
	boss_box = VBoxContainer.new()
	boss_box.add_theme_constant_override("separation", 4)
	boss_box.custom_minimum_size = Vector2(0, 0)
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.visible = false
	root.add_child(boss_box)

	var boss_head := UIKit.row(8)
	boss_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_name = UIKit.label("", 14, UITheme.RED, "semi")
	boss_head.add_child(boss_name)
	boss_head.add_child(UIKit.spacer())
	boss_hp_label = UIKit.label("", 12, UITheme.MUTED)
	boss_head.add_child(boss_hp_label)
	boss_box.add_child(boss_head)

	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(0, 10)
	boss_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_bar.show_percentage = false
	boss_bar.max_value = 100
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.add_theme_stylebox_override("fill", UITheme.panel_sb(UITheme.RED, 5))
	boss_box.add_child(boss_bar)

	boss_shield_bar = ProgressBar.new()
	boss_shield_bar.custom_minimum_size = Vector2(0, 6)
	boss_shield_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_shield_bar.show_percentage = false
	boss_shield_bar.max_value = 100
	boss_shield_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_shield_bar.add_theme_stylebox_override("fill", UITheme.panel_sb(UITheme.CYAN, 4))
	boss_shield_bar.visible = false
	boss_box.add_child(boss_shield_bar)


func _build_banner() -> void:
	banner_holder = VBoxContainer.new()
	banner_holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner_holder.offset_top = 80.0
	banner_holder.offset_bottom = 164.0
	banner_holder.add_theme_constant_override("separation", 2)
	banner_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner_holder)

	banner_label = UIKit.label("", 32, UITheme.TEXT, "bold")
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.85))
	banner_label.add_theme_constant_override("outline_size", 8)
	banner_holder.add_child(banner_label)

	banner_sub_label = UIKit.label("", 15, UITheme.MUTED, "semi")
	banner_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_holder.add_child(banner_sub_label)


func _layout() -> void:
	if top_zone == null or currencies == null or wave_block == null:
		return
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0:
		return

	var tw := vp.x - 24.0
	var cw := currencies.get_combined_minimum_size().x
	currencies.position = Vector2(tw - cw, 4)

	# Compact screens get a dedicated wave row below the buttons so the bar can
	# never slide under or be hidden by the pause or currency buttons.
	_compact = UITheme.is_compact(vp) or vp.x < 760.0
	top_zone.offset_bottom = 104.0 if _compact else 64.0

	var arena_w := vp.x - 48.0
	var arena_cx := vp.x * 0.5
	if game != null and game.arena.size.x > 0.0:
		arena_w = game.arena.size.x
		arena_cx = game.arena.get_center().x
	var origin_x := top_zone.get_global_rect().position.x

	var min_w := maxf(120.0, wave_block.get_combined_minimum_size().x)
	var block_w := clampf(minf(460.0, arena_w), min_w, maxf(min_w, arena_w))
	if vp.x > 32.0:
		block_w = clampf(block_w, min_w, maxf(min_w, vp.x - 32.0))

	var desired_x := arena_cx - origin_x - block_w * 0.5
	if not _compact:
		var left := pause_btn.position.x + pause_btn.size.x + 8.0
		var right := tw - cw - 8.0
		if desired_x < left or desired_x + block_w > right:
			_compact = true
			top_zone.offset_bottom = 104.0

	wave_block.size = Vector2(block_w, 56)
	wave_block.position = Vector2(desired_x, 48.0 if _compact else 0.0)

	var bw := bottom_zone.size.x
	if bw <= 1.0:
		bw = vp.x - 24.0
	var has_tabs := Save.is_unlocked("defense") or Save.is_unlocked("utility")
	var short_vp := vp.y > 1.0 and vp.y < 500.0
	var hp_h := 38.0 if short_vp else 44.0
	var up_h := (106.0 if has_tabs else 84.0) if short_vp else (124.0 if has_tabs else 96.0)
	var bar_gap := 6.0 if short_vp else 12.0
	var bottom_pad := 6.0 if short_vp else 10.0
	var zone_h := hp_h + bar_gap + up_h
	bottom_zone.offset_top = -(zone_h + bottom_pad)
	bottom_zone.offset_bottom = -bottom_pad

	var show_emp: bool = game != null and bool(game.emp_ready)
	var emp_w := hp_h if show_emp else 0.0
	var emp_gap := 10.0 if show_emp else 0.0
	var hp_w := minf(760.0, maxf(220.0, bw - emp_w - emp_gap))
	var total := hp_w + emp_w + emp_gap
	var x0 := (bw - total) * 0.5
	hp_panel.position = Vector2(x0, 0)
	hp_panel.size = Vector2(hp_w, hp_h)
	if show_emp:
		emp_btn.position = Vector2(x0 + hp_w + emp_gap, 0)
		emp_btn.size = Vector2(emp_w, hp_h)
	var up_w := minf(820.0, bw)
	upgrade_panel.position = Vector2((bw - up_w) * 0.5, hp_h + bar_gap)
	upgrade_panel.size = Vector2(up_w, up_h)

	if boss_box != null:
		var boss_w := minf(460.0, vp.x - 32.0)
		boss_box.size = Vector2(boss_w, 0)
		boss_box.position = Vector2((vp.x - boss_w) * 0.5, content_top() + 4.0)
	boss_name.add_theme_font_size_override("font_size", 13 if UITheme.is_compact(vp) else 14)
	banner_label.add_theme_font_size_override("font_size", 24 if UITheme.is_compact(vp) else 32)


func content_top() -> float:
	if top_zone == null or not is_instance_valid(top_zone):
		return Balance.ARENA_TOP
	var end_y := maxf(top_zone.get_global_rect().end.y, top_zone.offset_top + top_zone.offset_bottom)
	if _compact:
		end_y = maxf(end_y, top_zone.offset_top + 108.0)
	return maxf(Balance.ARENA_TOP - 30.0, end_y + 10.0)


func content_bottom() -> float:
	if bottom_zone == null or not is_instance_valid(bottom_zone):
		return Balance.ARENA_BOTTOM
	var vh := get_viewport().get_visible_rect().size.y
	var top_gap := maxf(vh - bottom_zone.get_global_rect().position.y, -bottom_zone.offset_top)
	return maxf(Balance.ARENA_BOTTOM, top_gap + 4.0)


func sync() -> void:
	if game == null:
		return
	if game.endless_mode:
		stage_label.text = "حالت بی‌نهایت"
		wave_label.text = "موج %s" % UITheme.fa(maxi(1, game.wave))
		wave_meter.set_state(4, clampi(((maxi(1, game.wave) - 1) % 10) + 1, 1, 10), game.wave_active, maxi(0, (maxi(1, game.wave) - 1) % 10))
	else:
		stage_label.text = "مرحله %s" % UITheme.fa(game.stage)
		wave_label.text = "موج %s از ۱۰" % UITheme.fa(maxi(1, game.wave))
		wave_meter.set_state(game.stage, maxi(1, game.wave), game.wave_active, game.stage_waves)

	var max_hp := maxf(game.reactor.max_hp, 1.0)
	var frac := clampf(game.reactor.hp / max_hp, 0.0, 1.0)
	hp_bar.max_value = max_hp
	hp_bar.value = game.reactor.hp
	hp_label.text = "%s/%s" % [UITheme.fa(ceili(game.reactor.hp)), UITheme.fa(ceili(max_hp))]
	var low := frac <= 0.25
	var warn := frac <= 0.5
	hp_bar.add_theme_stylebox_override("fill", _fill_low if low else (_fill_warn if warn else _fill_ok))
	hp_panel.add_theme_stylebox_override("panel", _hp_style_low if low else (_hp_style_warn if warn else _hp_style))
	var hp_col := UITheme.RED if low else (UITheme.YELLOW if warn else UITheme.CYAN)
	hp_label.add_theme_color_override("font_color", hp_col)
	hp_icon.color = hp_col
	hp_icon.queue_redraw()

	scrap_label.text = UIKit.money(int(Save.data["scrap"]))
	charge_label.text = UIKit.money(int(game.charge))
	speed_btn.visible = bool(Save.data.get("speed_unlocked", false))
	speed_btn.text = "%s×" % UITheme.fa(int(game.speed_mult))

	if game.emp_ready:
		emp_btn.visible = true
		if game.emp_cd > 0.0:
			emp_cd_label.text = UITheme.fa(ceili(game.emp_cd))
			emp_icon.color = UITheme.MUTED
			emp_btn.disabled = true
			emp_btn.tooltip_text = "بمب مغناطیسی — در حال شارژ"
		else:
			emp_cd_label.text = ""
			emp_icon.color = UITheme.CYAN if game.emp_armed else UITheme.YELLOW
			emp_btn.disabled = not game.running or game.paused
			emp_btn.tooltip_text = "محل انفجار را انتخاب کنید" if game.emp_armed else "بمب مغناطیسی — آماده"
		emp_icon.queue_redraw()
	else:
		emp_btn.visible = false

	if game.boss != null and is_instance_valid(game.boss):
		boss_box.visible = true
		boss_name.text = game.boss.display_name
		boss_hp_label.text = "%s / %s" % [UITheme.fa(ceili(game.boss.hp)), UITheme.fa(ceili(game.boss.max_hp))]
		boss_bar.max_value = game.boss.max_hp
		boss_bar.value = game.boss.hp
		var shielded: bool = game.boss.shield_on and game.boss.shield_max > 0.0
		boss_shield_bar.visible = shielded
		if shielded:
			boss_shield_bar.max_value = game.boss.shield_max
			boss_shield_bar.value = game.boss.shield_hp
	else:
		boss_box.visible = false
		boss_shield_bar.visible = false
	_last_boss = boss_box.visible

	if upgrade_panel != null:
		upgrade_panel.sync()
	var vp_sig := get_viewport().get_visible_rect().size
	var sig := "%d|%d|%d|%d|%d" % [
		int(vp_sig.x), int(vp_sig.y),
		1 if game.emp_ready else 0,
		1 if boss_box.visible else 0,
		1 if (Save.is_unlocked("defense") or Save.is_unlocked("utility")) else 0,
	]
	if sig != _layout_sig:
		_layout_sig = sig
		_layout()
	var top := content_top()
	banner_holder.offset_top = top + (66.0 if boss_box.visible else 8.0)
	banner_holder.offset_bottom = banner_holder.offset_top + 84.0


func set_boss(_e) -> void:
	sync()


func banner(text: String, color: Color = UITheme.TEXT, size := 32) -> void:
	banner_label.text = text
	banner_label.add_theme_font_size_override("font_size", size)
	banner_label.add_theme_color_override("font_color", color)
	banner_label.modulate = Color(1, 1, 1, 1)
	banner_sub_label.text = ""
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.5).set_delay(1.2)


func banner_sub(text: String) -> void:
	banner_sub_label.text = text


func screen_flash(color: Color, alpha := 0.5, dur := 0.8) -> void:
	var f := ColorRect.new()
	f.color = Color(color.r, color.g, color.b, 0.0)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(f)
	var tw := create_tween()
	tw.tween_property(f, "color:a", alpha, 0.10)
	tw.tween_property(f, "color:a", 0.0, maxf(0.15, dur - 0.1))
	tw.tween_callback(f.queue_free)


# --- modal screens ---------------------------------------------------------
func close_overlays() -> void:
	for c in overlays.get_children():
		c.queue_free()


func show_pause() -> void:
	close_overlays()
	Dialogs.pause(game, overlays)


func show_cards(count: int, on_done: Callable) -> void:
	close_overlays()
	var cp := CardPanel.new()
	cp.game = game
	cp.needed = count
	cp.on_done = on_done
	overlays.add_child(cp)


func show_game_over(opts: Variant = false) -> void:
	close_overlays()
	Dialogs.game_over(game, overlays, opts)


func show_victory(on_endless := Callable()) -> void:
	close_overlays()
	Dialogs.victory(game, overlays, on_endless)
