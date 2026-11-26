extends Node
## Focused headless checks for the YELLOWCORE refinement pass.
## The harness is read-only with respect to the player's save: Save.test_mode
## disables every write and the live data is snapshotted and restored around
## the run.

var _fails := 0
var _checks := 0
var _raw_before := ""


func _ready() -> void:
	await get_tree().process_frame
	_raw_before = FileAccess.get_file_as_string(Save.PATH)
	var snapshot: Dictionary = Save.data.duplicate(true)
	var vol_before: float = Snd.volume
	var muted_before: bool = Snd.muted
	Save.test_mode = true
	await _run()
	Save.data = snapshot
	Save.test_mode = false
	Snd.set_volume(vol_before)
	Snd.set_muted(muted_before)
	for p in Snd._players:
		p.stop()
	await get_tree().create_timer(0.2).timeout
	for p in Snd._players:
		p.stop()
		p.stream = null
	await get_tree().process_frame
	var raw_after := FileAccess.get_file_as_string(Save.PATH)
	_check(raw_after == _raw_before, "headless checks never write the live save")
	print("CHECKS: %d run, %d failed" % [_checks, _fails])
	get_tree().quit(0 if _fails == 0 else 1)


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FAIL: ", label)
	else:
		print("ok: ", label)


func _run() -> void:
	# --- live save compatibility (before any in-memory mutation) -----------
	_check(Save.data.has("perm") and (Save.data["perm"] as Dictionary).has("regen"), "live save has regen key")
	_check(str(Save.data.get("player_name", "")) != "", "live save has a player name")
	_check(FileAccess.file_exists(Save.PATH), "save file exists")
	print("player=", Save.data.get("player_name"), " scrap=", Save.data.get("scrap"), " regen=", Save.perm_level("regen"))

	# --- save defaults / migration -----------------------------------------
	var d: Dictionary = Save.defaults()
	_check(int(d["perm"]["regen"]) == 0, "regen defaults to 0")
	_check(bool(d["settings"]["muted"]) == false, "muted defaults to false")
	_check(bool(d["name_confirmed"]) == false, "fresh save requires registration")

	_check(Save.is_valid_name("نام فارسی"), "Persian name is valid")
	_check(Save.is_valid_name("Player_1"), "latin name is valid")
	_check(Save.is_valid_name("abcdefghijklmnop"), "16-character name is accepted")
	_check(not Save.is_valid_name(""), "empty name rejected")
	_check(not Save.is_valid_name("   "), "whitespace name rejected")
	_check(not Save.is_valid_name("abcdefghijklmnopq"), "17 chars rejected")
	_check(not Save.is_valid_name("<script>x</script>"), "HTML angle brackets rejected in name")
	_check(not Save.is_valid_name("test\u202Eabc"), "Bidi override injection rejected in name")
	_check(Save.sanitize_name("<b>علی\n") == "bعلی" and not Save.sanitize_name("<b>علی\n").contains("<"), "sanitize_name strips unsafe tags and newlines")

	# --- referral & share system -------------------------------------------
	Save.data = Save.defaults()
	var my_code := Save.invite_code()
	_check(Board.is_valid_invite_code(my_code), "generated invite code matches YC-XXXXXX format")
	_check(not Save.record_referred_by(my_code), "self-referral is blocked")
	var pre_join_scrap := int(Save.data["scrap"])
	_check(Save.record_referred_by("YC-999AAA"), "valid external invite code records once")
	_check(int(Save.data["scrap"]) == pre_join_scrap + Balance.REFERRAL_REWARD, "invitee also receives +50 welcome credits")
	_check(not Save.record_referred_by("YC-888BBB"), "duplicate referral claim is blocked")
	var pre_scrap := int(Save.data["scrap"])
	_check(Board.award_joined_friend("YC-FRIEND1"), "valid friend join awards +50 referral credits")
	_check(int(Save.data["scrap"]) == pre_scrap + Balance.REFERRAL_REWARD, "referral grants exact +50 credits")
	_check(not Board.award_joined_friend("YC-FRIEND1"), "same friend cannot grant duplicate referral credits")
	var sp := Board.share_payload(1250)
	_check(str(sp["url"]).contains("?ref=" + my_code) and str(sp["text"]).contains("۵۰"), "share payload embeds invite URL and reward text")
	_check(Board.is_online(), "leaderboard endpoint is configured for online sync")
	var saved_remote: Array = Board.remote.duplicate(true)
	Board.remote = []
	_check(Board.entries().is_empty(), "empty online leaderboard shows no offline seed bots")
	Board.remote = [["خودم", 99999, my_code], ["رقیب واقعی", 7777, "YC-REAL1"]]
	var live_rows := Board.entries()
	var has_seed_bot := false
	var my_count := 0
	for lr in live_rows:
		if str(lr["name"]) == "آرش":
			has_seed_bot = true
		if bool(lr["me"]):
			my_count += 1
	_check(not has_seed_bot and my_count == 1 and live_rows.size() == 2, "online remote entries suppress fake seed bots and mark self row")
	Board.remote = saved_remote

	# Verify proportional scaling invariants across 390x844 mobile, 1280x720 desktop, and 2560x1440 2.5K
	var ref_mobile := Stats.reference_short_side(Vector2(390, 844))
	var ref_hd := Stats.reference_short_side(Vector2(1280, 720))
	var ref_25k := Stats.reference_short_side(Vector2(2560, 1440))
	var ws_mobile := Stats.world_scale_for_ref(ref_mobile)
	var ws_hd := Stats.world_scale_for_ref(ref_hd)
	var ws_25k := Stats.world_scale_for_ref(ref_25k)
	var rf := Stats.range_frac(0, 0, 0)
	var trav_hd := (rf * ref_hd - Balance.REACTOR_RADIUS * ws_hd) / (float(Balance.ENEMIES["red"]["speed"]) * ws_hd)
	var trav_25k := (rf * ref_25k - Balance.REACTOR_RADIUS * ws_25k) / (float(Balance.ENEMIES["red"]["speed"]) * ws_25k)
	var trav_mob := (rf * ref_mobile - Balance.REACTOR_RADIUS * ws_mobile) / (float(Balance.ENEMIES["red"]["speed"]) * ws_mobile)
	_check(is_equal_approx(ws_hd, 1.0), "720p viewport keeps exact canonical 1.0 world scale")
	_check(ws_25k > 2.0 and absf(trav_25k - trav_hd) < 0.05, "2.5K display scales enemy speed/size so challenge traverse time matches 720p")
	_check(ws_mobile < 1.0 and absf(trav_mob - trav_hd) < 0.05, "portrait mobile scales proportionally so traverse time stays balanced")

	var raw := FileAccess.get_file_as_string(Save.PATH)
	if raw != "":
		var parsed: Variant = JSON.parse_string(raw)
		if typeof(parsed) == TYPE_DICTIONARY:
			var src: Dictionary = (parsed as Dictionary).duplicate(true)
			src.erase("name_confirmed")
			if typeof(src.get("perm")) == TYPE_DICTIONARY:
				(src["perm"] as Dictionary).erase("regen")
			if typeof(src.get("settings")) == TYPE_DICTIONARY:
				(src["settings"] as Dictionary).erase("muted")
			var sm: Node = load("res://scripts/core/save_manager.gd").new()
			sm.data = sm.defaults()
			sm._merge(src)
			_check(int(sm.perm_level("regen")) == 0, "old save migrates regen to 0")
			_check(sm.is_name_confirmed(), "old save keeps player registered")
			_check(float(sm.data["settings"]["volume"]) == float(src["settings"].get("volume", 0.8)), "old save keeps volume")
			_check(int(sm.data["scrap"]) == int(src.get("scrap", 0)), "old save keeps scrap")
			_check(str(sm.data["player_name"]) == str(src.get("player_name", "")), "old save keeps name")
			sm.free()

	# --- economy ------------------------------------------------------------
	_check(Balance.perm_cost(0) <= 15, "first core upgrade is affordable early")
	var perm_inc := true
	var perm_total := 0
	for i in Balance.PERM_MAX:
		var c := Balance.perm_cost(i)
		if i < Balance.PERM_BASE_CAP:
			perm_total += c
		if i > 0 and c <= Balance.perm_cost(i - 1):
			perm_inc = false
	_check(perm_inc, "core upgrade costs rise every level")
	_check(perm_total == 1200, "first 8 core levels stay at 1200 scrap")
	_check(Balance.PERM_MAX > 8 and Balance.perm_cost(8) > Balance.perm_cost(7), "extended post-level-8 upgrades cost steeper scrap")
	_check(Balance.perm_cost(4) < 200, "core costs stay polynomial, not exponential")

	_check(Balance.temp_cost(0) == 6, "first in-run upgrade costs 6 charge")
	var temp_inc := true
	for i in Balance.TEMP_MAX:
		if i > 0 and Balance.temp_cost(i) <= Balance.temp_cost(i - 1):
			temp_inc = false
	_check(temp_inc, "in-run costs rise every level")
	_check(Balance.temp_cost(Balance.TEMP_BASE_CAP - 1) < 200, "base 8 in-run costs stay gentle")
	_check(Balance.TEMP_MAX > 8 and Balance.temp_cost(Balance.TEMP_MAX - 1) > Balance.temp_cost(Balance.TEMP_BASE_CAP - 1), "extended in-run upgrades scale past level 8")

	_check(Balance.wave_scrap(1) == 2 and Balance.wave_scrap(4) == 5, "wave scrap scales by stage")
	_check(Balance.boss_scrap(1) == 7 and Balance.boss_scrap(4) == 16, "boss scrap scales by stage")
	_check(Balance.STAGE_CLEAR_SCRAP == 12, "stage clear pays a meaningful bonus")
	_check(Balance.wave_interest(50, 1) == 5, "wave interest rewards saving charge")
	_check(int(Balance.ENEMIES["red"]["scrap"]) == 0, "basic enemies match The Tower 0 base coin rule")
	# A full stage-1 run funds 1-3 early core levels without trivializing the tree.
	var stage1_income := 9 * Balance.wave_scrap(1) + 12 + Balance.boss_scrap(1) + Balance.stage_clear_scrap(1)
	_check(stage1_income >= 3 * Balance.perm_cost(0), "one stage-1 run funds several core upgrades")
	_check(perm_total > stage1_income, "one run cannot max a core stat")

	_check(Balance.perm_cost(0, "coins") > Balance.perm_cost(0, "damage"), "economic core upgrades cost more than combat ones")
	_check(Balance.temp_cost(0, "cash_bonus") > Balance.temp_cost(0, "damage"), "economic in-run upgrades cost more than combat ones")

	_check(Balance.BULLET_SPEED >= 900.0, "bullets are fast enough to need swept collision")
	_check(Balance.spawn_interval(1, 1) >= 0.70, "stage 1 wave 1 spawns steadily")
	_check(Balance.spawn_interval(1, 10) < Balance.spawn_interval(1, 1), "spawns ramp within a stage")
	_check(Balance.spawn_interval(1, 1) > Balance.spawn_interval(4, 1), "early stages are gentler")
	_check(Balance.wave_delay(1) > Balance.wave_delay(4), "early stages get longer breathers")
	_check(is_equal_approx(Balance.EARLY_DAMAGE_MULT, 1.0), "stage 1 matches The Tower baseline damage")

	var plan1: Dictionary = Balance.wave_plan(1, 1)
	_check(int(plan1["groups"][0][1]) >= 6, "stage 1 wave 1 spawns a Tower-like stream of enemies")
	var plan_boss: Dictionary = Balance.wave_plan(1, 10)
	_check(str(plan_boss["boss"]) == "boss1", "wave 10 is the stage boss")
	var plan_late: Dictionary = Balance.wave_plan(4, 10)
	_check(str(plan_late["boss"]) == "boss4", "stage 4 boss intact")

	# --- derived stats ------------------------------------------------------
	_check(is_equal_approx(Stats.damage(0, 0, 0), Balance.BASE_DAMAGE), "base damage comes from Stats")
	_check(is_equal_approx(Stats.interval(0, 0, 0), Balance.BASE_INTERVAL), "base interval comes from Stats")
	_check(is_equal_approx(Stats.shots_per_second(0, 0, 0), 1.0 / Balance.BASE_INTERVAL), "shots/sec is derived")
	_check(is_equal_approx(Stats.max_hp(0), Balance.BASE_HP), "base HP comes from Stats")
	_check(is_equal_approx(Stats.regen(3), 3.0 * Balance.PERM_REGEN), "regen scales linearly")
	_check(Stats.start_charge(0) == Balance.START_CHARGE_BASE, "start charge comes from Stats")
	_check(is_equal_approx(Stats.range_frac(Balance.PERM_MAX, Balance.CARD_MAX, Balance.TEMP_MAX), Balance.RANGE_MAX_FRAC), "range is capped")

	# --- turret alignment (static) -----------------------------------------
	_check(Reactor.is_aligned(Vector2.RIGHT, Vector2.RIGHT), "aligned barrel can fire")
	_check(Reactor.is_aligned(Vector2.RIGHT, Vector2.RIGHT.rotated(0.015)), "small offset can fire")
	_check(not Reactor.is_aligned(Vector2.RIGHT, Vector2.LEFT), "opposite barrel cannot fire")
	_check(not Reactor.is_aligned(Vector2.RIGHT, Vector2.RIGHT.rotated(0.4)), "wide offset cannot fire")

	# --- audio --------------------------------------------------------------
	var old_vol: float = Snd.volume
	var old_muted: bool = Snd.muted
	Snd.set_volume(0.6)
	Snd.set_muted(true)
	_check(is_equal_approx(Snd.volume, 0.6), "mute keeps selected volume")
	_check(Snd.muted, "mute state applied")
	Snd.set_muted(false)
	Snd.play("shoot")
	var idx := (Snd._next - 1 + Snd._players.size()) % Snd._players.size()
	var pitch: float = Snd._players[idx].pitch_scale
	_check(absf(pitch - 1.0) <= 0.051, "shoot pitch variation is subtle")
	Snd.set_volume(old_vol)
	Snd.set_muted(old_muted)

	# --- direct-to-gameplay on fresh save vs menu after first run ----------
	Save.data = Save.defaults()
	var main_fresh := Main.new()
	add_child(main_fresh)
	await get_tree().process_frame
	_check(main_fresh.game != null and main_fresh.menu == null, "first launch goes straight to gameplay")
	main_fresh.queue_free()
	await get_tree().process_frame

	Save.data["first_run_done"] = true
	Save.data["name_confirmed"] = true
	var main_returning := Main.new()
	add_child(main_returning)
	await get_tree().process_frame
	_check(main_returning.menu != null and main_returning.game == null, "subsequent launch opens on menu")
	main_returning.queue_free()
	await get_tree().process_frame

	# --- runtime objects (fresh progressive disclosure) -------------------
	Save.data = Save.defaults()
	var game := GameScreen.new()
	add_child(game)
	await get_tree().process_frame
	game.set_process(false)
	_check(game.hud != null and game.hud.wave_meter != null, "HUD builds wave meter")
	_check(game.hud.upgrade_panel != null, "HUD builds upgrade panel")
	_check(game.hud.upgrade_panel._boxes.size() == 10, "upgrade panel builds Attack/Defense/Utility Workshop")
	_check(game.hud.upgrade_panel._tab_btns.size() == 3, "upgrade panel has 3 The Tower tabs")
	_check(game.hud.upgrade_panel.visible_box_ids().size() == 3, "fresh run reveals only the 3 basic upgrades")
	_check(not game.hud.upgrade_panel._tab_bar.visible, "fresh run hides Workshop tabs until unlocked")
	_check(not game.emp_ready and not game.hud.emp_btn.visible, "bomb stays locked before Boss 1")
	_check(game.arena_mask != null and game.arena_mask.clip_contents, "arena mask clips overflow inside frame")
	_check(game.reactor.get_parent().get_parent() == game.arena_mask, "reactor renders inside clip layer")
	_check(CardPanel.FLY_GAP >= 64.0, "two-card flight animation keeps clear spacing")
	_check(game.stage == 1, "a new run starts at stage 1")

	# Tutorials & progressive milestone unlocks
	game.charge = 100
	game._start_tutorial("intro_upgrade")
	await get_tree().process_frame
	_check(game.hud.tutorial_overlay.visible and game.tutorial_pause, "intro tutorial spotlights damage and pauses simulation")
	var tut_card: Control = game.hud.tutorial_overlay._card
	_check(tut_card.size.y <= 220.0, "tutorial tooltip height stays compact and never overflows viewport")

	# Also verify tutorial geometry at real desktop (1280x720) & mobile (390x844) bounds
	for vp_sz in [Vector2(1280, 720), Vector2(390, 844)]:
		var thost := Control.new()
		thost.size = vp_sz
		add_child(thost)
		var tov := TutorialOverlay.new()
		thost.add_child(tov)
		var target_r := Rect2(vp_sz.x - 140.0, vp_sz.y - 100.0, 120.0, 86.0)
		tov.show_step(target_r, "قدم ۱", "هسته خودکار شلیک می‌کند و شارژ می‌گیرید. روی آسیب بزنید.")
		await get_tree().process_frame
		var cr := tov._card.get_global_rect()
		var hr := tov._hole
		_check(Rect2(Vector2.ZERO, vp_sz).encloses(cr) and not cr.intersects(hr) and cr.size.y <= 180.0, "tutorial fits %dx%d without covering spotlight" % [int(vp_sz.x), int(vp_sz.y)])
		thost.queue_free()
		await get_tree().process_frame
	game.buy_temp("damage")
	_check(game.tutorial_step == "intro_rate", "clicking damage advances tutorial to attack fire-rate")
	game.hud.tutorial_overlay._pressed_continue()
	_check(game.tutorial_step == "intro_range", "attack fire-rate advances to range tutorial")
	game.hud.tutorial_overlay._pressed_continue()
	_check(game.tutorial_step == "intro_hud_hp", "attack range advances to HUD health bar tutorial")
	game.hud.tutorial_overlay._pressed_continue()
	_check(game.tutorial_step == "intro_hud_charge", "HUD health bar advances to HUD charge pill tutorial")
	game.hud.tutorial_overlay._pressed_continue()
	_check(game.tutorial_step == "intro_hud_scrap", "HUD charge pill advances to HUD permanent credit tutorial")
	game.hud.tutorial_overlay._pressed_continue()
	_check(game.tutorial_step == "intro_hud_wave", "HUD credit pill advances to HUD wave meter tutorial")
	game.hud.tutorial_overlay._pressed_continue()
	_check(Save.tutorial_done("intro") and not game.tutorial_pause, "intro and HUD components tutorial chain completes cleanly")

	game.wave = 3
	game.begin_wave()
	_check(Save.is_unlocked("defense") and game.tutorial_step == "defense_tab", "wave 4 unlocks defense and triggers spotlight tutorial")
	_check(not Save.is_unlocked("thorns_regen") and not Save.is_unlocked("hit_charge"), "wave 4 keeps thorns/regen and hit-charge locked")
	game.hud.upgrade_panel.select_tab("defense")
	_check(game.tutorial_step == "defense_hp", "clicking defense tab explains core HP sub-element")
	game.hud.tutorial_overlay._pressed_continue()
	_check(game.tutorial_step == "defense_armor", "core HP advances to defense armor sub-element")
	game.hud.tutorial_overlay._pressed_continue()
	_check(Save.tutorial_done("defense") and not game.tutorial_pause, "defense sub-elements tutorial completes cleanly")

	game.wave = 6
	game.begin_wave()
	_check(Save.is_unlocked("thorns_regen") and game.tutorial_step == "thorns_regen", "wave 7 unlocks thorns and regen with spotlight tutorial")
	game.hud.tutorial_overlay._pressed_continue()
	_check(game.tutorial_step == "regen_stat", "thorns advances to regen individual tutorial")
	game.hud.tutorial_overlay._pressed_continue()
	_check(Save.tutorial_done("thorns_regen") and not game.tutorial_pause, "thorns/regen individual tutorials complete cleanly")

	Save.unlock("emp")
	Save.unlock("hit_charge")
	Save.unlock("utility")
	game.emp_ready = true
	game._spawn_emp_swarm()
	_check(game.enemies.size() >= 7, "post-boss-1 bomb tutorial spawns a concentrated enemy cluster")
	game._start_tutorial("emp_arm")
	game.arm_emp()
	_check(game.tutorial_step == "emp_drop" and game.emp_armed, "bomb step 1 arms EMP and spotlights cluster")
	game._detonate_emp(game.enemies[0].position)
	_check(Save.tutorial_done("emp") and not game.tutorial_pause, "bomb step 2 detonates amidst enemies and completes")

	game.stage = 2
	game.wave = 1
	game.begin_wave()
	_check(Save.is_unlocked("utility") and Save.is_unlocked("hit_charge") and game.tutorial_step == "hit_charge_info", "stage 2 wave 2 triggers hit-charge tutorial")
	game.hud.tutorial_overlay._pressed_continue()
	_check(game.tutorial_step == "utility_tab", "hit-charge advances to utility tab tutorial")
	game.hud.upgrade_panel.select_tab("utility")
	_check(game.tutorial_step == "utility_cash", "clicking utility tab explains charge bonus sub-element")
	game.hud.tutorial_overlay._pressed_continue()
	_check(game.tutorial_step == "utility_free", "charge bonus advances to free auto-upgrade sub-element")
	game.hud.tutorial_overlay._pressed_continue()
	_check(Save.tutorial_done("utility") and not game.tutorial_pause, "utility sub-elements tutorial completes cleanly")

	game.wave = 2
	game.begin_wave()
	_check(Save.is_unlocked("crit") and game.tutorial_step == "crit_stat", "stage 2 wave 3 unlocks crit with tutorial")
	game.hud.tutorial_overlay._pressed_continue()
	_check(Save.tutorial_done("crit") and not game.tutorial_pause, "crit tutorial completes cleanly")

	# Verify localized percentage unit formatting never uses confusing "د" abbreviation
	_check(not game.hud.upgrade_panel._value_text("crit").ends_with(" د"), "crit stat uses clear Persian unit")
	_check(not game.hud.upgrade_panel._value_text("thorns").ends_with(" د"), "thorns stat uses clear Persian unit")
	_check(not game.hud.upgrade_panel._value_text("free_up").ends_with(" د"), "free upgrade stat uses clear Persian unit")

	# Verify Hit-Charge only awards Charge after unlock
	Save.data["unlocks"]["hit_charge"] = false
	game.charge = 10
	game.running = true
	game.destroying = false
	game.award_hit_charge(game.reactor.position)
	_check(game.charge == 10, "hit-charge grants nothing before unlock")
	Save.data["unlocks"]["hit_charge"] = true
	game.award_hit_charge(game.reactor.position)
	_check(game.charge == 11, "hit-charge awards +1 charge per hit after unlock")

	# Verify opening cutscene runs, hides HUD, installs uranium core, shows exact message and restores camera/HUD
	game.play_intro_cutscene()
	_check(game.intro_playing and not game.hud.root.visible and game.cam.zoom.x > 1.2, "intro cutscene hides HUD and zooms camera onto core")
	game.cutscene._process(3.6)
	game._process(0.01)
	_check(game.cutscene.core_installed and game.reactor.visible, "cutscene installs uranium core into containment unit")
	_check(game.cutscene._radio_lbl.text != "" and game.cutscene.MESSAGE.begins_with(game.cutscene._radio_lbl.text), "cutscene types Persian uranium message")
	game.cutscene.finish_now()
	_check(not game.intro_playing and game.hud.root.visible and Save.is_intro_seen(), "cutscene finish restores HUD and marks intro seen")

	# Verify defense/regen balance cannot make early core invulnerable
	_check(Balance.PERM_REGEN <= 0.08 and Balance.DEFENSE_ABS_PER_LVL <= 0.30, "early regen and armor do not trivialize Tier 1 waves")
	game.start_stage(1)
	var pre_hp: float = game.reactor.hp
	var w7_tank := Balance.enemy_spec("blue", 1, 7)
	game.damage_reactor(float(w7_tank["damage"]))
	_check(game.reactor.hp < pre_hp - 1.5, "wave 7 tank deals significant net damage to core")

	_check(is_equal_approx(game.reactor.damage, game.turret_damage()), "reactor damage uses the shared stat")
	_check(is_equal_approx(game.reactor.interval, game.turret_interval()), "reactor interval uses the shared stat")
	_check(is_equal_approx(game.reactor.range_px, game.turret_range_px()), "reactor range uses the shared stat")
	_check(is_equal_approx(game.reactor.max_hp, game.reactor_max_hp()), "reactor HP uses the shared stat")
	_check(is_equal_approx(game.reactor.regen, game.reactor_regen()), "reactor regen uses the shared stat")

	var panel: UpgradePanel = game.hud.upgrade_panel
	_check(panel._value_text("damage") == UITheme.dec(game.turret_damage()), "upgrade panel shows real damage")
	_check(panel._value_text("rate") == UITheme.dec(1.0 / game.turret_interval(), 2), "upgrade panel shows real shots/sec")
	_check(panel._value_text("range") == UITheme.whole(game.turret_range_px()), "upgrade panel shows real range units")
	_check(panel._value_text("hp") == UITheme.whole(game.reactor_max_hp()), "upgrade panel shows real max HP")
	for id in ["damage", "rate", "range", "hp"]:
		_check(not panel._value_text(id).contains("٪"), "upgrade panel never shows a percentage (%s)" % id)

	var saved_perm_damage := Save.perm_level("damage")
	var saved_card_barrel := Save.card_level("barrel")
	var saved_temp_damage := int(game.temp["damage"])
	Save.data["perm"]["damage"] = 1
	Save.data["cards"]["barrel"] = 1
	game.temp["damage"] = 2
	game.apply_stats()
	_check(is_equal_approx(game.turret_damage(), Stats.damage(1, 1, 2)), "damage combines permanent, card and in-run levels")
	_check(is_equal_approx(game.reactor.damage, game.turret_damage()), "displayed damage matches the firing value")
	Save.data["perm"]["damage"] = saved_perm_damage
	Save.data["cards"]["barrel"] = saved_card_barrel
	game.temp["damage"] = saved_temp_damage
	game.apply_stats()

	# --- continuous regeneration -------------------------------------------
	var saved_regen := Save.perm_level("regen")
	Save.data["perm"]["regen"] = 2
	game.apply_stats()
	var rate := game.reactor_regen()
	var maxhp: float = game.reactor.max_hp
	_check(is_equal_approx(rate, 2.0 * Balance.PERM_REGEN), "regen follows the permanent level")
	game.wave_active = true
	game.reactor.hp = maxhp - 5.0
	game._apply_regen(1.0)
	_check(is_equal_approx(game.reactor.hp, maxhp - 5.0 + rate), "regeneration runs during a wave")
	game.wave_active = false
	game.reactor.hp = maxhp - 5.0
	game._apply_regen(1.0)
	_check(is_equal_approx(game.reactor.hp, maxhp - 5.0 + rate), "regeneration runs between waves")
	game.reactor.hp = maxhp - rate * 0.4
	game._apply_regen(1.0)
	_check(is_equal_approx(game.reactor.hp, maxhp), "regeneration clamps at max HP")
	game.reactor.hp = 0.0
	game._apply_regen(1.0)
	_check(game.reactor.hp == 0.0, "regeneration never revives a destroyed reactor")

	game.start_stage(1)
	game.set_process(false)
	game.running = true
	game.paused = false
	game.destroying = false
	game.wave = 1
	game.wave_active = true
	game.wave_delay = 0.0
	game.spawn_queue.clear()
	game.enemies.clear()
	game.boss_pending = ""
	game.reactor.hp = game.reactor.max_hp - 5.0
	var hp_before_loop: float = game.reactor.hp
	game._process(0.5)
	_check(game.reactor.hp > hp_before_loop, "the main loop regenerates HP while a wave is active")
	Save.data["perm"]["regen"] = saved_regen
	game.start_stage(1)

	# --- in-run economy -----------------------------------------------------
	game.charge = 1000
	var before_charge := game.charge
	_check(game.buy_temp("damage"), "in-run damage upgrade purchases")
	_check(int(game.temp["damage"]) == 1, "in-run upgrade level rises")
	_check(game.charge == before_charge - Balance.temp_cost(0), "in-run price uses charge")

	game.emp_ready = true
	game.emp_cd = 0.0
	game.arm_emp()
	_check(game.emp_armed, "EMP arms when ready")
	game.arm_emp()
	_check(not game.emp_armed, "EMP toggles off")

	game.wave = 5
	game.wave_active = true
	game.stage_waves = 4
	game.hud.sync()
	_check(game.hud.wave_meter.current == 5, "wave meter tracks current wave")
	_check(game.hud.wave_meter.completed == 4, "wave meter tracks completed waves")
	_check(game.hud.wave_label.text.contains("۵"), "wave label reflects wave 5")
	_check(absf(game.hud.wave_block.get_global_rect().get_center().x - game.arena.get_center().x) < 2.0, "wave bar is centred over the arena")

	# --- turret alignment at runtime ---------------------------------------
	var dummy := Enemy.new()
	dummy.setup(Balance.enemy_spec("red", 1, 1), null)
	dummy.position = game.reactor.position + Vector2(game.reactor.range_px * 0.6, 0.0)
	add_child(dummy)
	await get_tree().process_frame
	game.bullets.clear_all()
	game.reactor.target = null
	game.reactor.aim = Vector2.LEFT
	game.reactor.cooldown = 0.0
	game.reactor.tick(0.016, [dummy])
	_check(game.bullets.bullets.is_empty(), "turret holds fire while the barrel is turned away")
	game.reactor.cooldown = 0.0
	for i in 40:
		game.reactor.tick(0.02, [dummy])
	_check(not game.bullets.bullets.is_empty(), "turret fires once the barrel aligns")

	game.bullets.clear_all()
	game.reactor.target = null
	game.reactor.aim = game.reactor.barrel_dir_to(dummy.position)
	game.reactor.cooldown = 0.0
	game.reactor.tick(0.016, [dummy])
	_check(game.bullets.bullets.size() == 1, "a pre-aligned turret fires without a delay")
	if game.bullets.bullets.size() > 0:
		var shot: Dictionary = game.bullets.bullets[0]
		var shot_pos: Vector2 = shot["p"]
		var shot_vel: Vector2 = shot["v"]
		_check(shot_pos.distance_to(game.reactor.muzzle_position()) < 0.01, "projectile leaves from the real muzzle")
		_check(shot_pos.distance_to(game.reactor.position) > game.reactor.radius, "projectile does not spawn inside the hub")
		_check(shot_vel.normalized().angle_to(game.reactor.aim) < 0.001, "projectile follows the drawn barrel")
	dummy.queue_free()
	await get_tree().process_frame

	# --- close-range cluster at 1x and 2x ----------------------------------
	# Enemies piled against the core used to make the barrel flip between
	# targets and never land a shot. The turret must keep hitting the group at
	# both simulation speeds.
	for mult in [1.0, 2.0]:
		game.bullets.clear_all()
		game.reactor.target = null
		game.reactor.cooldown = 0.0
		var cluster: Array = []
		for i in 5:
			var e := Enemy.new()
			e.setup(Balance.enemy_spec("red", 1, 1), game)
			e.hp = 100000.0
			e.max_hp = 100000.0
			var a := 0.5 + float(i) * 0.05
			e.position = game.reactor.position + Vector2(cos(a), sin(a)) * (game.reactor.radius + 24.0 + float(i) * 2.0)
			game.enemy_layer.add_child(e)
			cluster.append(e)
		await get_tree().process_frame
		for step in 300:
			var dt: float = 0.016 * float(mult)
			game.reactor.tick(dt, cluster)
			game.bullets.tick(dt, cluster, game.reactor.position, game.reactor.radius)
		var damaged := 0
		for e in cluster:
			if e.hp < e.max_hp:
				damaged += 1
		_check(damaged > 0, "close cluster takes hits at %sx speed" % mult)
		for e in cluster:
			e.queue_free()
		await get_tree().process_frame
	game.bullets.clear_all()
	game.reactor.target = null

	# Opposite close-range enemies: turret locks one target at a time instead of
	# shooting empty space between them.
	var opp_a := Enemy.new()
	opp_a.setup(Balance.enemy_spec("red", 1, 1), game)
	opp_a.hp = 15.0
	opp_a.max_hp = 15.0
	opp_a.position = game.reactor.position + Vector2(game.reactor.radius + 10.0, 0.0)
	var opp_b := Enemy.new()
	opp_b.setup(Balance.enemy_spec("red", 1, 1), game)
	opp_b.hp = 15.0
	opp_b.max_hp = 15.0
	opp_b.position = game.reactor.position + Vector2(-(game.reactor.radius + 10.0), 0.0)
	game.enemy_layer.add_child(opp_a)
	game.enemy_layer.add_child(opp_b)
	await get_tree().process_frame
	game.reactor.target = opp_a
	game.reactor.aim = Vector2.RIGHT
	game.reactor.cooldown = 0.0
	var opp_list := [opp_a, opp_b]
	for step in 450:
		game.reactor.tick(0.016, opp_list)
		game.bullets.tick(0.016, opp_list, game.reactor.position, game.reactor.radius)
	_check(opp_a.dead and opp_b.dead, "opposite close enemies are eliminated one by one")
	if is_instance_valid(opp_a):
		opp_a.queue_free()
	if is_instance_valid(opp_b):
		opp_b.queue_free()
	game.bullets.clear_all()
	game.reactor.target = null
	await get_tree().process_frame

	# --- enemy behaviours ---------------------------------------------------
	# Triangle: stops strictly inside the turret range, then fires.
	var tri := Enemy.new()
	tri.setup(Balance.enemy_spec("triangle", 1, 1), game)
	tri.position = game.reactor.position + Vector2(game.reactor.range_px + 80.0, 0.0)
	game.enemy_layer.add_child(tri)
	await get_tree().process_frame
	var steps := 0
	while steps < 900 and tri.position.distance_to(game.reactor.position) > tri.stop_dist + 0.5:
		tri.tick(0.05)
		steps += 1
	_check(tri.stop_dist <= game.reactor.range_px * 0.95, "triangle stop distance sits inside turret range")
	_check(tri.position.distance_to(game.reactor.position) <= game.reactor.range_px, "triangle enters range before it stops")
	game.bullets.clear_all()
	tri.shot_timer = 0.0
	tri.tick(0.016)
	_check(not game.bullets.bullets.is_empty(), "triangle fires only after entering range")
	game.bullets.clear_all()
	tri.queue_free()

	# Circle: performs a flank orbit without losing its radius.
	var cir := Enemy.new()
	cir.setup(Balance.enemy_spec("circle", 1, 1), game)
	cir.position = game.reactor.position + Vector2(game.reactor.range_px * 0.5, 0.0)
	game.enemy_layer.add_child(cir)
	await get_tree().process_frame
	var ang0: float = (cir.position - game.reactor.position).angle()
	var rad0: float = cir.position.distance_to(game.reactor.position)
	cir.tick(0.05)
	cir.tick(0.05)
	var ang1: float = (cir.position - game.reactor.position).angle()
	_check(cir.flank_left > 0.0, "circle starts a flank inside range")
	_check(absf(ang1 - ang0) > 0.001, "circle moves around the core")
	_check(absf(cir.position.distance_to(game.reactor.position) - rad0) < 1.0, "circle keeps its orbit radius")

	# Regular circle: dodges incoming projectiles fired from the core via movement.
	cir.flank_left = 0.0
	cir.flank_uses = 0
	cir.hp = 1000.0
	cir.max_hp = 1000.0
	var cir_bl := BulletLayer.new()
	add_child(cir_bl)
	cir_bl.arena = Rect2(-2000, -2000, 4000, 4000)
	cir_bl.game = game
	var before_dodge_pos := cir.position
	cir_bl.fire_player(cir.position - Vector2(55.0, 0.0), Vector2.RIGHT, 10.0)
	cir_bl.tick(0.10, [cir], Vector2.ZERO, 10.0)
	_check(cir.position.distance_to(before_dodge_pos) > 8.0 and is_equal_approx(cir.hp, 1000.0), "regular circle dodges projectile through agile movement")
	cir_bl.queue_free()
	cir.queue_free()

	# Circle boss: rotates on approach and dodges 2 out of every 5 core shots.
	var cboss := Enemy.new()
	cboss.setup(Balance.enemy_spec("boss2", 2, 10), game)
	cboss.position = game.reactor.position + Vector2(180.0, 0.0)
	cboss.hp = 10000.0
	cboss.max_hp = 10000.0
	cboss.flank_uses = 0
	game.enemy_layer.add_child(cboss)
	await get_tree().process_frame
	var spin0 := cboss.spin_angle
	cboss.tick(0.1)
	_check(cboss.spin_angle > spin0, "circle boss rotates as it approaches")
	var cboss_bl := BulletLayer.new()
	add_child(cboss_bl)
	cboss_bl.arena = Rect2(-2000, -2000, 4000, 4000)
	cboss_bl.game = game
	var hits_landed := 0
	for shot_i in 5:
		var prev_hp := cboss.hp
		cboss_bl.fire_player(cboss.position - Vector2(60.0, 0.0), Vector2.RIGHT, 10.0)
		cboss_bl.tick(0.12, [cboss], Vector2.ZERO, 10.0)
		if cboss.hp < prev_hp:
			hits_landed += 1
	_check(hits_landed == 3, "circle boss dodges 2 out of every 5 shots")
	cboss_bl.queue_free()
	cboss.queue_free()

	# Pentagon: the shield absorbs damage and must break before the body takes any.
	var pent := Enemy.new()
	pent.setup(Balance.enemy_spec("pentagon", 1, 1), game)
	_check(pent.shield_on and pent.shield_max > 0.0, "pentagon spawns with a shield")
	var body_hp: float = pent.hp
	pent.take_damage(pent.shield_max)
	_check(not pent.shield_on, "shield breaks when its HP is spent")
	_check(is_equal_approx(pent.hp, body_hp), "shield damage never reaches the body")
	pent.take_damage(10.0)
	_check(pent.hp < body_hp, "body takes damage after the shield breaks")
	pent.queue_free()
	await get_tree().process_frame

	# --- swept collision ----------------------------------------------------
	var bl := BulletLayer.new()
	add_child(bl)
	bl.arena = Rect2(-2000, -2000, 4000, 4000)
	bl.game = null
	var target_enemy := Enemy.new()
	target_enemy.setup(Balance.enemy_spec("yellow", 1, 1), null)
	target_enemy.radius = 4.0
	target_enemy.hp = 1000.0
	target_enemy.max_hp = 1000.0
	target_enemy.position = Vector2.ZERO
	add_child(target_enemy)
	await get_tree().process_frame
	_check(BulletLayer.segment_hits_circle(Vector2(-100, 0), Vector2(100, 0), Vector2.ZERO, 5.0), "segment test catches a crossing")
	_check(not BulletLayer.segment_hits_circle(Vector2(-100, 20), Vector2(100, 20), Vector2.ZERO, 5.0), "segment test rejects a near miss")

	bl.fire_player(Vector2(-10, 0), Vector2.RIGHT, 10.0)
	bl.tick(0.016, [target_enemy], Vector2.ZERO, 10.0)
	_check(is_equal_approx(target_enemy.hp, 990.0), "normal-speed shot lands")

	target_enemy.hp = 1000.0
	bl.fire_player(Vector2(-50, 0), Vector2.RIGHT, 10.0)
	bl.tick(0.2, [target_enemy], Vector2.ZERO, 10.0)
	_check(is_equal_approx(target_enemy.hp, 990.0), "2x-speed shot cannot tunnel through a small enemy")

	target_enemy.hp = 1000.0
	target_enemy.prev_pos = Vector2(100, 0)
	target_enemy.position = Vector2(-100, 0)
	target_enemy._prev_valid = true
	bl.fire_player(Vector2(-20, 0), Vector2.RIGHT, 10.0)
	bl.tick(0.1, [target_enemy], Vector2.ZERO, 10.0)
	_check(is_equal_approx(target_enemy.hp, 990.0), "sweep accounts for enemy movement")

	target_enemy.hp = 1000.0
	target_enemy.prev_pos = Vector2.ZERO
	target_enemy.position = Vector2.ZERO
	for y in [-6.0, 0.0, 6.0]:
		bl.fire_player(Vector2(-200, y), Vector2.RIGHT, 10.0)
	bl.tick(0.25, [target_enemy], Vector2.ZERO, 10.0)
	_check(is_equal_approx(target_enemy.hp, 970.0), "multiple bullets all register")
	_check(bl.bullets.is_empty(), "spent bullets are removed")
	target_enemy.queue_free()
	bl.queue_free()
	await get_tree().process_frame

	# --- failure sequence guards -------------------------------------------
	game.destroying = true
	var hp_before: float = game.reactor.hp
	game.damage_reactor(999.0)
	_check(is_equal_approx(game.reactor.hp, hp_before), "destroying reactor ignores damage")
	game.destroying = false
	game._destroy_started = true
	var running_before: bool = game.running
	game._start_destruction()
	_check(game.running == running_before and not game.destroying, "destruction sequence triggers once")
	game._reset_stage()
	_check(game.reactor.hp == game.reactor.max_hp, "stage reset restores the reactor")
	_check(not game._destroy_started, "stage reset clears the destruction guard")

	# --- run start / stage transition --------------------------------------
	Save.data["checkpoint"] = 3
	Save.data["cards"]["barrel"] = 2
	game.start_stage(1)
	_check(game.stage == 1, "a run always starts at stage 1")
	_check(game.wave == 0, "a run starts before wave 1 spawns")
	_check(int(game.temp["damage"]) == 0, "a fresh run clears in-run upgrades")
	_check(game.charge == game.starting_charge(), "a fresh run restores starting charge")
	_check(game.emp_ready == Save.is_unlocked("emp"), "EMP availability reflects unlock progression")
	_check(Save.card_level("barrel") == 0, "a fresh run clears collected cards")

	Save.data["cards"]["barrel"] = 1
	game.temp = {"damage": 2, "rate": 1, "range": 3}
	game.charge = 77
	game.start_stage(2, true)
	_check(game.stage == 2, "boss reward advances the stage")
	_check(int(game.temp["damage"]) == 2 and int(game.temp["rate"]) == 1 and int(game.temp["range"]) == 3, "stage advance keeps in-run upgrades")
	_check(game.charge == 77, "stage advance keeps unspent charge")
	_check(Save.card_level("barrel") == 1, "stage advance keeps collected cards")
	_check(is_equal_approx(game.reactor.hp, game.reactor.max_hp), "stage advance refills the reactor")
	game.start_stage(1)

	# --- live wave simulation ----------------------------------------------
	game._update_waves(2.0)
	_check(game.wave == 1 and game.wave_active, "wave 1 begins after the opening delay")
	game._update_waves(0.25)
	_check(game.enemies.size() >= 1, "wave 1 spawns an enemy")
	game.start_stage(1)

	# --- pause dialog -------------------------------------------------------
	var overlay := Control.new()
	overlay.size = Vector2(1280, 720)
	add_child(overlay)
	Dialogs.pause(game, overlay)
	await get_tree().process_frame
	var texts := _collect_text(overlay)
	_check(not texts.has("تنظیمات"), "pause has no settings entry")
	_check(not texts.has("ارتقاهای هسته"), "pause has no core upgrades")
	_check(not texts.has("ارتقای موقت"), "pause has no temporary upgrade popup")
	_check(texts.has("شروع دوباره") and not texts.has("Restart"), "pause offers a Persian restart")
	overlay.queue_free()
	await get_tree().process_frame

	# --- game over / victory dialogs ---------------------------------------
	overlay = Control.new()
	overlay.size = Vector2(1280, 720)
	add_child(overlay)
	Dialogs.game_over(game, overlay, true)
	await get_tree().process_frame
	var go_texts := _collect_text(overlay)
	_check(go_texts.has("شروع دوباره"), "game over offers a plain restart")
	var has_perm_tip := false
	for gt in go_texts:
		if str(gt).contains("ارتقاهای هسته") and str(gt).contains("منوی اصلی"):
			has_perm_tip = true
	_check(has_perm_tip and go_texts.has("منوی اصلی (ارتقای دائمی)"), "first defeat guides player back to Main Menu Core Upgrades")
	overlay.queue_free()
	await get_tree().process_frame

	overlay = Control.new()
	overlay.size = Vector2(1280, 720)
	add_child(overlay)
	Dialogs.victory(game, overlay)
	await get_tree().process_frame
	var vic_texts := _collect_text(overlay)
	_check(vic_texts.has("پیروزی"), "victory dialog opens")
	overlay.queue_free()
	await get_tree().process_frame

	# --- boss card selection ------------------------------------------------
	for id in ["barrel", "lens", "capacitor"]:
		Save.data["cards"][id] = 0
	var host := Control.new()
	host.size = Vector2(1280, 720)
	add_child(host)

	# First boss: one pick, applied on the first click.
	var done := {"n": 0}
	var cp := CardPanel.new()
	cp.game = game
	cp.needed = 1
	cp.on_done = func(): done["n"] += 1
	host.add_child(cp)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(cp.offered.size() > 0, "boss reward offers at least one card")
	var card_id := str(cp.offered[0])
	var card_before := Save.card_level(card_id)
	cp._pick(card_id)
	_check(Save.card_level(card_id) == card_before + 1, "single pick applies exactly once")
	_check(cp.applied, "card panel records the pick")
	_check(not cp._dim.visible and not cp._panel.visible, "card menu closes immediately on pick")
	cp._pick(card_id)
	_check(Save.card_level(card_id) == card_before + 1, "a second click cannot apply the card twice")
	await get_tree().create_timer(1.8).timeout
	_check(done["n"] == 1, "single-card animation finishes exactly once")
	_check(not is_instance_valid(cp), "card panel leaves after the animation")
	await get_tree().process_frame

	# Later bosses: two distinct picks, applied together.
	for id in ["barrel", "lens", "capacitor"]:
		Save.data["cards"][id] = 0
	var done2 := {"n": 0}
	var cp2 := CardPanel.new()
	cp2.game = game
	cp2.needed = 2
	cp2.on_done = func(): done2["n"] += 1
	host.add_child(cp2)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(cp2.needed == 2, "later boss rewards ask for two cards")
	_check(cp2.offered.size() >= 2, "two-card reward offers two choices")
	var a := str(cp2.offered[0])
	var b := str(cp2.offered[1])
	var ab := Save.card_level(a)
	var bb := Save.card_level(b)
	cp2._pick(a)
	_check(not cp2.applied and Save.card_level(a) == ab, "first of two picks waits for the second")
	_check(cp2.picked.size() == 1, "first pick is highlighted")
	cp2._pick(a)
	_check(cp2.picked.is_empty(), "clicking a highlighted card deselects it")
	cp2._pick(a)
	cp2._pick(b)
	_check(cp2.applied, "second distinct pick completes the reward")
	_check(Save.card_level(a) == ab + 1 and Save.card_level(b) == bb + 1, "both chosen cards apply")
	cp2._pick(b)
	_check(Save.card_level(b) == bb + 1, "completed reward cannot be applied again")
	await get_tree().create_timer(2.2).timeout
	_check(done2["n"] == 1, "two-card animation finishes exactly once")
	_check(not is_instance_valid(cp2), "two-card panel leaves after the animation")
	host.queue_free()
	await get_tree().process_frame

	# --- new cards & endless mode -----------------------------------------
	Save.reset_cards()
	game.start_stage(1)
	Save.data["cards"]["nova"] = 1
	Save.data["cards"]["dual_barrel"] = 1
	game.bullets.clear_all()
	var en_front := Enemy.new()
	en_front.setup(Balance.enemy_spec("red", 1, 1), game)
	en_front.position = game.reactor.position + Vector2(90, 0)
	game.enemy_layer.add_child(en_front)
	game.reactor.aim = Vector2.RIGHT
	game.reactor.target = en_front
	game.reactor.cooldown = 0.0
	game.reactor._fire()
	_check(game.bullets.bullets.size() == 2, "dual_barrel fires both front and rear projectiles simultaneously")
	game.bullets.clear_all()
	game.reactor._fire_nova(1)
	_check(game.bullets.bullets.size() == Balance.CARD_NOVA_BOLTS[1], "nova card fires radial bolts around the core")
	game.bullets.clear_all()
	en_front.queue_free()

	game.start_endless()
	game.begin_wave()
	_check(game.endless_mode and game.boss_pending == "" and not game.spawn_queue.is_empty(), "endless mode spawns escalating mixed waves with no boss")
	game.start_stage(1)
	Save.reset_cards()

	# --- menu + dialogs -----------------------------------------------------
	Save.data["name_confirmed"] = true
	Save.data["first_run_done"] = true
	Save.data["endless_unlocked"] = false
	Save.data["tutorials"]["first_defeat_menu"] = false
	var menu := MainMenu.new()
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check(menu._tutorial != null and menu._tutorial.visible, "main menu shows permanent upgrades tutorial spotlight after first defeat")
	menu._perm_btn.emit_signal("pressed")
	await get_tree().process_frame
	_check(Save.tutorial_done("first_defeat_menu"), "clicking core upgrades dismisses menu tutorial and opens workshop")
	Dialogs.clear_overlays(menu)
	await get_tree().process_frame
	var mt := _collect_text(menu)
	_check(not mt.has("امتیاز کل"), "main menu has no total score")
	_check(mt.has("ارتقاهای هسته") and mt.has("جدول امتیازات") and mt.has("درباره ما"), "main menu keeps core upgrades, leaderboard and about us")
	_check(menu._play_btn.text == "شروع", "start button reads شروع before endless unlock")
	_check(menu.get("_sound_popup") == null, "main menu has no volume popup")
	# The opening screen must not advertise gameplay numbers.
	_check(menu.get("_stat_labels") == null, "main menu has no stat strip")
	for t in mt:
		_check(not str(t).contains("آسیب") and not str(t).contains("شلیک"), "main menu shows no damage/rate stats")

	# Verify Endless Main Menu layout ("ادامه" primary + "شروع از مرحله ۱" secondary)
	Save.unlock_endless()
	var menu_endless := MainMenu.new()
	add_child(menu_endless)
	await get_tree().process_frame
	_check(menu_endless._continue_btn != null and menu_endless._continue_btn.text == "ادامه", "unlocked endless adds Continue button above Start")
	_check(menu_endless._play_btn.text == "شروع از مرحله ۱", "unlocked endless renames Start to Start from Level 1")
	menu_endless.queue_free()
	await get_tree().process_frame

	# Verify Settings dialog with red Delete & Restart + About Us social dialog + collapsible Leaderboard Invite
	Dialogs.settings(menu, func(): pass)
	await get_tree().process_frame
	var st_texts := _overlay_text(menu)
	_check(st_texts.has("تنظیمات") and st_texts.has("حذف کامل و شروع دوباره"), "settings dialog includes red Delete and Restart action")
	Dialogs.clear_overlays(menu)
	await get_tree().process_frame

	Dialogs.about_us(menu)
	await get_tree().process_frame
	var ab_texts := _overlay_text(menu)
	var has_socials := false
	for abt in ab_texts:
		if str(abt).contains("official.sanjabism"):
			has_socials = true
	_check(ab_texts.has("درباره ما") and has_socials, "about us dialog shows Instagram and Telegram links")
	Dialogs.clear_overlays(menu)
	await get_tree().process_frame

	Dialogs.leaderboard(menu)
	await get_tree().process_frame
	var lb_texts := _overlay_text(menu)
	_check(lb_texts.has("دعوت دوستان (+۵۰ اعتبار دوطرفه) ▾"), "leaderboard tucks invite section inside collapsible toggle")
	Dialogs.clear_overlays(menu)
	await get_tree().process_frame

	# Verify wipe_all_and_restart clears progression & intro_seen back to beginning
	Save.data["scrap"] = 500
	Save.data["intro_seen"] = true
	Save.wipe_all_and_restart()
	_check(int(Save.data["scrap"]) == 0 and not Save.is_intro_seen() and not Save.is_first_run_done() and not Save.is_endless_unlocked(), "wipe_all_and_restart erases progress back to opening cinematic")
	Save.data["name_confirmed"] = true

	var vol_before_menu := float(Save.data["settings"]["volume"])
	var muted_before_menu := Save.is_muted()
	Save.data["settings"]["muted"] = false
	Snd.set_muted(false)
	menu._toggle_mute()
	_check(Save.is_muted(), "sound button mutes")
	_check(Snd.muted, "mute reaches the audio manager")
	_check(is_equal_approx(float(Save.data["settings"]["volume"]), vol_before_menu), "muting never zeroes the volume")
	menu._toggle_mute()
	_check(not Save.is_muted(), "sound button unmutes")
	Save.data["settings"]["muted"] = muted_before_menu
	Snd.set_muted(muted_before_menu)

	Dialogs.profile(menu)
	await get_tree().process_frame
	var pt := _overlay_text(menu)
	_check(pt.has("تغییر نام") and pt.has("ذخیرهٔ نام"), "profile allows renaming")
	_check(not pt.has("تنظیمات"), "profile has no settings entry")
	_check(not pt.has("جدول امتیازات"), "profile has no leaderboard entry")
	_check(pt.has("امتیاز کل"), "profile shows the total score")
	Dialogs.clear_overlays(menu)
	await get_tree().process_frame

	Dialogs.permanent_upgrades(menu, null, Callable(), true)
	await get_tree().process_frame
	var ut := _overlay_text(menu)
	_check(ut.has("بازسازی سلامت") and ut.has("شارژ اولیه"), "core dialog lists every stat")
	_check(_has_scroll(menu), "core upgrades dialog scrolls its list")
	var has_pct := false
	for t in ut:
		if str(t).contains("٪"):
			has_pct = true
	_check(not has_pct, "permanent dialog uses real units, not percentages")
	var icons: Array = []
	_collect_icons(menu, icons)
	var scrap_ok := true
	var scrap_icons := 0
	for icon in icons:
		if (icon as GeometryIcon).kind == "scrap":
			scrap_icons += 1
			var p: Node = icon.get_parent()
			var has_amount := false
			if p is HBoxContainer:
				for s in p.get_children():
					if s is Label and (s as Label).text != "":
						has_amount = true
			if not has_amount:
				scrap_ok = false
	_check(scrap_icons > 0 and scrap_ok, "scrap icons share a container with their amount")
	Dialogs.clear_overlays(menu)
	await get_tree().process_frame

	# --- purchase feedback only on success ---------------------------------
	Save.data["scrap"] = 0
	Save.data["perm"]["damage"] = 0
	var froot := Control.new()
	froot.size = Vector2(640, 480)
	add_child(froot)
	var fpanel := Control.new()
	froot.add_child(fpanel)
	var fvalue := UIKit.label("۰", 20)
	fpanel.add_child(fvalue)
	var frow := {
		"row": fpanel, "style": UITheme.panel_sb(), "value": fvalue, "accent": UITheme.DAMAGE,
	}
	await get_tree().process_frame
	var fcount := froot.get_child_count()
	Dialogs._buy_perm("damage", froot, null, Vector2(1280, 720), frow, func(): pass)
	_check(Save.perm_level("damage") == 0, "purchase fails without scrap")
	_check(froot.get_child_count() == fcount, "failed purchase shows no feedback")
	Save.data["scrap"] = 1000
	Dialogs._buy_perm("damage", froot, null, Vector2(1280, 720), frow, func(): pass)
	_check(Save.perm_level("damage") == 1, "purchase succeeds with scrap")
	_check(froot.get_child_count() == fcount + 1, "successful purchase shows local feedback")
	froot.queue_free()
	await get_tree().process_frame

	# --- permanent purchase rules ------------------------------------------
	Save.data["scrap"] = 1000
	Save.data["perm"]["hp"] = Balance.PERM_MAX
	_check(not Save.buy_perm("hp"), "permanent upgrades stop at the cap")
	Save.data["scrap"] = 0
	Save.data["perm"]["hp"] = 0
	_check(not Save.buy_perm("hp"), "permanent upgrades need scrap")
	Save.data["scrap"] = 1000
	_check(Save.buy_perm("hp"), "permanent upgrades purchase with scrap")
	_check(Save.perm_level("hp") == 1, "permanent purchase raises the level")

	Dialogs.name_registration(menu, func(): pass)
	await get_tree().process_frame
	var rt := _overlay_text(menu)
	_check(rt.has("به هستهٔ زرد خوش آمدید"), "registration dialog opens")
	Dialogs.clear_overlays(menu)
	await get_tree().process_frame
	menu.queue_free()
	game.queue_free()
	await get_tree().process_frame


func _collect_text(n: Node, out: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	if n is Label:
		out.append((n as Label).text)
	elif n is Button:
		out.append((n as Button).text)
	for c in n.get_children():
		_collect_text(c, out)
	return out


func _overlay_text(parent: Control) -> PackedStringArray:
	var out := PackedStringArray()
	for c in parent.get_children():
		if c.has_meta("overlay"):
			_collect_text(c, out)
	return out


func _collect_icons(n: Node, out: Array) -> void:
	if n is GeometryIcon:
		out.append(n)
	for c in n.get_children():
		_collect_icons(c, out)


func _has_scroll(n: Node) -> bool:
	if n is ScrollContainer:
		return true
	for c in n.get_children():
		if _has_scroll(c):
			return true
	return false
