extends Node
## Focused headless checks for the YELLOWCORE upgrade. Does not write the save.

var _fails := 0
var _checks := 0


func _ready() -> void:
	await get_tree().process_frame
	await _run()
	for p in Snd._players:
		p.stop()
	await get_tree().create_timer(0.2).timeout
	for p in Snd._players:
		p.stop()
		p.stream = null
	await get_tree().process_frame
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
	# --- save defaults / migration -----------------------------------------
	var d: Dictionary = Save.defaults()
	_check(int(d["perm"]["regen"]) == 0, "regen defaults to 0")
	_check(bool(d["settings"]["muted"]) == false, "muted defaults to false")
	_check(bool(d["name_confirmed"]) == false, "fresh save requires registration")

	_check(Save.is_valid_name("نام فارسی"), "Persian name is valid")
	_check(Save.is_valid_name("Player_1"), "latin name is valid")
	_check(not Save.is_valid_name(""), "empty name rejected")
	_check(not Save.is_valid_name("   "), "whitespace name rejected")
	_check(not Save.is_valid_name("abcdefghijklmnopqrstuvwxy"), "25 chars rejected")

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

	# --- balance ------------------------------------------------------------
	_check(Balance.spawn_interval(1, 1) > Balance.spawn_interval(4, 1), "early spawns are slower")
	_check(Balance.spawn_interval(1, 10) < Balance.spawn_interval(1, 1), "spawns ramp within a stage")
	var plan1: Dictionary = Balance.wave_plan(1, 1)
	_check(int(plan1["groups"][0][1]) == 1, "stage 1 wave 1 spawns one enemy")
	var plan_boss: Dictionary = Balance.wave_plan(1, 10)
	_check(str(plan_boss["boss"]) == "boss1", "wave 10 is the stage boss")
	var plan_late: Dictionary = Balance.wave_plan(4, 10)
	_check(str(plan_late["boss"]) == "boss4", "stage 4 boss intact")
	_check(Balance.wave_delay(1) > Balance.wave_delay(4), "stage 1 has longer breathers")

	# --- turret alignment ---------------------------------------------------
	_check(Reactor.is_aligned(Vector2.RIGHT, Vector2.RIGHT), "aligned barrel can fire")
	_check(Reactor.is_aligned(Vector2.RIGHT, Vector2.RIGHT.rotated(0.05)), "small offset can fire")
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

	# --- runtime objects ----------------------------------------------------
	var game := GameScreen.new()
	add_child(game)
	await get_tree().process_frame
	_check(game.hud != null and game.hud.wave_meter != null, "HUD builds wave meter")
	_check(game.hud.upgrade_panel != null, "HUD builds upgrade panel")
	_check(game.hud.upgrade_panel._boxes.size() == 3, "upgrade panel has three boxes")
	_check(game.reactor_regen() == float(Save.perm_level("regen")) * Balance.PERM_REGEN, "regen follows the saved level")

	var old_regen := Save.perm_level("regen")
	Save.data["perm"]["regen"] = 2
	_check(is_equal_approx(game.reactor_regen(), Balance.PERM_REGEN * 2.0), "regen scales with level")
	game.reactor.regen = game.reactor_regen()
	game.reactor.hp = game.reactor.max_hp - 0.2
	game._apply_regen(1.0)
	_check(is_equal_approx(game.reactor.hp, game.reactor.max_hp), "regen never exceeds max HP")
	game.reactor.hp = game.reactor.max_hp - 5.0
	var hp_during: float = game.reactor.hp
	game.wave_active = true
	game._apply_regen(1.0)
	_check(is_equal_approx(game.reactor.hp, hp_during), "regeneration pauses during a wave")
	game.wave_active = false
	game.reactor.hp = 0.0
	game._apply_regen(1.0)
	_check(game.reactor.hp == 0.0, "regen does not revive a destroyed reactor")
	Save.data["perm"]["regen"] = old_regen
	game.apply_stats()

	game.charge = 1000
	var before_charge := game.charge
	_check(game.buy_temp("damage"), "in-run damage upgrade purchases")
	_check(int(game.temp["damage"]) == 1, "in-run upgrade level rises")
	_check(game.charge == before_charge - Balance.temp_cost(0), "in-run price uses charge")

	game.wave = 5
	game.wave_active = true
	game.stage_waves = 4
	game.hud.sync()
	_check(game.hud.wave_meter.current == 5, "wave meter tracks current wave")
	_check(game.hud.wave_meter.completed == 4, "wave meter tracks completed waves")
	_check(game.hud.wave_label.text.contains("۵"), "wave label reflects wave 5")

	var overlay := Control.new()
	add_child(overlay)
	Dialogs.pause(game, overlay)
	await get_tree().process_frame
	var texts := _collect_text(overlay)
	_check(not texts.has("ارتقاهای دائمی"), "pause has no permanent upgrades")
	_check(not texts.has("ارتقای موقت"), "pause has no temporary upgrade popup")
	overlay.queue_free()
	await get_tree().process_frame

	game.emp_ready = true
	game.emp_cd = 0.0
	game.arm_emp()
	_check(game.emp_armed, "EMP arms when ready")
	game.arm_emp()
	_check(not game.emp_armed, "EMP toggles off")

	# --- turret alignment at runtime ---------------------------------------
	var dummy := Enemy.new()
	dummy.position = game.reactor.position + Vector2(game.reactor.range_px * 0.6, 0.0)
	add_child(dummy)
	game.bullets.clear_all()
	game.reactor.aim = Vector2.LEFT
	game.reactor.cooldown = 0.0
	game.reactor.tick(0.016, [dummy])
	_check(game.bullets.bullets.is_empty(), "turret holds fire while the barrel is turned away")
	game.reactor.cooldown = 0.0
	for i in 30:
		game.reactor.tick(0.02, [dummy])
	_check(not game.bullets.bullets.is_empty(), "turret fires once the barrel aligns")
	game.bullets.clear_all()
	dummy.queue_free()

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
	_check(game.reactor.hp == game.reactor.max_hp, "stage restart restores the reactor")
	_check(not game._destroy_started, "stage restart clears the destruction guard")

	# --- live wave simulation ----------------------------------------------
	game.start_stage(1)
	await get_tree().create_timer(2.9).timeout
	_check(game.wave_active, "wave 1 starts after the opening delay")
	_check(game.enemies.size() >= 1, "wave 1 spawns an enemy")

	game.queue_free()
	await get_tree().process_frame

	# --- menu + dialogs -----------------------------------------------------
	var menu := MainMenu.new()
	add_child(menu)
	await get_tree().process_frame
	var mt := _collect_text(menu)
	_check(not mt.has("تنظیمات"), "main menu has no settings button")
	_check(not mt.has("امتیاز کل"), "main menu has no total score")
	_check(mt.has("ارتقاهای دائمی") and mt.has("جدول امتیازات"), "main menu keeps upgrades and leaderboard")
	var has_start := false
	for t in mt:
		if str(t).contains("شروع"):
			has_start = true
	_check(has_start, "main menu shows the stage start action")
	Dialogs.profile(menu)
	await get_tree().process_frame
	var pt := _collect_text(menu)
	_check(pt.has("تغییر نام") and pt.has("ذخیرهٔ نام"), "profile allows renaming")
	Dialogs.clear_overlays(menu)
	await get_tree().process_frame

	Dialogs.name_registration(menu, func(): pass)
	await get_tree().process_frame
	var rt := _collect_text(menu)
	_check(rt.has("به YELLOWCORE خوش آمدید"), "registration dialog opens")
	Dialogs.clear_overlays(menu)
	await get_tree().process_frame
	menu.queue_free()
	await get_tree().process_frame

	# --- live save compatibility -------------------------------------------
	_check(Save.data.has("perm") and (Save.data["perm"] as Dictionary).has("regen"), "live save has regen key")
	_check(str(Save.data.get("player_name", "")) != "", "live save has a player name")
	_check(FileAccess.file_exists(Save.PATH), "save file exists")
	print("player=", Save.data.get("player_name"), " scrap=", Save.data.get("scrap"), " regen=", Save.perm_level("regen"))


func _collect_text(n: Node, out: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	if n is Label:
		out.append((n as Label).text)
	elif n is Button:
		out.append((n as Button).text)
	for c in n.get_children():
		_collect_text(c, out)
	return out
