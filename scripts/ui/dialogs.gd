extends RefCounted
class_name Dialogs
## All modal screens: pause, settings, leaderboard, permanent + temporary
## upgrades, game over and victory. Built programmatically with the shared kit.

const CARD_META := {
	"barrel": {"name": "لولهٔ توپ", "desc": "آسیب هر شلیک", "icon": "barrel", "color": Color("#ffd24a"), "per": 20},
	"lens": {"name": "لنز هدف‌گیری", "desc": "برد شلیک", "icon": "lens", "color": Color("#46d9d2"), "per": 8},
	"capacitor": {"name": "خازن", "desc": "سرعت شلیک", "icon": "capacitor", "color": Color("#4c8dff"), "per": 12},
}


# ===========================================================================
# Base modal
# ===========================================================================
static func base(parent: Control, title_text: String, width := 560.0, dismissible := true, on_close := Callable()) -> Dictionary:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = UITheme.get_theme()
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.set_meta("overlay", true)
	parent.add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.016, 0.027, 0.05, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_sb(UITheme.PANEL, 20, UITheme.LINE, 1))
	panel.custom_minimum_size = Vector2(minf(width, maxf(300.0, parent.get_viewport_rect().size.x - 32.0)), 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pad.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	var t := UIKit.title(title_text, 24)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if dismissible:
		var close := UIKit.btn("بستن", _close.bind(root, on_close), false, 34)
		close.custom_minimum_size = Vector2(64, 34)
		close.add_theme_font_size_override("font_size", 13)
		head.add_child(close)
	vb.add_child(UIKit.hline())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body)

	return {"root": root, "body": body, "panel": panel, "head": head}


static func _close(root: Control, on_close: Callable) -> void:
	Snd.play("click")
	root.queue_free()
	if on_close.is_valid():
		on_close.call()


static func clear_overlays(parent: Control) -> void:
	for c in parent.get_children():
		if c.has_meta("overlay"):
			c.queue_free()


static func _stat_line(name: String, value: String, accent := UITheme.TEXT) -> Control:
	var h := UIKit.row(8)
	h.add_child(UIKit.label(name, 15, UITheme.MUTED))
	h.add_child(UIKit.spacer())
	h.add_child(UIKit.label(value, 18, accent, "semi"))
	return h


static func confirm(parent: Control, title_text: String, text: String, yes_text: String, on_yes: Callable) -> void:
	var d := base(parent, title_text, 420.0, true)
	var body: VBoxContainer = d["body"]
	var root: Control = d["root"]
	body.add_child(UIKit.label(text, 15, UITheme.TEXT))
	body.add_child(UIKit.gap(6))
	var row := UIKit.row(10)
	row.add_child(UIKit.btn(yes_text, func():
		root.queue_free()
		on_yes.call()
	, true, 44))
	row.add_child(UIKit.btn("انصراف", func(): root.queue_free(), false, 44))
	body.add_child(row)


# ===========================================================================
# Pause
# ===========================================================================
static func pause(game, parent: Control) -> void:
	var d := base(parent, "توقف", 420.0, true, game.resume)
	var body: VBoxContainer = d["body"]
	body.add_child(UIKit.btn("ادامه", game.resume, true, 50))
	body.add_child(UIKit.btn("شروع دوبارهٔ مرحله", func():
		clear_overlays(parent)
		game.restart_stage()
	, false, 44))
	body.add_child(UIKit.btn("تنظیمات", func(): settings(parent), false, 44))
	body.add_child(UIKit.btn("بازگشت به منوی اصلی", func(): _confirm_abandon(game, parent), false, 44))


static func _confirm_abandon(game, parent: Control) -> void:
	confirm(parent, "بازگشت به منو", "پیشرفت این تلاش از بین می‌رود. بازمی‌گردید؟", "بله، بازگشت", func():
		clear_overlays(parent)
		game.abandon()
	)


# ===========================================================================
# Game over / victory
# ===========================================================================
static func game_over(game, parent: Control) -> void:
	var d := base(parent, "پایان بازی", 520.0, false)
	var body: VBoxContainer = d["body"]
	body.add_child(UIKit.label("هسته از بین رفت", 18, UITheme.RED, "semi"))
	body.add_child(UIKit.label("مرحله %s • موج %s از ۱۰" % [UITheme.fa(game.stage), UITheme.fa(game.wave)], 16, UITheme.TEXT))
	body.add_child(UIKit.hline())
	body.add_child(_stat_line("امتیاز این تلاش", UIKit.money(game.attempt_score()), UITheme.YELLOW))
	body.add_child(_stat_line("اعتبار کسب‌شده", UIKit.money(game.scrap_earned)))
	body.add_child(_stat_line("اعتبار کل", UIKit.money(int(Save.data["scrap"]))))
	body.add_child(UIKit.hline())
	body.add_child(UIKit.btn("تلاش دوباره از نقطهٔ ذخیره", func():
		clear_overlays(parent)
		game.restart_stage()
	, true, 50))
	body.add_child(UIKit.btn("منوی اصلی", func():
		clear_overlays(parent)
		game.abandon()
	, false, 44))


static func victory(game, parent: Control) -> void:
	var d := base(parent, "پیروزی", 560.0, false)
	var body: VBoxContainer = d["body"]
	body.add_child(UIKit.label("هسته نجات یافت!", 22, UITheme.YELLOW, "bold"))
	body.add_child(UIKit.label("هر چهار مرحله و هر چهار رئیس شکست خوردند.", 15, UITheme.TEXT))
	body.add_child(UIKit.hline())
	body.add_child(_stat_line("امتیاز نهایی", UIKit.money(Save.total_score()), UITheme.YELLOW))
	body.add_child(_stat_line("موج‌های کامل‌شده", UITheme.fa(40)))
	body.add_child(_stat_line("رئیس‌های شکست‌خورده", UITheme.fa(4)))
	body.add_child(_stat_line("نقطه‌های ذخیره", UITheme.fa(4) + " از ۴"))
	body.add_child(_stat_line("اعتبار کل", UIKit.money(int(Save.data["scrap"]))))
	body.add_child(UIKit.hline())
	body.add_child(UIKit.btn("بازگشت به منوی اصلی", func():
		clear_overlays(parent)
		game.abandon()
	, true, 50))


# ===========================================================================
# Leaderboard
# ===========================================================================
static func leaderboard(parent: Control) -> void:
	var d := base(parent, "جدول امتیازات", 620.0, true)
	var body: VBoxContainer = d["body"]
	var head := UIKit.row(8)
	head.add_child(UIKit.label("نام بازیکن", 13, UITheme.MUTED))
	head.add_child(UIKit.spacer())
	head.add_child(UIKit.label("امتیاز", 13, UITheme.MUTED))
	body.add_child(head)

	var list := UIKit.col(6)
	for row in Board.top(10):
		list.add_child(_score_row(row))
	body.add_child(UIKit.scroll(list, 320.0))

	body.add_child(UIKit.hline())
	body.add_child(UIKit.label("رتبهٔ شما", 13, UITheme.MUTED))
	body.add_child(_score_row(Board.my_row()))

	if not Board.is_online():
		body.add_child(UIKit.label("حالت آفلاین — امتیازها روی همین دستگاه ذخیره می‌شوند.", 13, UITheme.MUTED))
	else:
		body.add_child(UIKit.btn("به‌روزرسانی", func():
			Board.refresh(true)
			clear_overlays(parent)
			leaderboard(parent)
		, false, 40))


static func _score_row(row: Dictionary) -> Control:
	var me: bool = bool(row.get("me", false))
	var rank_n := int(row.get("rank", 0))
	var medal := rank_n >= 1 and rank_n <= 3
	var accent := UITheme.YELLOW
	if rank_n == 2:
		accent = UITheme.SILVER
	elif rank_n == 3:
		accent = UITheme.BRONZE
	if not medal and me:
		accent = UITheme.YELLOW
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.pill_sb(accent if (medal or me) else UITheme.LINE))
	p.custom_minimum_size = Vector2(0, 46 if rank_n == 1 else (38 if medal else 32))
	var h := UIKit.row(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	if medal:
		var icon_px := 24.0 if rank_n == 1 else 19.0
		h.add_child(UIKit.glyph("medal", accent, icon_px, 2.2))
	var rank := UIKit.label(UITheme.fa(rank_n), 15 if rank_n == 1 else 13, accent if medal or me else UITheme.MUTED, "bold" if rank_n == 1 else "semi")
	rank.custom_minimum_size = Vector2(26, 0)
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(rank)
	var name_label := UIKit.label(str(row.get("name", "")), 17 if rank_n == 1 else 15, UITheme.TEXT, "bold" if rank_n <= 1 else ("semi" if me or medal else "regular"))
	h.add_child(name_label)
	h.add_child(UIKit.spacer())
	h.add_child(UIKit.label(UIKit.money(int(row.get("score", 0))), 18 if rank_n == 1 else 15, accent if (medal or me) else UITheme.TEXT, "semi"))
	p.add_child(h)
	return p


# ===========================================================================
# Profile / first-launch registration
# ===========================================================================
static func _name_input(initial: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = initial
	e.placeholder_text = "نام شما"
	e.max_length = 24
	e.custom_minimum_size = Vector2(0, 44)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.alignment = HORIZONTAL_ALIGNMENT_LEFT # mirrored to the right inside an RTL layout
	e.caret_blink = true
	e.add_theme_font_override("font", UITheme.font("regular"))
	e.add_theme_font_size_override("font_size", 17)
	return e


static func name_registration(parent: Control, on_saved: Callable) -> void:
	var d := base(parent, "به YELLOWCORE خوش آمدید", 480.0, false)
	var body: VBoxContainer = d["body"]
	var root: Control = d["root"]
	body.add_child(UIKit.label("نام بازیکن خود را وارد کنید. این نام در جدول امتیازات نمایش داده می‌شود.", 14, UITheme.TEXT))
	var edit := _name_input("")
	body.add_child(edit)
	body.add_child(UIKit.label("۱ تا ۲۴ نویسه — نام فارسی پشتیبانی می‌شود.", 12, UITheme.MUTED))
	var err := UIKit.label("", 12, UITheme.RED)
	body.add_child(err)
	var save_btn := UIKit.btn("شروع بازی", func():
		if Save.set_player_name(edit.text):
			root.queue_free()
			on_saved.call()
		else:
			err.text = "نام نمی‌تواند خالی باشد."
			Snd.play("deny")
	, true, 48)
	save_btn.disabled = true
	edit.text_changed.connect(func(t: String):
		save_btn.disabled = not Save.is_valid_name(t)
		err.text = ""
	)
	body.add_child(save_btn)
	edit.call_deferred("grab_focus")


static func profile(parent: Control, on_close := Callable()) -> void:
	var d := base(parent, "پروفایل بازیکن", 500.0, true, on_close)
	var body: VBoxContainer = d["body"]
	var head := UIKit.row(10)
	head.add_child(UIKit.glyph("profile", UITheme.YELLOW, 38.0, 2.2))
	var name_box := UIKit.col(1)
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := UIKit.label(str(Save.data["player_name"]), 21, UITheme.TEXT, "bold")
	name_box.add_child(name_label)
	name_box.add_child(UIKit.label("نام نمایشی شما", 12, UITheme.MUTED))
	head.add_child(name_box)
	body.add_child(head)

	body.add_child(UIKit.hline())
	body.add_child(_stat_line("امتیاز کل", UIKit.money(Save.total_score()), UITheme.YELLOW))
	body.add_child(_stat_line("نقطهٔ ذخیره", "مرحلهٔ %s" % UITheme.fa(maxi(1, Save.checkpoint()))))
	body.add_child(_stat_line("اعتبار فعلی", UIKit.money(int(Save.data["scrap"]))))

	body.add_child(UIKit.hline())
	body.add_child(UIKit.label("تغییر نام", 15, UITheme.TEXT, "semi"))
	var edit := _name_input(str(Save.data["player_name"]))
	var hint := UIKit.label("", 12, UITheme.MUTED)
	body.add_child(edit)
	body.add_child(hint)
	var row := UIKit.row(10)
	var save_btn := UIKit.btn("ذخیرهٔ نام", func():
		if Save.set_player_name(edit.text):
			name_label.text = str(Save.data["player_name"])
			hint.text = "نام ذخیره شد."
			hint.add_theme_color_override("font_color", UITheme.CYAN)
			Snd.play("buy")
			if on_close.is_valid():
				on_close.call()
		else:
			hint.text = "نام باید بین ۱ تا ۲۴ نویسه باشد."
			hint.add_theme_color_override("font_color", UITheme.RED)
			Snd.play("deny")
	, true, 44)
	body.add_child(save_btn)
	row.add_child(UIKit.btn("تنظیمات", func(): Snd.play("click"); settings(parent), false, 44))
	row.add_child(UIKit.btn("جدول امتیازات", func(): Snd.play("click"); leaderboard(parent), false, 44))
	body.add_child(row)


# ===========================================================================
# Settings
# ===========================================================================
static func settings(parent: Control) -> void:
	var d := base(parent, "تنظیمات", 520.0, true)
	var body: VBoxContainer = d["body"]

	body.add_child(UIKit.label("صدای بازی", 15, UITheme.TEXT, "semi"))
	var vol_row := UIKit.row(10)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(Save.data["settings"]["volume"])
	slider.custom_minimum_size = Vector2(220, 26)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var vol_label := UIKit.label(UITheme.pct(float(Save.data["settings"]["volume"])), 14, UITheme.MUTED)
	slider.value_changed.connect(func(v: float):
		Save.data["settings"]["volume"] = v
		Snd.set_volume(v)
		vol_label.text = UITheme.pct(v)
	)
	slider.drag_ended.connect(func(_changed: bool):
		Save.save_game()
		Snd.play("click")
	)
	vol_row.add_child(slider)
	vol_row.add_child(vol_label)
	body.add_child(vol_row)

	var mute_row := UIKit.row(10)
	mute_row.add_child(UIKit.label("وضعیت صدا", 14, UITheme.MUTED))
	mute_row.add_child(UIKit.spacer())
	var mute_btn: Button
	mute_btn = UIKit.btn("قطع صدا" if not Save.is_muted() else "وصل صدا", func():
		var m := not Save.is_muted()
		if not m:
			Save.set_muted(false)
			Snd.play("click")
		else:
			Snd.play("click")
			Save.set_muted(true)
		mute_btn.text = "قطع صدا" if not Save.is_muted() else "وصل صدا"
	, false, 38)
	mute_row.add_child(mute_btn)
	body.add_child(mute_row)

	body.add_child(UIKit.hline())
	body.add_child(UIKit.label("نام بازیکن", 15, UITheme.TEXT, "semi"))
	var name_row := UIKit.row(8)
	var name_edit := _name_input(str(Save.data["player_name"]))
	var name_hint := UIKit.label("", 12, UITheme.MUTED)
	name_row.add_child(name_edit)
	name_row.add_child(UIKit.btn("ذخیره", func():
		if Save.set_player_name(name_edit.text):
			name_hint.text = "نام ذخیره شد."
			name_hint.add_theme_color_override("font_color", UITheme.CYAN)
			Snd.play("buy")
		else:
			name_hint.text = "نام باید بین ۱ تا ۲۴ نویسه باشد."
			name_hint.add_theme_color_override("font_color", UITheme.RED)
			Snd.play("deny")
	, false, 42))
	body.add_child(name_row)
	body.add_child(name_hint)

	body.add_child(UIKit.hline())
	body.add_child(UIKit.btn("بازنشانی کامل پیشرفت", func():
		confirm(parent, "بازنشانی پیشرفت", "همهٔ ارتقاها، کارت‌ها، نقطه‌های ذخیره و امتیازها پاک می‌شوند. نام و تنظیمات صدا حفظ می‌شوند. مطمئن هستید؟", "بله، پاک کن", func():
			Save.reset_progress()
			clear_overlays(parent)
			Snd.play("deny")
		)
	, false, 42))


static func _speed_row(parent: Control, on_bought: Callable) -> Control:
	var row := UIKit.row(10)
	var info := UIKit.col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var unlocked := bool(Save.data["speed_unlocked"])
	info.add_child(UIKit.label("سرعت دوبرابر", 15, UITheme.TEXT, "semi"))
	info.add_child(UIKit.label("فعال است — با دکمهٔ ×۱ در بازی تغییر دهید." if unlocked else "با خرید، امکان تغییر سرعت بازی را دارید.", 13, UITheme.MUTED))
	row.add_child(info)
	if unlocked:
		row.add_child(UIKit.pill("فعال", UITheme.CYAN))
	else:
		var price := UIKit.row(4)
		price.add_child(UIKit.glyph("scrap", UITheme.YELLOW, 15.0, 2.0))
		var b := UIKit.btn(UIKit.money(Balance.SPEED_UNLOCK_COST), func():
			if Save.unlock_speed():
				Snd.play("buy")
				_purchase_pop(parent, "سرعت فعال شد", UITheme.CYAN)
				clear_overlays(parent)
				on_bought.call()
			else:
				Snd.play("deny")
		, false, 38)
		b.custom_minimum_size = Vector2(64, 38)
		b.disabled = int(Save.data["scrap"]) < Balance.SPEED_UNLOCK_COST
		price.add_child(b)
		row.add_child(price)
	return row


# ===========================================================================
# Permanent upgrades
# ===========================================================================
static func permanent_upgrades(parent: Control, game = null, on_close := Callable()) -> void:
	var d := base(parent, "ارتقاهای دائمی", 660.0, true, on_close)
	var body: VBoxContainer = d["body"]
	var wallet := UIKit.row(8)
	wallet.add_child(UIKit.glyph("scrap", UITheme.YELLOW, 20.0, 2.2))
	wallet.add_child(UIKit.label(UIKit.money(int(Save.data["scrap"])), 21, UITheme.YELLOW, "bold"))
	wallet.add_child(UIKit.spacer())
	wallet.add_child(UIKit.label("فقط از منوی اصلی", 12, UITheme.MUTED))
	body.add_child(wallet)

	var rows := UIKit.col(4)
	var stats := [
		{"id": "damage", "name": "قدرت آسیب", "desc": "آسیب هر گلوله", "effect": "+۱۰٪ در هر سطح", "icon": "sword", "color": UITheme.YELLOW},
		{"id": "range", "name": "برد شلیک", "desc": "شعاع هدف‌گیری", "effect": "+۵٪ در هر سطح", "icon": "target", "color": UITheme.CYAN},
		{"id": "rate", "name": "سرعت شلیک", "desc": "تعداد شلیک در ثانیه", "effect": "+۸٪ در هر سطح", "icon": "arrow", "color": UITheme.BLUE},
		{"id": "hp", "name": "سلامت هسته", "desc": "جان هسته", "effect": "+۲۰ در هر سطح", "icon": "heart", "color": UITheme.RED},
		{"id": "charge", "name": "شارژ اولیه", "desc": "انرژی شروع هر مرحله", "effect": "+۲۵ در هر سطح", "icon": "lightning", "color": UITheme.CYAN},
		{"id": "regen", "name": "بازسازی سلامت", "desc": "بازیابی جان در هر ثانیه", "effect": "+۰٫۳ در هر سطح", "icon": "heart", "color": Color("#46d9a2")},
	]
	for meta in stats:
		rows.add_child(_perm_row(meta, parent, game, on_close))
	body.add_child(rows)
	body.add_child(UIKit.hline())
	body.add_child(_speed_row(parent, func():
		clear_overlays(parent)
		permanent_upgrades(parent, game, on_close)
	))
	body.add_child(UIKit.btn("بازگشت", _close.bind(d["root"], on_close), false, 44))


static func _perm_row(meta: Dictionary, parent: Control, game, on_close: Callable) -> Control:
	var stat := str(meta["id"])
	var lvl := Save.perm_level(stat)
	var accent: Color = meta["color"]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.pill_sb(UITheme.LINE))
	var h := UIKit.row(10)
	h.add_child(UIKit.glyph(str(meta["icon"]), accent, 22.0, 2.0))
	var info := UIKit.col(1)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UIKit.label(str(meta["name"]), 15, UITheme.TEXT, "semi"))
	var effect := "سطح %s از %s" % [UITheme.fa(lvl), UITheme.fa(Balance.PERM_MAX)]
	if lvl < Balance.PERM_MAX:
		effect += " • %s" % str(meta["effect"])
	else:
		effect = "سطح حداکثر"
	info.add_child(UIKit.label(effect, 12, UITheme.MUTED))
	h.add_child(info)

	if lvl >= Balance.PERM_MAX:
		h.add_child(UIKit.pill("حداکثر", UITheme.CYAN))
	else:
		var cost := Balance.perm_cost(lvl)
		var price := UIKit.row(4)
		price.add_child(UIKit.glyph("scrap", UITheme.YELLOW, 15.0, 2.0))
		var b := UIKit.btn(UIKit.money(cost), _buy_perm.bind(stat, parent, game, on_close), false, 38)
		b.custom_minimum_size = Vector2(64, 38)
		b.disabled = int(Save.data["scrap"]) < cost
		price.add_child(b)
		h.add_child(price)
	p.add_child(h)
	p.tooltip_text = str(meta["desc"])
	return p


static func _buy_perm(stat: String, parent: Control, game, on_close: Callable) -> void:
	if Save.buy_perm(stat):
		Snd.play("buy")
		if game != null:
			game.apply_stats()
		_purchase_pop(parent, "سطح %s" % UITheme.fa(Save.perm_level(stat)), UITheme.YELLOW)
		clear_overlays(parent)
		permanent_upgrades(parent, game, on_close)
	else:
		Snd.play("deny")


static func _purchase_pop(parent: Control, text: String, accent: Color) -> void:
	var l := UIKit.label(text, 20, accent, "bold")
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.position = parent.size * 0.5 - Vector2(50, 18)
	l.modulate = Color(1, 1, 1, 0)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "modulate:a", 1.0, 0.08)
	tw.tween_property(l, "position:y", l.position.y - 52.0, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.45)
	tw.chain().tween_callback(l.queue_free)


# In-run upgrades are handled by the persistent UpgradePanel in the HUD.

