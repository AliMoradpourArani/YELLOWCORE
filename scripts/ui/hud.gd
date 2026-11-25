extends CanvasLayer
class_name GameHUD
## Three-zone gameplay HUD: top status rail (pause / wave progress / currency),
## unobstructed playfield, bottom rail (health above the in-run upgrade strip).
## Hosts every modal screen on the shared overlay layer.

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
var upgrade_panel: UpgradePanel

var emp_btn: Button
var emp_icon: GeometryIcon
var emp_cd_label: Label

var boss_box: VBoxContainer
var boss_name: Label
var boss_hp_label: Label
var boss_bar: ProgressBar

var banner_label: Label
var banner_sub_label: Label
var banner_holder: VBoxContainer

var _banner_tween: Tween
var _hp_style: StyleBoxFlat
var _hp_style_warn: StyleBoxFlat
var _hp_style_low: StyleBoxFlat
var _fill_ok: StyleBoxFlat
var _fill_warn: StyleBoxFlat
var _fill_low: StyleBoxFlat
var _last_boss := false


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
	currencies.add_child(_currency("lightning", charge_label, UITheme.CYAN))
	scrap_label = UIKit.label("۰", 13, UITheme.YELLOW, "semi")
	currencies.add_child(_currency("scrap", scrap_label, UITheme.YELLOW))


func _currency(kind: String, l: Label, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.pill_sb(accent))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UIKit.row(5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UIKit.glyph(kind, accent, 14.0, 2.0))
	h.add_child(l)
	p.add_child(h)
	return p


func _build_bottom() -> void:
	bottom_zone = Control.new()
	bottom_zone.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_zone.offset_left = 12.0
	bottom_zone.offset_right = -12.0
	bottom_zone.offset_top = -140.0
	bottom_zone.offset_bottom = -8.0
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
	hp_panel.size = Vector2(300, 30)
	bottom_zone.add_child(hp_panel)

	var hp_row := UIKit.row(7)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_icon = UIKit.glyph("heart", UITheme.CYAN, 15.0, 2.0)
	hp_row.add_child(hp_icon)
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(80, 10)
	hp_bar.show_percentage = false
	hp_bar.max_value = 100
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.add_theme_stylebox_override("fill", _fill_ok)
	hp_row.add_child(hp_bar)
	hp_label = UIKit.label("۱۰۰/۱۰۰", 12, UITheme.TEXT, "semi")
	hp_row.add_child(hp_label)

	emp_btn = UIKit.glyph_btn("bomb", func(): game.arm_emp(), 30.0, UITheme.YELLOW)
	emp_btn.tooltip_text = "بمب EMP"
	emp_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emp_btn.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hp_row.add_child(emp_btn)
	emp_icon = emp_btn.get_child(0) as GeometryIcon
	emp_cd_label = UIKit.label("", 9, UITheme.TEXT, "bold")
	emp_cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emp_cd_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	emp_cd_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	emp_cd_label.offset_bottom = 1.0
	emp_cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emp_btn.add_child(emp_cd_label)
	hp_panel.add_child(hp_row)

	upgrade_panel = UpgradePanel.new()
	upgrade_panel.game = game
	upgrade_panel.position = Vector2(0, 38)
	upgrade_panel.size = Vector2(300, 86)
	bottom_zone.add_child(upgrade_panel)


func _hp_panel_sb(border: Color) -> StyleBoxFlat:
	var sb := UITheme.panel_sb(Color("#0a111c"), 10, border, 1)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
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
	currencies.position = Vector2(tw - cw, 6)
	var left := pause_btn.position.x + pause_btn.size.x + 10.0
	var right := tw - cw - 10.0
	var span := maxf(70.0, right - left)
	var block_w := minf(460.0, span)
	wave_block.position = Vector2(left + (span - block_w) * 0.5, 0)
	wave_block.size = Vector2(block_w, 56)

	var bw := bottom_zone.size.x
	if bw <= 1.0:
		bw = vp.x - 24.0
	var hp_w := minf(760.0, bw)
	hp_panel.position = Vector2((bw - hp_w) * 0.5, 0)
	hp_panel.size = Vector2(hp_w, 30)
	var up_w := minf(820.0, bw)
	upgrade_panel.position = Vector2((bw - up_w) * 0.5, 38)
	upgrade_panel.size = Vector2(up_w, 86)

	if boss_box != null:
		var boss_w := minf(460.0, vp.x - 32.0)
		boss_box.size = Vector2(boss_w, 0)
		boss_box.position = Vector2((vp.x - boss_w) * 0.5, content_top() + 4.0)
	boss_name.add_theme_font_size_override("font_size", 13 if UITheme.is_compact(vp) else 14)
	banner_label.add_theme_font_size_override("font_size", 24 if UITheme.is_compact(vp) else 32)


func content_top() -> float:
	if top_zone == null or not is_instance_valid(top_zone):
		return Balance.ARENA_TOP
	return maxf(Balance.ARENA_TOP - 30.0, top_zone.get_global_rect().end.y + 8.0)


func content_bottom() -> float:
	if bottom_zone == null or not is_instance_valid(bottom_zone):
		return Balance.ARENA_BOTTOM
	var vh := get_viewport().get_visible_rect().size.y
	return maxf(Balance.ARENA_BOTTOM, vh - bottom_zone.get_global_rect().position.y + 4.0)


func sync() -> void:
	if game == null:
		return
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
			emp_btn.tooltip_text = "بمب EMP — در حال شارژ"
		else:
			emp_cd_label.text = ""
			emp_icon.color = UITheme.CYAN if game.emp_armed else UITheme.YELLOW
			emp_btn.disabled = not game.running or game.paused
			emp_btn.tooltip_text = "محل انفجار را انتخاب کنید" if game.emp_armed else "بمب EMP — آماده"
		emp_icon.queue_redraw()
	else:
		emp_btn.visible = false

	if game.boss != null and is_instance_valid(game.boss):
		boss_box.visible = true
		boss_name.text = game.boss.display_name
		boss_hp_label.text = "%s / %s" % [UITheme.fa(ceili(game.boss.hp)), UITheme.fa(ceili(game.boss.max_hp))]
		boss_bar.max_value = game.boss.max_hp
		boss_bar.value = game.boss.hp
	else:
		boss_box.visible = false
	_last_boss = boss_box.visible

	if upgrade_panel != null:
		upgrade_panel.sync()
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
	cp.needed = count
	cp.on_done = on_done
	overlays.add_child(cp)


func show_game_over() -> void:
	close_overlays()
	Dialogs.game_over(game, overlays)


func show_victory() -> void:
	close_overlays()
	Dialogs.victory(game, overlays)
