extends Control
class_name CardPanel
## Boss reward. The first boss grants one pick, later bosses grant two distinct
## picks. A single-pick reward applies on the first click; a two-pick reward
## highlights the first choice, waits for the second, then applies both.
## The chosen card(s) get a short activation beat before the next stage starts.

const CARD_W := 204.0
const CARD_H := 268.0
const FLY_GAP := 76.0

var game
var needed := 1
var on_done: Callable

var offered: Array = []
var picked: Array = []
## Guards the "apply exactly once" rule even if the animation is interrupted.
var applied := false

var _cards: HFlowContainer
var _panel: PanelContainer
var _dim: ColorRect
var _buttons: Dictionary = {}
var _states: Dictionary = {}
var _progress: Label
var _busy := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UITheme.get_theme()
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	set_meta("overlay", true)
	_offer()
	_build()


func _offer() -> void:
	var candidates: Array = []
	var weights: Dictionary = {}
	var low_hp: bool = game != null and game.reactor != null and game.reactor.max_hp > 0.0 and (game.reactor.hp / game.reactor.max_hp) < 0.65
	var stage_n: int = int(game.stage) if game != null else 1
	var slow_fire: bool = game != null and game.turret_interval() > 0.50
	for id in ["barrel", "lens", "capacitor", "nova", "dual_barrel", "ricochet", "leech"]:
		if Save.card_level(id) < Balance.CARD_MAX:
			candidates.append(id)
			var w := 1.0
			if id == "barrel":
				w += 0.55 + float(stage_n) * 0.2
			elif id == "capacitor" and slow_fire:
				w += 0.65
			elif id in ["nova", "dual_barrel"] and stage_n >= 2:
				w += 0.85
			elif id == "ricochet" and stage_n >= 2:
				w += 0.60
			elif id == "leech" and low_hp:
				w += 1.25
			weights[id] = w
	offered.clear()
	while offered.size() < 3 and not candidates.is_empty():
		var total_w := 0.0
		for cid in candidates:
			total_w += float(weights.get(cid, 1.0))
		var r := randf() * total_w
		var chosen := str(candidates[0])
		for cid in candidates:
			r -= float(weights.get(cid, 1.0))
			if r <= 0.0:
				chosen = str(cid)
				break
		offered.append(chosen)
		candidates.erase(chosen)
	needed = clampi(needed, 0, offered.size())


func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0.016, 0.027, 0.05, 0.82)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.panel_sb(UITheme.PANEL, UITheme.RADIUS_LG, UITheme.LINE, UITheme.BORDER))
	_panel.custom_minimum_size = Vector2(minf(760.0, maxf(320.0, get_viewport_rect().size.x - 28.0)), 0)
	center.add_child(_panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", UITheme.S6)
	pad.add_theme_constant_override("margin_right", UITheme.S6)
	pad.add_theme_constant_override("margin_top", UITheme.S5)
	pad.add_theme_constant_override("margin_bottom", UITheme.S5)
	_panel.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", UITheme.S3)
	pad.add_child(vb)

	var title := UIKit.title("پاداش رئیس", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub_text := "همهٔ کارت‌ها به حداکثر سطح رسیده‌اند"
	if needed == 1:
		sub_text = "یک کارت انتخاب کنید"
	elif needed > 1:
		sub_text = "دو کارت متفاوت انتخاب کنید"
	var sub_label := UIKit.label(sub_text, UITheme.FS_SM, UITheme.MUTED)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub_label)

	_progress = UIKit.label("", UITheme.FS_XS, UITheme.YELLOW, "semi")
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_progress)
	_refresh_progress()

	_cards = HFlowContainer.new()
	_cards.add_theme_constant_override("h_separation", UITheme.S3)
	_cards.add_theme_constant_override("v_separation", UITheme.S3)
	_cards.alignment = FlowContainer.ALIGNMENT_CENTER
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in offered:
		_cards.add_child(_card(id, false))

	# Three stacked cards do not fit a phone, so the card area scrolls instead
	# of pushing the confirm row off the bottom of the screen.
	var avail_w := minf(760.0, maxf(320.0, get_viewport_rect().size.x - 28.0)) - 48.0
	var cols := maxi(1, int((avail_w + UITheme.S3) / (CARD_W + UITheme.S3)))
	var rows := maxi(1, ceili(float(offered.size()) / float(cols)))
	var cards_h := float(rows) * CARD_H + float(maxi(0, rows - 1)) * UITheme.S3
	var max_h := clampf(get_viewport_rect().size.y - 250.0, 170.0, cards_h)
	vb.add_child(UIKit.scroll(_cards, max_h))

	if needed == 0:
		vb.add_child(UIKit.btn("ادامه", _finish, true, 48))


func _card(id: String, for_flight: bool) -> Button:
	var meta: Dictionary = Dialogs.CARD_META[id]
	var accent: Color = meta["color"]
	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD_W, CARD_H)
	b.add_theme_stylebox_override("normal", UITheme.card_sb(accent, for_flight))
	b.add_theme_stylebox_override("hover", UITheme.card_sb(accent, true))
	b.add_theme_stylebox_override("pressed", UITheme.card_sb(accent, true))
	b.add_theme_stylebox_override("focus", UITheme.focus_sb())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not for_flight:
		b.pressed.connect(_pick.bind(id))
		_buttons[id] = b

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override("margin_left", UITheme.S3)
	pad.add_theme_constant_override("margin_right", UITheme.S3)
	pad.add_theme_constant_override("margin_top", UITheme.S4)
	pad.add_theme_constant_override("margin_bottom", UITheme.S3)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UITheme.S2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(v)

	var icon := GeometryIcon.new()
	icon.kind = str(meta["icon"])
	icon.color = accent
	icon.custom_minimum_size = Vector2(64, 64)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)

	var name_label := UIKit.label(str(meta["name"]), UITheme.FS_LG, UITheme.TEXT, "bold")
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_label)

	var desc := UIKit.label(str(meta["desc"]), UITheme.FS_SM, UITheme.MUTED)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(desc)

	v.add_child(UIKit.vspacer())

	var lvl := Save.card_level(id)
	var level_label := UIKit.label("سطح %s از %s" % [UITheme.fa(lvl), UITheme.fa(Balance.CARD_MAX)], UITheme.FS_SM, accent, "semi")
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(level_label)

	var effect := UIKit.label(_card_effect_text(id), UITheme.FS_XS, UITheme.TEXT)
	effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(effect)

	var state_text := "دریافت شد" if for_flight else "برای انتخاب کلیک کنید"
	var state := UIKit.label(state_text, UITheme.FS_XS, accent if for_flight else UITheme.MUTED, "semi")
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(state)
	if not for_flight:
		_states[id] = state
	return b


## Real before → after value for this card, computed from live gameplay stats.
func _card_effect_text(id: String) -> String:
	var perm_d := Save.perm_level("damage")
	var perm_r := Save.perm_level("rate")
	var perm_g := Save.perm_level("range")
	var temp := {"damage": 0, "rate": 0, "range": 0}
	if game != null:
		temp = game.temp
	match id:
		"barrel":
			var before := Stats.damage(perm_d, Save.card_level("barrel"), int(temp["damage"]))
			var after := Stats.damage(perm_d, Save.card_level("barrel") + 1, int(temp["damage"]))
			return "آسیب %s ← %s" % [UITheme.dec(after), UITheme.dec(before)]
		"lens":
			var fb := Stats.range_frac(perm_g, Save.card_level("lens"), int(temp["range"]))
			var fa_ := Stats.range_frac(perm_g, Save.card_level("lens") + 1, int(temp["range"]))
			var vp := get_viewport_rect().size
			return "برد %s ← %s" % [UITheme.whole(Stats.range_px(fa_, vp)), UITheme.whole(Stats.range_px(fb, vp))]
		"capacitor":
			var rb := Stats.shots_per_second(perm_r, Save.card_level("capacitor"), int(temp["rate"]))
			var ra := Stats.shots_per_second(perm_r, Save.card_level("capacitor") + 1, int(temp["rate"]))
			return "شلیک %s ← %s در ثانیه" % [UITheme.dec(ra, 2), UITheme.dec(rb, 2)]
		"nova":
			var nl := mini(Save.card_level("nova") + 1, Balance.CARD_NOVA_BOLTS.size() - 1)
			return "%s گلوله هر %s ثانیه" % [UITheme.fa(int(Balance.CARD_NOVA_BOLTS[nl])), UITheme.dec(float(Balance.CARD_NOVA_COOLDOWN[nl]), 1)]
		"dual_barrel":
			var dl := mini(Save.card_level("dual_barrel") + 1, Balance.CARD_DUAL_MULT.size() - 1)
			return "شلیک دوجهته (%s درصد)" % UITheme.whole(float(Balance.CARD_DUAL_MULT[dl]) * 100.0)
		"ricochet":
			var rl := mini(Save.card_level("ricochet") + 1, Balance.CARD_RICOCHET_CHANCE.size() - 1)
			return "%s درصد پرش تیر" % UITheme.whole(float(Balance.CARD_RICOCHET_CHANCE[rl]) * 100.0)
		"leech":
			var ll := mini(Save.card_level("leech") + 1, Balance.CARD_LEECH_FRAC.size() - 1)
			return "ترمیم %s درصد جان" % UITheme.dec(float(Balance.CARD_LEECH_FRAC[ll]) * 100.0, 1)
		_:
			return "تقویت ویژه"


func _refresh_progress() -> void:
	if _progress == null:
		return
	if needed > 1:
		_progress.text = "انتخاب %s از %s" % [UITheme.fa(picked.size()), UITheme.fa(needed)]
	else:
		_progress.text = ""


func _refresh_selection() -> void:
	for id in _buttons.keys():
		var b: Button = _buttons[id]
		var meta: Dictionary = Dialogs.CARD_META[id]
		var accent: Color = meta["color"]
		var on := picked.has(id)
		b.add_theme_stylebox_override("normal", UITheme.card_sb(accent, on))
		var st: Label = _states.get(id)
		if st != null:
			st.text = "انتخاب شد" if on else "برای انتخاب کلیک کنید"
			st.add_theme_color_override("font_color", accent if on else UITheme.MUTED)
	_refresh_progress()


func _pick(id: String) -> void:
	if _busy or applied:
		return
	if Save.card_level(id) >= Balance.CARD_MAX:
		Snd.play("deny")
		return
	if needed <= 1:
		_commit([id])
		return
	if picked.has(id):
		picked.erase(id)
		Snd.play("click")
		_refresh_selection()
		return
	if picked.size() >= needed:
		return
	picked.append(id)
	Snd.play("click")
	_refresh_selection()
	if picked.size() >= needed:
		_commit(picked.duplicate())


func _commit(ids: Array) -> void:
	if _busy or applied or ids.is_empty():
		return
	_busy = true
	applied = true
	picked = ids.duplicate()
	var rects: Array = []
	for id in ids:
		var btn: Button = _buttons.get(id)
		if btn != null:
			rects.append(btn.get_global_rect())
		else:
			rects.append(Rect2(size * 0.5 - Vector2(CARD_W, CARD_H) * 0.5, Vector2(CARD_W, CARD_H)))
		Save.upgrade_card(str(id))
	Save.save_game()
	Snd.play("checkpoint")
	_animate(ids, rects)


## Closes the menu at once, keeps only the chosen cards and gives them a short,
## readable activation beat before the next stage begins.
func _animate(ids: Array, rects: Array) -> void:
	_dim.visible = false
	_panel.visible = false

	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)

	var n := ids.size()
	var max_total := maxf(120.0, size.x - 48.0)
	var fit := minf(1.0, max_total / (float(n) * CARD_W + float(n - 1) * FLY_GAP))
	var total_w := (float(n) * CARD_W + float(n - 1) * FLY_GAP) * fit
	var start_x := (size.x - total_w) * 0.5
	var base_y := (size.y - CARD_H * fit) * 0.5
	var flies: Array = []
	var halos: Array = []

	for i in n:
		var id := str(ids[i])
		var rect: Rect2 = rects[i]
		var meta: Dictionary = Dialogs.CARD_META[id]
		var accent: Color = meta["color"]

		var fly := _card(id, true)
		fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fly.size = Vector2(CARD_W, CARD_H)
		fly.position = rect.position
		fly.pivot_offset = Vector2(CARD_W, CARD_H) * 0.5
		fly.scale = Vector2(fit, fit)
		stage.add_child(fly)
		flies.append(fly)

		var halo := Panel.new()
		halo.add_theme_stylebox_override("panel", UITheme.panel_sb(Color(accent.r, accent.g, accent.b, 0.10), UITheme.RADIUS_LG, accent, 3))
		halo.size = Vector2(CARD_W, CARD_H)
		halo.position = rect.position
		halo.pivot_offset = Vector2(CARD_W, CARD_H) * 0.5
		halo.scale = Vector2(fit, fit)
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		halo.modulate = Color(1, 1, 1, 0)
		stage.add_child(halo)
		stage.move_child(halo, fly.get_index())
		halos.append(halo)

	var tw := create_tween()
	tw.set_parallel(true)
	for i in n:
		var target := Vector2(start_x + float(i) * (CARD_W + FLY_GAP) * fit, base_y)
		tw.tween_property(flies[i], "position", target, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(halos[i], "position", target, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(halos[i], "modulate:a", 1.0, 0.14).set_delay(0.12)
		tw.tween_property(flies[i], "scale", Vector2(fit * 1.12, fit * 1.12), 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished

	# Activation: the halos pulse outward, the cards flash and lift slightly.
	Snd.play("buy", 0.0)
	var pulse := create_tween()
	pulse.set_parallel(true)
	for i in n:
		pulse.tween_property(halos[i], "scale", Vector2(fit * 1.55, fit * 1.55), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pulse.tween_property(halos[i], "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pulse.tween_property(flies[i], "scale", Vector2(fit * 1.18, fit * 1.18), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pulse.tween_property(flies[i], "modulate", Color(1.45, 1.45, 1.35, 1.0), 0.10)
		pulse.chain().tween_property(flies[i], "modulate", Color(1, 1, 1, 1), 0.22)
	await pulse.finished

	var out := create_tween()
	out.set_parallel(true)
	for i in n:
		out.tween_property(flies[i], "modulate:a", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		out.tween_property(flies[i], "scale", Vector2(fit * 1.42, fit * 1.42), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		out.tween_property(flies[i], "position:y", base_y - 18.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await out.finished

	_finish()


func _finish() -> void:
	if not is_inside_tree():
		return
	var cb := on_done
	queue_free()
	if cb.is_valid():
		cb.call()
