extends RefCounted
class_name Dialogs
## All modal screens: pause, settings, leaderboard, permanent + temporary
## upgrades, game over and victory. Built programmatically with the shared kit.

const CARD_META := {
	"barrel": {"name": "لولهٔ توپ", "desc": "آسیب هر شلیک", "icon": "barrel", "color": Color("#ffd24a"), "per": 20},
	"lens": {"name": "لنز هدف‌گیری", "desc": "برد شلیک", "icon": "lens", "color": Color("#46d9d2"), "per": 8},
	"capacitor": {"name": "خازن", "desc": "سرعت شلیک", "icon": "capacitor", "color": Color("#4c8dff"), "per": 12},
	"nova": {"name": "دایرهٔ آتش", "desc": "شلیک هم‌زمان به تمام جهات", "icon": "nova", "color": Color("#46d9d2"), "per": 1},
	"dual_barrel": {"name": "لولهٔ دوطرفه", "desc": "شلیک هم‌زمان از جلو و پشت", "icon": "dual_barrel", "color": Color("#ffd24a"), "per": 1},
	"ricochet": {"name": "تیر کمانه‌دار", "desc": "پرش گلوله به دشمن مجاور", "icon": "ricochet", "color": Color("#9b6bff"), "per": 1},
	"leech": {"name": "هستهٔ جاذب", "desc": "بازیابی سلامت در نابودی دشمنان", "icon": "leech", "color": Color("#3fe07d"), "per": 1},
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
	pad.add_theme_constant_override("margin_left", 26)
	pad.add_theme_constant_override("margin_right", 26)
	pad.add_theme_constant_override("margin_top", 22)
	pad.add_theme_constant_override("margin_bottom", 22)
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
	body.add_child(UIKit.btn("شروع دوباره", func():
		clear_overlays(parent)
		game.restart_run()
	, false, 44))
	body.add_child(UIKit.btn("بازگشت به منوی اصلی", func(): _confirm_abandon(game, parent), false, 44))


static func _confirm_abandon(game, parent: Control) -> void:
	confirm(parent, "بازگشت به منو", "پیشرفت این تلاش از بین می‌رود. بازمی‌گردید؟", "بله، بازگشت", func():
		clear_overlays(parent)
		game.abandon()
	)


# ===========================================================================
# Game over / victory
# ===========================================================================
static func game_over(game, parent: Control, opts: Variant = false) -> void:
	var first_defeat := false
	var near_miss := ""
	var new_record := false
	if typeof(opts) == TYPE_BOOL:
		first_defeat = bool(opts)
	elif typeof(opts) == TYPE_DICTIONARY:
		var od: Dictionary = opts
		first_defeat = bool(od.get("first_defeat", false))
		near_miss = str(od.get("near_miss", ""))
		new_record = bool(od.get("new_record", false))
	var d := base(parent, "پایان بازی", 520.0, false)
	var body: VBoxContainer = d["body"]
	body.add_child(UIKit.label("هسته از بین رفت", 18, UITheme.RED, "semi"))
	if game.get("endless_mode"):
		body.add_child(UIKit.label("حالت بی‌نهایت • موج %s" % UITheme.fa(game.wave), 16, UITheme.CYAN))
	else:
		body.add_child(UIKit.label("مرحله %s • موج %s از ۱۰" % [UITheme.fa(game.stage), UITheme.fa(game.wave)], 16, UITheme.TEXT))
	body.add_child(UIKit.hline())
	body.add_child(_stat_line("امتیاز این تلاش", UIKit.money(game.attempt_score()), UITheme.YELLOW))
	body.add_child(_stat_line("اعتبار کسب‌شده", UIKit.money(game.scrap_earned)))
	body.add_child(_stat_line("اعتبار کل", UIKit.money(int(Save.data["scrap"]))))
	if near_miss != "":
		var nm_box := PanelContainer.new()
		var nm_sb := UITheme.panel_sb(Color("#1c1522"), UITheme.RADIUS_SM, Color("#ff9a3d"), 1)
		nm_sb.content_margin_left = 12
		nm_sb.content_margin_right = 12
		nm_sb.content_margin_top = 8
		nm_sb.content_margin_bottom = 8
		nm_box.add_theme_stylebox_override("panel", nm_sb)
		var nm_lbl := UIKit.label(near_miss, 13, Color("#ffb86c"), "semi")
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nm_lbl.text_direction = Control.TEXT_DIRECTION_RTL
		nm_box.add_child(nm_lbl)
		body.add_child(nm_box)
	if new_record:
		var rec_box := PanelContainer.new()
		var rec_sb := UITheme.panel_sb(Color("#102028"), UITheme.RADIUS_SM, UITheme.CYAN, 1)
		rec_sb.content_margin_left = 12
		rec_sb.content_margin_right = 12
		rec_sb.content_margin_top = 8
		rec_sb.content_margin_bottom = 8
		rec_box.add_theme_stylebox_override("panel", rec_sb)
		var rc := UIKit.col(6)
		var rec_lbl := UIKit.label(
			"رکورد جدید! امتیازت را به دوستانت بفرست — با ورود هر دوست، هم تو و هم دوستت ۵۰ اعتبار هدیه می‌گیرید!",
			12, UITheme.CYAN, "semi"
		)
		rec_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rec_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rec_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		rec_lbl.text_direction = Control.TEXT_DIRECTION_RTL
		rc.add_child(rec_lbl)
		var rec_btn := UIKit.btn("اشتراک‌گذاری رکورد و دعوت (+۵۰ اعتبار)", func():
			Board.native_share(Save.total_score())
			Snd.play("buy")
			rec_lbl.text = "لینک دعوت و رکورد شما آمادهٔ اشتراک‌گذاری شد!"
		, false, 36)
		rc.add_child(rec_btn)
		rec_box.add_child(rc)
		body.add_child(rec_box)
	if first_defeat:
		var tip_box := PanelContainer.new()
		var tip_sb := UITheme.panel_sb(Color("#121e30"), UITheme.RADIUS_SM, UITheme.YELLOW, 1)
		tip_sb.content_margin_left = 12
		tip_sb.content_margin_right = 12
		tip_sb.content_margin_top = 8
		tip_sb.content_margin_bottom = 8
		tip_box.add_theme_stylebox_override("panel", tip_sb)
		var tip := UIKit.label(
			"راهنمای پیشرفت: حالا «منوی اصلی» را بزن و در صفحهٔ اول وارد بخش «ارتقاهای هسته» شو تا با اعتبار طلایی‌ات هسته را برای همیشه قوی‌تر کنی و دور بعدی راحت‌تر پیش بروی!",
			13, UITheme.TEXT, "semi"
		)
		tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT # visually right-aligned inside RTL layout
		tip.text_direction = Control.TEXT_DIRECTION_RTL
		tip_box.add_child(tip)
		body.add_child(tip_box)
	body.add_child(UIKit.hline())
	if first_defeat:
		body.add_child(UIKit.btn("منوی اصلی (ارتقای دائمی)", func():
			clear_overlays(parent)
			game.abandon()
		, true, 50))
		body.add_child(UIKit.btn("شروع دوباره", func():
			clear_overlays(parent)
			game.restart_run()
		, false, 44))
	else:
		body.add_child(UIKit.btn("شروع دوباره", func():
			clear_overlays(parent)
			if game.get("endless_mode"):
				game.start_endless()
			else:
				game.restart_run()
		, true, 50))
		body.add_child(UIKit.btn("منوی اصلی", func():
			clear_overlays(parent)
			game.abandon()
		, false, 44))


static func victory(game, parent: Control, on_endless := Callable()) -> void:
	var d := base(parent, "پیروزی", 560.0, false)
	var body: VBoxContainer = d["body"]
	body.add_child(UIKit.label("هسته نجات یافت!", 22, UITheme.YELLOW, "bold"))
	body.add_child(UIKit.label("هر چهار مرحله و هر چهار رئیس شکست خوردند. حالا حالت بی‌نهایت باز شد!", 14, UITheme.TEXT))
	body.add_child(UIKit.hline())
	body.add_child(_stat_line("امتیاز نهایی", UIKit.money(Save.total_score()), UITheme.YELLOW))
	body.add_child(_stat_line("موج‌های کامل‌شده", UITheme.fa(40)))
	body.add_child(_stat_line("رئیس‌های شکست‌خورده", UITheme.fa(4)))
	body.add_child(_stat_line("اعتبار کل", UIKit.money(int(Save.data["scrap"]))))
	body.add_child(UIKit.hline())
	if on_endless.is_valid():
		body.add_child(UIKit.btn("ادامه در حالت بی‌نهایت", func():
			clear_overlays(parent)
			on_endless.call()
		, true, 50))
	body.add_child(UIKit.btn("بازگشت به منوی اصلی", func():
		clear_overlays(parent)
		game.abandon()
	, not on_endless.is_valid(), 46))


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
	body.add_child(UIKit.scroll(list, 220.0))

	body.add_child(UIKit.hline())
	body.add_child(UIKit.label("رتبهٔ شما", 13, UITheme.MUTED))
	var me_slot := UIKit.col(0)
	body.add_child(me_slot)

	# --- Collapsible Invite Friends section (hidden by default until tapped) ---
	var ref_box := PanelContainer.new()
	var ref_sb := UITheme.panel_sb(Color("#111b2a"), UITheme.RADIUS_SM, UITheme.YELLOW, 1)
	ref_sb.content_margin_left = 12
	ref_sb.content_margin_right = 12
	ref_sb.content_margin_top = 8
	ref_sb.content_margin_bottom = 8
	ref_box.add_theme_stylebox_override("panel", ref_sb)
	ref_box.visible = false

	var toggle_ref := UIKit.btn("دعوت دوستان (+۵۰ اعتبار دوطرفه) ▾", func():
		Snd.play("click")
		ref_box.visible = not ref_box.visible
	, false, 36)
	body.add_child(toggle_ref)

	var ref_col := UIKit.col(6)
	ref_box.add_child(ref_col)

	var ref_desc := UIKit.label(
		"لینک دعوت خودت را بفرست! با پیوستن هر دوست، هم تو و هم دوستت ۵۰ اعتبار هدیه می‌گیرید.",
		12, UITheme.TEXT, "semi"
	)
	ref_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ref_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ref_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ref_desc.text_direction = Control.TEXT_DIRECTION_RTL
	ref_col.add_child(ref_desc)

	var share_info := Board.share_payload(Save.total_score())
	var ref_stats := UIKit.row(8)
	var inv_cnt := int(Save.data.get("referrals_count", 0))
	var inv_cred := int(Save.data.get("referral_credits", 0))
	var code_lbl := UIKit.label("کد دعوت: %s" % str(share_info["code"]), 12, UITheme.YELLOW, "semi")
	ref_stats.add_child(code_lbl)
	ref_stats.add_child(UIKit.spacer())
	var cnt_lbl := UIKit.label("دعوت‌ها: %s (%s+ اعتبار)" % [UITheme.fa(inv_cnt), UITheme.fa(inv_cred)], 12, UITheme.CYAN)
	ref_stats.add_child(cnt_lbl)
	ref_col.add_child(ref_stats)

	var status_lbl := UIKit.label("", 11, Color("#3fe07d"), "semi")
	status_lbl.visible = false
	var share_btn := UIKit.btn("اشتراک‌گذاری و کپی لینک دعوت", func():
		Board.native_share(Save.total_score())
		Snd.play("buy")
		status_lbl.text = "پنجرهٔ اشتراک‌گذاری باز شد و لینک دعوت کپی گردید!"
		status_lbl.visible = true
	, true, 38)
	ref_col.add_child(share_btn)
	ref_col.add_child(status_lbl)
	body.add_child(ref_box)

	var online_lbl := UIKit.label("", 12, UITheme.MUTED)
	var rebuild_board := func():
		if not is_instance_valid(list) or not is_instance_valid(me_slot):
			return
		for c in list.get_children():
			c.queue_free()
		var rows := Board.top(10)
		if rows.is_empty():
			var empty_msg := "در حال دریافت جدول امتیازات آنلاین..." if Board.busy else ("خطا در اتصال به سرور آنلاین — لطفاً اینترنت را بررسی کنید." if Board.last_error != "" else "هنوز امتیازی در جدول آنلاین ثبت نشده است.")
			var elbl := UIKit.label(empty_msg, 13, UITheme.MUTED)
			elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			list.add_child(elbl)
		else:
			for row in rows:
				list.add_child(_score_row(row))
		for c in me_slot.get_children():
			c.queue_free()
		me_slot.add_child(_score_row(Board.my_row()))
		if is_instance_valid(cnt_lbl):
			cnt_lbl.text = "دعوت‌ها: %s (%s+ اعتبار)" % [UITheme.fa(int(Save.data.get("referrals_count", 0))), UITheme.fa(int(Save.data.get("referral_credits", 0)))]
		if is_instance_valid(online_lbl):
			if Board.busy:
				online_lbl.text = "در حال دریافت امتیازات از پایگاه‌دادهٔ آنلاین..."
			elif Board.last_error != "":
				online_lbl.text = "سرور آنلاین در دسترس نیست — دکمهٔ به‌روزرسانی را بزنید."
			elif Board.fetched_at > 0.0:
				online_lbl.text = "متصل به جدول امتیازات آنلاین"
			else:
				online_lbl.text = "آمادهٔ دریافت جدول امتیازات آنلاین"
	rebuild_board.call()

	body.add_child(online_lbl)
	body.add_child(UIKit.btn("به‌روزرسانی و دریافت پاداش دعوت", func():
		Snd.play("click")
		Board.refresh(true)
		Board.sync_referrals()
		rebuild_board.call()
	, false, 40))
	if not Save.test_mode:
		var on_upd := func(): rebuild_board.call()
		Board.updated.connect(on_upd)
		d["root"].tree_exiting.connect(func():
			if Board.updated.is_connected(on_upd):
				Board.updated.disconnect(on_upd)
		)
		Board.refresh()
		Board.sync_referrals()
		rebuild_board.call()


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
	var rank_txt := UITheme.fa(rank_n) if rank_n > 0 else "—"
	var rank := UIKit.label(rank_txt, 15 if rank_n == 1 else 13, accent if medal or me else UITheme.MUTED, "bold" if rank_n == 1 else "semi")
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
	e.max_length = Save.NAME_MAX
	e.custom_minimum_size = Vector2(0, 44)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.alignment = HORIZONTAL_ALIGNMENT_LEFT # mirrored to the right inside an RTL layout
	e.caret_blink = true
	e.add_theme_font_override("font", UITheme.font("regular"))
	e.add_theme_font_size_override("font_size", 17)
	return e


static func name_registration(parent: Control, on_saved: Callable, title := "به هستهٔ زرد خوش آمدید", prompt := "نام بازیکن خود را وارد کنید. این نام در جدول امتیازات نمایش داده می‌شود.", btn_text := "ذخیره و ادامه") -> void:
	var d := base(parent, title, 480.0, false)
	var body: VBoxContainer = d["body"]
	var root: Control = d["root"]
	body.add_child(UIKit.label(prompt, 14, UITheme.TEXT))
	var edit := _name_input("")
	body.add_child(edit)
	body.add_child(UIKit.label("۱ تا %s نویسه — نام فارسی پشتیبانی می‌شود." % UITheme.fa(Save.NAME_MAX), 12, UITheme.MUTED))
	var err := UIKit.label("", 12, UITheme.RED)
	body.add_child(err)
	var save_btn := UIKit.btn(btn_text, func():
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
	body.add_child(_stat_line("اعتبار فعلی", UIKit.money(int(Save.data["scrap"]))))
	body.add_child(_stat_line("ارتقاهای هسته", "%s از %s" % [UITheme.fa(_perm_total()), UITheme.fa(PERM_META.size() * Balance.PERM_MAX)]))

	body.add_child(UIKit.hline())
	body.add_child(UIKit.label("تغییر نام", 15, UITheme.TEXT, "semi"))
	var edit := _name_input(str(Save.data["player_name"]))
	var hint := UIKit.label("", 12, UITheme.MUTED)
	body.add_child(edit)
	body.add_child(hint)
	var save_btn := UIKit.btn("ذخیرهٔ نام", func():
		if Save.set_player_name(edit.text):
			name_label.text = str(Save.data["player_name"])
			Board.submit_if_better(Save.total_score(), true)
			hint.text = "نام ذخیره شد."
			hint.add_theme_color_override("font_color", UITheme.CYAN)
			Snd.play("buy")
			if on_close.is_valid():
				on_close.call()
		else:
			hint.text = "نام باید بین ۱ تا %s نویسه باشد." % UITheme.fa(Save.NAME_MAX)
			hint.add_theme_color_override("font_color", UITheme.RED)
			Snd.play("deny")
	, true, 44)
	body.add_child(save_btn)


static func _perm_total() -> int:
	var total := 0
	for k in Save.data["perm"].keys():
		total += int(Save.data["perm"][k])
	return total



# ===========================================================================
# Permanent upgrades
# ===========================================================================
## Real, gameplay-true value of a permanent stat at a given level.
static func stat_value(stat: String, level: int, game, viewport: Vector2) -> float:
	var temp := {
		"damage": 0, "rate": 0, "range": 0, "crit": 0,
		"hp": 0, "defense": 0, "thorns": 0, "regen": 0,
		"cash_bonus": 0, "free_up": 0,
	}
	if game != null:
		temp = game.temp
	match stat:
		"damage":
			return Stats.damage(level, Save.card_level("barrel"), int(temp.get("damage", 0)))
		"rate":
			return Stats.shots_per_second(level, Save.card_level("capacitor"), int(temp.get("rate", 0)))
		"range":
			var f := Stats.range_frac(level, Save.card_level("lens"), int(temp.get("range", 0)))
			return Stats.range_px(f, viewport)
		"crit":
			return Stats.crit_chance(level, int(temp.get("crit", 0))) * 100.0
		"hp":
			return Stats.max_hp(level, int(temp.get("hp", 0)))
		"defense":
			return Stats.defense_abs(level, int(temp.get("defense", 0)))
		"thorns":
			return Stats.thorns_frac(level, int(temp.get("thorns", 0))) * 100.0
		"regen":
			return Stats.regen(level + int(temp.get("regen", 0)))
		"charge":
			return float(Stats.start_charge(level))
		"coins":
			return Stats.coins_mult(level)
	return 0.0


static func stat_text(stat: String, value: float) -> String:
	match stat:
		"rate", "regen", "coins":
			return UITheme.dec(value, 2)
		"range", "hp", "charge", "crit", "thorns":
			return UITheme.whole(value)
		_:
			return UITheme.dec(value, 1)


const PERM_META := [
	{"id": "damage", "tab": "attack", "name": "آسیب شلیک", "unit": "قدرت هر گلوله", "icon": "sword", "color": UITheme.DAMAGE},
	{"id": "rate", "tab": "attack", "name": "سرعت شلیک", "unit": "شلیک در ثانیه", "icon": "arrow", "color": UITheme.RATE},
	{"id": "range", "tab": "attack", "name": "برد شلیک", "unit": "برد هدف‌گیری", "icon": "target", "color": UITheme.RANGE},
	{"id": "crit", "tab": "attack", "name": "ضربهٔ مرگبار", "unit": "شانس دو برابر", "icon": "lightning", "color": UITheme.YELLOW},

	{"id": "hp", "tab": "defense", "name": "جان هسته", "unit": "سقف سلامت هسته", "icon": "heart", "color": UITheme.HP},
	{"id": "defense", "tab": "defense", "name": "زره حفاظتی", "unit": "کاهش ضربه دشمن", "icon": "shield", "color": UITheme.CYAN},
	{"id": "thorns", "tab": "defense", "name": "تیغ دفاعی", "unit": "برگشت آسیب", "icon": "sword", "color": UITheme.RED},
	{"id": "regen", "tab": "defense", "name": "بازسازی سلامت", "unit": "جان در ثانیه", "icon": "heart", "color": UITheme.REGEN},

	{"id": "charge", "tab": "utility", "name": "شارژ اولیه", "unit": "شارژ شروع نبرد", "icon": "lightning", "color": UITheme.CHARGE},
	{"id": "coins", "tab": "utility", "name": "ضریب اعتبار", "unit": "افزایش اعتبار", "icon": "crown", "color": UITheme.CURRENCY},
]


static func permanent_upgrades(parent: Control, game = null, on_close := Callable(), show_all := false) -> void:
	var d := base(parent, "ارتقاهای هسته", 680.0, true, on_close)
	var body: VBoxContainer = d["body"]
	var root: Control = d["root"]
	var vp := parent.get_viewport_rect().size
	var narrow := vp.x < 560.0

	var show_def := show_all or Save.is_unlocked("defense")
	var show_tr := show_all or Save.is_unlocked("thorns_regen")
	var show_crit := show_all or Save.is_unlocked("crit")
	var show_util := show_all or Save.is_unlocked("utility")

	# --- wallet: icon and amount share one container ---
	var wallet := PanelContainer.new()
	wallet.add_theme_stylebox_override("panel", UITheme.pill_sb(UITheme.CURRENCY))
	wallet.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var wrow := UIKit.row(UITheme.S2)
	wrow.add_child(UIKit.glyph("scrap", UITheme.CURRENCY, 22.0, 2.3))
	var wallet_label := UIKit.label(UIKit.money(int(Save.data["scrap"])), UITheme.FS_LG, UITheme.CURRENCY, "bold")
	wrow.add_child(wallet_label)
	wallet.add_child(wrow)
	var wallet_row := UIKit.row(UITheme.S3)
	wallet_row.add_child(wallet)
	wallet_row.add_child(UIKit.spacer())
	wallet_row.add_child(UIKit.label("کارگاه هسته — خرید از منو", UITheme.FS_XS, UITheme.MUTED))
	body.add_child(wallet_row)

	# --- The Tower Workshop category filter tabs ---
	var active_tab := {"v": "all"}
	var tab_bar := UIKit.row(6)
	var tab_btns := {}
	var rows := {}
	var apply_filter := func() -> void:
		var sel := str(active_tab["v"])
		for tid in tab_btns.keys():
			var b: Button = tab_btns[tid]
			var on: bool = (tid == sel)
			var bg := Color("#162338") if on else Color("#0b121e")
			b.add_theme_stylebox_override("normal", UITheme.panel_sb(bg, UITheme.RADIUS_SM, UITheme.YELLOW if on else UITheme.LINE, 1))
			b.add_theme_color_override("font_color", UITheme.YELLOW if on else UITheme.MUTED)
		for k in rows.keys():
			var r: Dictionary = rows[k]
			(r["row"] as Control).visible = (sel == "all" or str(r["tab"]) == sel)

	var tabs_meta: Array = [{"id": "all", "name": "همه"}, {"id": "attack", "name": "حمله"}]
	if show_def:
		tabs_meta.append({"id": "defense", "name": "دفاع"})
	if show_util:
		tabs_meta.append({"id": "utility", "name": "اقتصاد"})
	tab_bar.visible = tabs_meta.size() > 2

	for t in tabs_meta:
		var tid := str(t["id"])
		var tb := UIKit.btn(str(t["name"]), func():
			active_tab["v"] = tid
			Snd.play("click")
			apply_filter.call()
		, false, 30)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_size_override("font_size", 12)
		tab_bar.add_child(tb)
		tab_btns[tid] = tb
	body.add_child(tab_bar)

	var refresh_row := func(stat: String) -> void:
		var r: Dictionary = rows[stat]
		var lvl := Save.perm_level(stat)
		var value_label: Label = r["value"]
		value_label.text = stat_text(stat, stat_value(stat, lvl, game, vp))
		(r["level"] as Label).text = "سطح %s از %s" % [UITheme.fa(lvl), UITheme.fa(Balance.PERM_MAX)]
		var holder: Control = r["holder"]
		var buy: Button = r["buy"]
		var max_pill: Control = r["max"]
		if lvl >= Balance.PERM_MAX:
			holder.visible = false
			buy.visible = false
			max_pill.visible = true
		else:
			var cost := Balance.perm_cost(lvl, stat)
			holder.visible = true
			buy.visible = true
			max_pill.visible = false
			(r["cost"] as Label).text = UIKit.money(cost)
			var affordable := int(Save.data["scrap"]) >= cost
			buy.disabled = not affordable
			buy.modulate = Color(1, 1, 1, 1) if affordable else Color(1, 1, 1, 0.55)

	var refresh_all := func() -> void:
		wallet_label.text = UIKit.money(int(Save.data["scrap"]))
		for k in rows.keys():
			refresh_row.call(k)

	var list := UIKit.col(UITheme.S2)
	for meta in PERM_META:
		var stat := str(meta["id"])
		var tab := str(meta["tab"])
		if tab == "defense" and not show_def:
			continue
		if (stat == "thorns" or stat == "regen") and not show_tr:
			continue
		if tab == "utility" and not show_util:
			continue
		if stat == "crit" and not show_crit:
			continue
		var accent: Color = meta["color"]

		var p := PanelContainer.new()
		var sb := UITheme.panel_sb(UITheme.PANEL_2, UITheme.RADIUS_SM, UITheme.LINE, UITheme.BORDER)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 11
		sb.content_margin_bottom = 11
		p.add_theme_stylebox_override("panel", sb)

		var h := UIKit.row(UITheme.S2 if narrow else UITheme.S3)
		var strip := ColorRect.new()
		strip.color = accent
		strip.custom_minimum_size = Vector2(3, 30)
		strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(strip)
		h.add_child(UIKit.glyph(str(meta["icon"]), accent, 20.0 if narrow else 24.0, 2.2))

		var info := UIKit.col(1)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_lbl := UIKit.label(str(meta["name"]), UITheme.FS_SM if narrow else UITheme.FS_BASE, UITheme.TEXT, "semi")
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(name_lbl)
		var unit_lbl := UIKit.label(str(meta["unit"]), UITheme.FS_XS, UITheme.MUTED)
		unit_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(unit_lbl)
		h.add_child(info)

		var value_box := UIKit.col(0)
		value_box.alignment = BoxContainer.ALIGNMENT_CENTER
		var value_label := UIKit.label("۰", 20 if narrow else UITheme.FS_XL, accent, "bold")
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_box.add_child(value_label)
		var level_label := UIKit.label("", UITheme.FS_XS, UITheme.MUTED)
		level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_box.add_child(level_label)
		h.add_child(value_box)

		# price button: scrap glyph sits inside the button, next to the amount
		var buy_w := 80.0 if narrow else 96.0
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(buy_w, 40)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var buy := UIKit.btn("", Callable(), false, 40)
		buy.custom_minimum_size = Vector2(buy_w, 40)
		buy.size = Vector2(buy_w, 40)
		buy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var cost_row := UIKit.row(UITheme.S1)
		cost_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
		cost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_row.add_child(UIKit.glyph("scrap", UITheme.CURRENCY, 16.0 if narrow else 18.0, 2.2))
		var cost_label := UIKit.label("۰", UITheme.FS_SM, UITheme.CURRENCY, "semi")
		cost_label.name = "Cost"
		cost_row.add_child(cost_label)
		buy.add_child(cost_row)
		holder.add_child(buy)
		h.add_child(holder)

		var max_pill := UIKit.pill("حداکثر", UITheme.CYAN)
		max_pill.visible = false
		h.add_child(max_pill)

		p.add_child(h)
		list.add_child(p)

		var r := {
			"row": p, "tab": str(meta["tab"]), "style": sb, "value": value_label, "level": level_label,
			"holder": holder, "buy": buy, "max": max_pill, "accent": accent,
			"cost": cost_label,
		}
		rows[stat] = r
		buy.pressed.connect(_buy_perm.bind(stat, root, game, vp, r, refresh_all))

	# Bounded scrollable Workshop list so all controls stay accessible on small viewports
	var list_h := clampf(vp.y - 295.0, 120.0, 260.0)
	body.add_child(UIKit.scroll(list, list_h))
	if show_def or show_util:
		body.add_child(UIKit.hline())
		body.add_child(_speed_row(parent, func():
			clear_overlays(parent)
			permanent_upgrades(parent, game, on_close, show_all)
		))
	body.add_child(UIKit.btn("بازگشت", _close.bind(root, on_close), false, 44))
	apply_filter.call()
	refresh_all.call()


static func _speed_row(parent: Control, on_bought: Callable) -> Control:
	var row := UIKit.row(UITheme.S3)
	var info := UIKit.col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var unlocked := bool(Save.data["speed_unlocked"])
	info.add_child(UIKit.label("سرعت دوبرابر", UITheme.FS_BASE, UITheme.TEXT, "semi"))
	info.add_child(UIKit.label("فعال است — با دکمهٔ ×۱ در بازی تغییر دهید." if unlocked else "امکان تغییر سرعت بازی در حین اجرا.", UITheme.FS_XS, UITheme.MUTED))
	row.add_child(info)
	if unlocked:
		row.add_child(UIKit.pill("فعال", UITheme.CYAN))
	else:
		var b := UIKit.btn("", func():
			if Save.unlock_speed():
				Snd.play("buy")
				on_bought.call()
			else:
				Snd.play("deny")
		, false, 38)
		b.custom_minimum_size = Vector2(92, 38)
		var cost_row := UIKit.row(UITheme.S1)
		cost_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
		cost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_row.add_child(UIKit.glyph("scrap", UITheme.CURRENCY, 15.0, 2.0))
		cost_row.add_child(UIKit.label(UIKit.money(Balance.SPEED_UNLOCK_COST), UITheme.FS_SM, UITheme.CURRENCY, "semi"))
		b.add_child(cost_row)
		b.disabled = int(Save.data["scrap"]) < Balance.SPEED_UNLOCK_COST
		row.add_child(b)
	return row


static func _buy_perm(stat: String, root: Control, game, vp: Vector2, row: Dictionary, refresh_all: Callable) -> void:
	var before := stat_value(stat, Save.perm_level(stat), game, vp)
	if not Save.buy_perm(stat):
		Snd.play("deny")
		return
	if game != null:
		game.apply_stats()
	Snd.play("buy", 0.0)
	var after := stat_value(stat, Save.perm_level(stat), game, vp)
	refresh_all.call()
	_purchase_feedback(root, row, stat, before, after)


## Localised, non-blocking confirmation: border flare, value count-up, delta tag.
static func _purchase_feedback(root: Control, row: Dictionary, stat: String, before: float, after: float) -> void:
	var accent: Color = row["accent"]
	var panel: Control = row["row"]
	var sb: StyleBoxFlat = row["style"]
	var value_label: Label = row["value"]

	var flare := panel.create_tween()
	flare.tween_property(sb, "border_color", accent, UITheme.DUR_FAST)
	flare.tween_property(sb, "border_color", UITheme.LINE, UITheme.DUR_SLOW)
	var pop := panel.create_tween()
	pop.tween_property(panel, "modulate", Color(1.22, 1.22, 1.18, 1.0), 0.07)
	pop.tween_property(panel, "modulate", Color(1, 1, 1, 1), UITheme.DUR_BASE)

	var count := value_label.create_tween()
	count.tween_method(func(v: float): value_label.text = stat_text(stat, v), before, after, UITheme.DUR_SLOW)

	var delta := UIKit.label("+%s" % stat_text(stat, after - before), UITheme.FS_BASE, accent, "bold")
	delta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(delta)
	var vr := value_label.get_global_rect()
	delta.position = Vector2(vr.position.x - 6.0, vr.position.y - 6.0)
	var tw := delta.create_tween()
	tw.set_parallel(true)
	tw.tween_property(delta, "position:y", delta.position.y - 34.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(delta, "modulate:a", 0.0, 0.3).set_delay(0.4)
	tw.chain().tween_callback(delta.queue_free)


# ===========================================================================
# Settings & Danger Zone ("Delete and Restart") + About Us
# ===========================================================================
static func settings(parent: Control, on_wipe_restart: Callable) -> void:
	var d := base(parent, "تنظیمات", 460.0, true)
	var body: VBoxContainer = d["body"]
	var root: Control = d["root"]

	var vol_lbl := UIKit.label("میزان صدا: %s درصد" % UITheme.fa(roundi(float(Save.data["settings"]["volume"]) * 100.0)), 14, UITheme.TEXT, "semi")
	body.add_child(vol_lbl)
	var vol_row := UIKit.row(10)
	var update_vol := func(dv: float) -> void:
		var nv := clampf(float(Save.data["settings"]["volume"]) + dv, 0.0, 1.0)
		Save.set_volume(nv)
		vol_lbl.text = "میزان صدا: %s درصد" % UITheme.fa(roundi(nv * 100.0))
		Snd.play("click")
	vol_row.add_child(UIKit.btn("کاهش صدا −", func(): update_vol.call(-0.2), false, 40))
	vol_row.add_child(UIKit.btn("افزایش صدا +", func(): update_vol.call(0.2), false, 40))
	body.add_child(vol_row)

	var mute_btn := UIKit.btn("وصل صدا" if Save.is_muted() else "قطع صدا", Callable(), false, 40)
	mute_btn.pressed.connect(func():
		var m := not Save.is_muted()
		Save.set_muted(m)
		mute_btn.text = "وصل صدا" if m else "قطع صدا"
		if not m:
			Snd.play("click")
	)
	body.add_child(mute_btn)

	body.add_child(UIKit.hline())
	var warn_hint := UIKit.label("بازنشانی کامل اطلاعات حساب و پیشرفت بازی:", 13, UITheme.MUTED)
	warn_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warn_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	warn_hint.text_direction = Control.TEXT_DIRECTION_RTL
	body.add_child(warn_hint)

	var wipe_btn := UIKit.btn("حذف کامل و شروع دوباره", func():
		Snd.play("deny")
		var wd := base(parent, "هشدار جدی — حذف دائمی", 450.0, true)
		var wbody: VBoxContainer = wd["body"]
		var wroot: Control = wd["root"]
		var wmsg := UIKit.label(
			"آیا مطمئن هستید؟ با تأیید این گزینه، تمام داده‌های شما شامل اعتبارها، امتیازات، ارتقاهای هسته، کارت‌ها و رکوردها برای همیشه پاک می‌شود و بازی از انیمیشن ابتدایی آغاز خواهد شد!",
			14, UITheme.RED, "semi"
		)
		wmsg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wmsg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wmsg.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		wmsg.text_direction = Control.TEXT_DIRECTION_RTL
		wbody.add_child(wmsg)
		wbody.add_child(UIKit.gap(6))
		var brow := UIKit.row(10)
		var yes_btn := UIKit.btn("بله، همه چیز حذف شود", func():
			Save.wipe_all_and_restart()
			wroot.queue_free()
			root.queue_free()
			if on_wipe_restart.is_valid():
				on_wipe_restart.call()
		, false, 44)
		yes_btn.add_theme_stylebox_override("normal", UITheme.panel_sb(Color("#52141a"), UITheme.RADIUS_SM, UITheme.RED, 2))
		yes_btn.add_theme_stylebox_override("hover", UITheme.panel_sb(Color("#6e1a22"), UITheme.RADIUS_SM, UITheme.RED, 2))
		yes_btn.add_theme_color_override("font_color", Color("#ffecec"))
		brow.add_child(yes_btn)
		brow.add_child(UIKit.btn("انصراف", func(): Snd.play("click"); wroot.queue_free(), false, 44))
		wbody.add_child(brow)
	, false, 46)
	wipe_btn.add_theme_stylebox_override("normal", UITheme.panel_sb(Color("#471218"), UITheme.RADIUS_SM, UITheme.RED, 2))
	wipe_btn.add_theme_stylebox_override("hover", UITheme.panel_sb(Color("#611720"), UITheme.RADIUS_SM, UITheme.RED, 2))
	wipe_btn.add_theme_color_override("font_color", Color("#ff8589"))
	body.add_child(wipe_btn)


static func about_us(parent: Control) -> void:
	var d := base(parent, "درباره ما", 480.0, true)
	var body: VBoxContainer = d["body"]
	var intro := UIKit.label(
		"ممنون که «هستهٔ زرد» را بازی می‌کنید! نظرات، ایده‌ها و گزارش‌های شما به ما کمک می‌کند بازی را هر روز بهتر و جذاب‌تر کنیم.",
		14, UITheme.TEXT, "semi"
	)
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	intro.text_direction = Control.TEXT_DIRECTION_RTL
	body.add_child(intro)
	body.add_child(UIKit.hline())

	var ig_btn := UIKit.btn("", func():
		Snd.play("click")
		OS.shell_open("https://www.instagram.com/official.sanjabism/")
	, false, 46)
	var ig_row := UIKit.row(10)
	ig_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ig_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ig_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ig_row.add_child(UIKit.glyph("instagram", Color("#ff6b9d"), 20.0, 2.2))
	ig_row.add_child(UIKit.label("اینستاگرام: official.sanjabism", 14, UITheme.TEXT, "semi"))
	ig_btn.add_child(ig_row)
	body.add_child(ig_btn)

	var tg_btn := UIKit.btn("", func():
		Snd.play("click")
		OS.shell_open("https://t.me/Sanjabism")
	, false, 46)
	var tg_row := UIKit.row(10)
	tg_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tg_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tg_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tg_row.add_child(UIKit.glyph("telegram", UITheme.CYAN, 20.0, 2.2))
	tg_row.add_child(UIKit.label("تلگرام: Sanjabism", 14, UITheme.TEXT, "semi"))
	tg_btn.add_child(tg_row)
	body.add_child(tg_btn)
