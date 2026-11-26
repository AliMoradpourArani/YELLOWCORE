extends Node2D
class_name GameScreen
## Runs one attempt: arena, reactor, waves, economy, speed control, EMP.

signal exit_to_menu

const IntroCutsceneScript := preload("res://scripts/game/intro_cutscene.gd")

var cam: Camera2D
var cutscene: Node2D = null
var intro_playing := false

var arena := Rect2()
var arena_mask: Control
var playfield: Node2D
var arena_fill: Node2D
var arena_frame: Node2D
var reactor
var bullets
var fx
var hud
var enemy_layer: Node2D

var stage := 1
var wave := 0
var charge := 0
var temp := {
	"damage": 0, "rate": 0, "range": 0, "crit": 0,
	"hp": 0, "defense": 0, "thorns": 0, "regen": 0,
	"cash_bonus": 0, "free_up": 0,
}
var speed_mult := 1.0
var paused := false
var running := false

var enemies: Array = []
var spawn_queue: Array = []
var spawn_timer := 0.0
var wave_active := false
var wave_delay := 0.0
var boss_pending := ""
var boss: Enemy = null

var attempt_kills := 0
var attempt_waves := 0
var attempt_bosses := 0
var stage_kills := 0
var stage_waves := 0
var stage_bosses := 0
var stage_cleared := false
var scrap_earned := 0

var emp_ready := false
var emp_cd := 0.0
var emp_armed := false

var destroying := false
var _destroy_started := false
var _shake := 0.0
var _tension_t := 0.0

var tutorial_pause := false
var tutorial_step := ""
var _emp_swarm_pending := false
var _emp_swarm_wait := 0.0

var _hud_timer := 0.0
var _bounds_timer := 0.0
var _last_top := 0.0
var _last_bottom := 0.0

var endless_mode := false
var endless_wave := 0
var world_scale := 1.0
var _run_start_best := 0
var _near_miss_msg := ""
var _streak_kills := 0
var _streak_t := 0.0


func _ready() -> void:
	Engine.max_fps = 60
	OS.low_processor_usage_mode = false

	# Clip layer masks every gameplay element (range ring, enemies, bullets, FX)
	# strictly to the arena rectangle while keeping GameScreen world coordinates.
	arena_mask = Control.new()
	arena_mask.name = "ArenaMask"
	arena_mask.clip_contents = true
	arena_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(arena_mask)

	playfield = Node2D.new()
	playfield.name = "Playfield"
	arena_mask.add_child(playfield)

	arena_fill = Node2D.new()
	arena_fill.name = "ArenaFill"
	arena_fill.draw.connect(_draw_arena_fill)
	playfield.add_child(arena_fill)

	reactor = Reactor.new()
	reactor.game = self
	playfield.add_child(reactor)

	bullets = BulletLayer.new()
	bullets.game = self
	playfield.add_child(bullets)

	enemy_layer = Node2D.new()
	enemy_layer.name = "Enemies"
	playfield.add_child(enemy_layer)

	fx = FxLayer.new()
	playfield.add_child(fx)

	arena_frame = Node2D.new()
	arena_frame.name = "ArenaFrame"
	arena_frame.draw.connect(_draw_arena_frame)
	add_child(arena_frame)

	hud = GameHUD.new()
	hud.game = self
	add_child(hud)

	cam = Camera2D.new()
	cam.enabled = true
	add_child(cam)

	get_viewport().size_changed.connect(_recalc_arena)
	_recalc_arena()
	_check_arena_bounds()
	if not Save.is_intro_seen() and DisplayServer.get_name() != "headless":
		play_intro_cutscene()
	else:
		start_stage(1)


func play_intro_cutscene() -> void:
	if intro_playing:
		return
	intro_playing = true
	running = false
	paused = false
	wave_active = false
	OS.low_processor_usage_mode = false
	if reactor != null:
		reactor.visible = false
	if hud != null and hud.root != null:
		hud.root.visible = false
		hud.root.modulate.a = 0.0
	if cam != null:
		cam.position = arena.get_center() if arena.size.x > 0.0 else get_viewport_rect().size * 0.5
		cam.zoom = Vector2(1.65, 1.65)
	if cutscene != null and is_instance_valid(cutscene):
		cutscene.queue_free()
	cutscene = IntroCutsceneScript.new()
	add_child(cutscene)
	cutscene.finished.connect(_on_intro_cutscene_finished)
	var vs := get_viewport_rect().size
	var rpos: Vector2 = reactor.position if reactor != null else vs * 0.5
	cutscene.start(rpos, Rect2(Vector2.ZERO, vs))


func _on_intro_cutscene_finished() -> void:
	intro_playing = false
	Save.mark_intro_seen()
	if reactor != null:
		reactor.visible = true
	if cutscene != null and is_instance_valid(cutscene):
		cutscene.queue_free()
		cutscene = null
	var vs := get_viewport_rect().size
	if hud != null and hud.root != null:
		hud.root.visible = true
		hud.root.modulate.a = 0.0
	start_stage(1)
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		if cam != null:
			cam.position = vs * 0.5
			cam.zoom = Vector2.ONE
		if hud != null and hud.root != null:
			hud.root.modulate.a = 1.0
		return
	var tw := create_tween()
	tw.set_parallel(true)
	if cam != null:
		tw.tween_property(cam, "zoom", Vector2.ONE, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(cam, "position", vs * 0.5, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if hud != null and hud.root != null:
		tw.tween_property(hud.root, "modulate:a", 1.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ===========================================================================
# Simulation
# ===========================================================================
func _process(delta: float) -> void:
	var mcp_probe := get_node_or_null("/root/MCPRuntimeProbe")
	if mcp_probe != null and mcp_probe.has_method("check_force_break"):
		mcp_probe.check_force_break()
	if intro_playing:
		if cutscene != null and cutscene.get("core_installed") and reactor != null and not reactor.visible:
			reactor.visible = true
			if fx != null:
				fx.ring(reactor.position, Color("#5cff9a"), 12.0, 46.0, 0.45, 2.5)
		return
	if destroying:
		fx.tick(delta)
		reactor.tick_destruction(delta)
		if _shake > 0.0:
			_shake = maxf(0.0, _shake - delta)
			var amp := 7.0 * (_shake / 0.45)
			position = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
		return
	# The HUD only moves on resize or font-size breakpoints; polling its bounds
	# every frame is wasted work on an edge device.
	_bounds_timer += delta
	if hud != null and _bounds_timer >= 0.25:
		_bounds_timer = 0.0
		_check_arena_bounds()
	if not running or paused or tutorial_pause:
		return
	var dt := delta * speed_mult
	_tension_t += delta
	if _streak_t > 0.0:
		_streak_t = maxf(0.0, _streak_t - dt)
		if _streak_t <= 0.0:
			_streak_kills = 0

	emp_cd = maxf(0.0, emp_cd - dt)
	_update_waves(dt)
	for i in range(enemies.size() - 1, -1, -1):
		var e: Enemy = enemies[i]
		if is_instance_valid(e) and not e.dead:
			e.tick(dt)
	bullets.tick(dt, enemies, reactor.position, reactor.radius)
	reactor.tick(dt, enemies)
	_apply_regen(dt)
	fx.tick(dt)

	if _emp_swarm_wait > 0.0:
		_emp_swarm_wait -= dt
		if _emp_swarm_wait <= 0.0 and not enemies.is_empty():
			_start_tutorial("emp_arm")
	elif stage == 1 and not Save.tutorial_done("intro") and attempt_kills >= 2 and charge >= Balance.temp_cost(0, "damage"):
		_start_tutorial("intro_upgrade")

	var low_hp: bool = reactor.max_hp > 0.0 and (reactor.hp / reactor.max_hp) <= 0.35
	if low_hp or (boss != null and is_instance_valid(boss)) or wave >= 10:
		arena_frame.queue_redraw()

	_hud_timer += delta
	if _hud_timer >= 0.1:
		_hud_timer = 0.0
		hud.sync()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if paused or not running:
		return
	if emp_armed and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var p := get_global_mouse_position()
			if arena.has_point(p):
				_detonate_emp(p)
				get_viewport().set_input_as_handled()


# ===========================================================================
# Arena / stats
# ===========================================================================
func _recalc_arena() -> void:
	var vs := get_viewport_rect().size
	if hud != null and is_instance_valid(hud):
		hud._layout()
		_last_top = hud.content_top()
		_last_bottom = hud.content_bottom()
	var top := _last_top if _last_top > 0.0 else Balance.ARENA_TOP
	var bottom := _last_bottom if _last_bottom > 0.0 else Balance.ARENA_BOTTOM
	var inset := 12.0 if UITheme.is_compact(vs) else Balance.ARENA_INSET
	var min_w := 320.0 if vs.x < 120.0 else 220.0
	var min_h := 260.0 if vs.y < 120.0 else 96.0
	var avail_w := maxf(min_w, vs.x - inset * 2.0)
	var h := maxf(min_h, vs.y - top - bottom)
	# Keep a focused, near-square playfield on very wide viewports.
	var w := minf(avail_w, h * 1.75)
	arena = Rect2(
		inset + (avail_w - w) * 0.5,
		top,
		w,
		h
	)
	if arena_mask != null:
		arena_mask.position = arena.position
		arena_mask.size = arena.size
	if playfield != null:
		playfield.position = -arena.position
	reactor.position = arena.get_center()
	var old_ws := world_scale
	var ref_side := minf(w, h)
	if w > 0.0 and h > w * 1.05:
		ref_side = sqrt(w * h)
	world_scale = Stats.world_scale_for_ref(ref_side)
	reactor.world_scale = world_scale
	reactor.radius = Balance.REACTOR_RADIUS * world_scale
	bullets.arena = arena
	bullets.world_scale = world_scale
	fx.world_scale = world_scale
	if not is_equal_approx(old_ws, world_scale) and old_ws > 0.0:
		var ratio := world_scale / old_ws
		for e in enemies:
			if is_instance_valid(e) and not e.dead:
				e.position = reactor.position + (e.position - reactor.position) * ratio
				e.sync_scale(world_scale)
	else:
		for e in enemies:
			if is_instance_valid(e) and not e.dead:
				e.sync_scale(world_scale)
	if cam != null and not intro_playing:
		cam.position = vs * 0.5
		cam.zoom = Vector2.ONE
	apply_stats()
	queue_redraw()
	if arena_fill != null:
		arena_fill.queue_redraw()
	if arena_frame != null:
		arena_frame.queue_redraw()


func _check_arena_bounds() -> void:
	var top: float = hud.content_top()
	var bottom: float = hud.content_bottom()
	if absf(top - _last_top) > 1.0 or absf(bottom - _last_bottom) > 1.0:
		_last_top = top
		_last_bottom = bottom
		_recalc_arena()


func turret_damage() -> float:
	return Stats.damage(Save.perm_level("damage"), Save.card_level("barrel"), int(temp["damage"]))


func turret_interval() -> float:
	return Stats.interval(Save.perm_level("rate"), Save.card_level("capacitor"), int(temp["rate"]))


func range_frac() -> float:
	return Stats.range_frac(Save.perm_level("range"), Save.card_level("lens"), int(temp["range"]))


func turret_range_px() -> float:
	var w := arena.size.x
	var h := arena.size.y
	var ref := minf(w, h)
	# Portrait playfields are narrow but tall: a short-side reference would make
	# the turret much weaker than on desktop, so compensate with the geometric mean.
	if w > 0.0 and h > w * 1.05:
		ref = sqrt(w * h)
	return range_frac() * ref


func reactor_max_hp() -> float:
	return Stats.max_hp(Save.perm_level("hp"), int(temp.get("hp", 0)))


func reactor_regen() -> float:
	return Stats.regen(Save.perm_level("regen") + int(temp.get("regen", 0)))


func turret_crit_chance() -> float:
	return Stats.crit_chance(Save.perm_level("crit"), int(temp.get("crit", 0)))


func defense_abs() -> float:
	return Stats.defense_abs(Save.perm_level("defense"), int(temp.get("defense", 0)))


func defense_pct() -> float:
	return Stats.defense_pct(Save.perm_level("defense"), int(temp.get("defense", 0)))


func thorns_frac() -> float:
	return Stats.thorns_frac(Save.perm_level("thorns"), int(temp.get("thorns", 0)))


func cash_mult() -> float:
	return Stats.cash_mult(Save.perm_level("charge"), int(temp.get("cash_bonus", 0)))


func coins_mult() -> float:
	return Stats.coins_mult(Save.perm_level("coins"))


func free_upgrade_chance() -> float:
	return Stats.free_upgrade_chance(int(temp.get("free_up", 0)))


func _apply_regen(dt: float) -> void:
	if reactor == null or reactor.hp <= 0.0 or reactor.regen <= 0.0:
		return
	# Regeneration is continuous for the whole run — waves included.
	reactor.hp = minf(reactor.max_hp, reactor.hp + reactor.regen * dt)


func starting_charge() -> int:
	return Stats.start_charge(Save.perm_level("charge"))


func apply_stats() -> void:
	if reactor == null:
		return
	var old_max: float = reactor.max_hp
	var new_max := reactor_max_hp()
	if new_max > old_max and running:
		reactor.hp = minf(new_max, reactor.hp + (new_max - old_max))
	reactor.max_hp = new_max
	reactor.hp = minf(reactor.hp, new_max)
	reactor.damage = turret_damage()
	reactor.interval = turret_interval()
	reactor.range_px = turret_range_px()
	reactor.crit_chance = turret_crit_chance()
	reactor.regen = reactor_regen()
	if hud != null:
		hud.sync()
	queue_redraw()


# ===========================================================================
# Stage / wave flow
# ===========================================================================
func start_endless() -> void:
	for k in ["defense", "thorns_regen", "emp", "hit_charge", "utility", "crit"]:
		Save.unlock(k)
	start_stage(4, false, true)


func start_stage(s: int, carry := false, endless := false) -> void:
	stage = clampi(s, 1, 4)
	endless_mode = endless
	wave = 0
	if not carry:
		endless_wave = 0
		_run_start_best = maxi(Save.total_score(), int(Save.data.get("endless_best_score", 0)))
		_near_miss_msg = ""
		Save.data["total_runs"] = int(Save.data.get("total_runs", 0)) + 1
	# Cards are earned inside a run and are wiped when a fresh run begins.
	if not carry and (stage == 1 or endless):
		Save.reset_cards()
	_reset_stage(not carry)
	running = true
	paused = false
	OS.low_processor_usage_mode = false
	wave_delay = Balance.wave_delay(4 if endless else stage)
	if endless_mode:
		hud.banner("حالت بی‌نهایت — نبرد بی‌پایان", UITheme.CYAN, 34)
		hud.banner_sub("موج ۱ — بدون محدودیت")
	else:
		hud.banner("مرحله %s — %s" % [UITheme.fa(stage), Balance.STAGE_NAMES[stage - 1]], UITheme.YELLOW, 38)
		var daily := 0 if (carry or DisplayServer.get_name() == "headless") else Save.claim_daily_bonus()
		hud.banner_sub(("پاداش حضور روزانه: +%s اعتبار" % UITheme.fa(daily)) if daily > 0 else "موج ۱ از ۱۰")
	hud.sync()


## `fresh` = a brand new run: temporary upgrades, charge and attempt totals reset.
## A boss transition calls this with fresh = false so the run keeps everything.
func _reset_stage(fresh := true) -> void:
	if fresh:
		charge = starting_charge()
		temp = {
			"damage": 0, "rate": 0, "range": 0, "crit": 0,
			"hp": 0, "defense": 0, "thorns": 0, "regen": 0,
			"cash_bonus": 0, "free_up": 0,
		}
		attempt_kills = 0
		attempt_waves = 0
		attempt_bosses = 0
		scrap_earned = 0
	stage_kills = 0
	stage_waves = 0
	stage_bosses = 0
	stage_cleared = false
	emp_cd = 0.0
	emp_armed = false
	emp_ready = Save.is_unlocked("emp")
	tutorial_pause = false
	tutorial_step = ""
	if hud != null and hud.tutorial_overlay != null:
		hud.tutorial_overlay.visible = false
	destroying = false
	_destroy_started = false
	_shake = 0.0
	position = Vector2.ZERO
	boss = null
	if reactor != null:
		reactor.reset_destruction()
	for e in enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	spawn_queue.clear()
	spawn_timer = 0.0
	boss_pending = ""
	wave_active = false
	bullets.clear_all()
	fx.clear_all()
	reactor.max_hp = reactor_max_hp()
	reactor.hp = reactor.max_hp
	apply_stats()
	if hud != null:
		hud.set_boss(null)
		hud.sync()


func begin_wave() -> void:
	if endless_mode:
		endless_wave += 1
		wave = endless_wave
		var eplan := Balance.endless_wave_plan(endless_wave)
		spawn_queue.clear()
		for g in eplan["groups"]:
			for i in int(g[1]):
				spawn_queue.append(str(g[0]))
		boss_pending = ""
		spawn_timer = 0.18
		wave_active = true
		hud.banner("حالت بی‌نهایت · موج %s" % UITheme.fa(endless_wave), UITheme.CYAN, 28)
		hud.sync()
		return
	wave += 1
	_check_wave_unlocks()
	var plan := Balance.wave_plan(stage, wave)
	spawn_queue.clear()
	for g in plan["groups"]:
		for i in int(g[1]):
			spawn_queue.append(str(g[0]))
	boss_pending = str(plan["boss"])
	spawn_timer = 0.2
	wave_active = true
	if _emp_swarm_pending:
		_emp_swarm_pending = false
		_spawn_emp_swarm()
	if boss_pending != "":
		hud.banner("موج پایانی — رئیس مرحله", UITheme.RED, 32)
	else:
		hud.banner("موج %s از ۱۰" % UITheme.fa(wave), UITheme.TEXT, 28)
	hud.sync()


func _check_wave_unlocks() -> void:
	if (stage >= 2 or wave >= 4) and Save.unlock("defense"):
		hud.banner("بخش دفاع باز شد!", UITheme.HP, 28)
		if hud.upgrade_panel != null:
			hud.upgrade_panel.sync()
		if not Save.tutorial_done("defense") and tutorial_step == "":
			_start_tutorial("defense_tab")
	if (stage >= 2 or wave >= 7) and Save.unlock("thorns_regen"):
		hud.banner("تیغ دفاعی و ترمیم خودکار باز شد!", UITheme.REGEN, 26)
		if hud.upgrade_panel != null:
			hud.upgrade_panel.sync()
		if not Save.tutorial_done("thorns_regen") and tutorial_step == "":
			_start_tutorial("thorns_regen")
	if stage >= 2 and wave >= 2:
		Save.unlock("utility")
		Save.unlock("hit_charge")
		if hud.upgrade_panel != null:
			hud.upgrade_panel.sync()
		if not Save.tutorial_done("utility") and tutorial_step == "":
			hud.banner("اقتصاد و شارژ ضربه‌ای باز شد!", UITheme.YELLOW, 26)
			_start_tutorial("hit_charge_info")
	if stage >= 2 and wave >= 3 and Save.unlock("crit"):
		hud.banner("ضربهٔ مرگبار باز شد!", UITheme.YELLOW, 28)
		if hud.upgrade_panel != null:
			hud.upgrade_panel.sync()
		if not Save.tutorial_done("crit") and tutorial_step == "":
			_start_tutorial("crit_stat")


func _spawn_emp_swarm() -> void:
	# Concentrated wave cluster so the player sees the power of the newly unlocked Bomb
	var ang := -PI * 0.25
	var center_edge: Vector2 = (reactor.position as Vector2) + Vector2(cos(ang), sin(ang)) * (minf(arena.size.x, arena.size.y) * 0.42)
	var ws := world_scale
	for i in 7:
		var spec := Balance.enemy_spec("red" if i % 2 == 0 else "yellow", stage, wave)
		var e := Enemy.new()
		e.setup(spec, self)
		var spread := Vector2(randf_range(-24.0 * ws, 24.0 * ws), randf_range(-24.0 * ws, 24.0 * ws))
		e.position = Vector2(
			clampf(center_edge.x + spread.x, arena.position.x + 18.0 * ws, arena.end.x - 18.0 * ws),
			clampf(center_edge.y + spread.y, arena.position.y + 18.0 * ws, arena.end.y - 18.0 * ws)
		)
		enemy_layer.add_child(e)
		enemies.append(e)
	_emp_swarm_wait = 1.5


func _update_waves(dt: float) -> void:
	if wave_delay > 0.0:
		wave_delay -= dt
		if wave_delay <= 0.0:
			begin_wave()
		return
	if not spawn_queue.is_empty():
		spawn_timer -= dt
		if spawn_timer <= 0.0:
			_spawn(str(spawn_queue.pop_front()))
			spawn_timer = Balance.spawn_interval(stage, wave)
		return
	if boss_pending != "" and enemies.is_empty():
		_spawn(boss_pending)
		boss_pending = ""
		return
	if wave_active and enemies.is_empty():
		_finish_wave()


func _finish_wave() -> void:
	wave_active = false
	attempt_waves += 1
	stage_waves += 1
	var eff_stage := 4 if endless_mode else stage
	var interest := Balance.wave_interest(charge, eff_stage)
	charge += Balance.wave_charge(wave, eff_stage) + interest
	var base_sc := (Balance.wave_scrap(4) + int(endless_wave / 4)) if endless_mode else Balance.wave_scrap(stage)
	var sc := maxi(1, int(round(float(base_sc) * coins_mult())))
	Save.add_scrap(sc)
	scrap_earned += sc
	if endless_mode:
		Save.record_endless(endless_wave, attempt_score())
	Save.save_game()
	Snd.play("wave")
	var free_msg := _roll_free_upgrade()
	if not endless_mode and wave >= 10:
		_stage_cleared()
	else:
		if not endless_mode and wave == 9:
			hud.banner("موج ۹ کامل شد — رئیس در راه است!", UITheme.RED, 28)
			Snd.play("boss", 0.0)
		else:
			var wlabel := "موج بی‌نهایت %s کامل شد" % UITheme.fa(endless_wave) if endless_mode else "موج %s کامل شد" % UITheme.fa(wave)
			hud.banner(wlabel, UITheme.CYAN, 26)
		var subs: PackedStringArray = PackedStringArray()
		if interest > 0:
			subs.append("بهره +%s" % UITheme.fa(interest))
		if free_msg != "":
			subs.append(free_msg)
		if not subs.is_empty():
			hud.banner_sub(" • ".join(subs))
		hud.sync()
		wave_delay = Balance.wave_delay(eff_stage) * 0.8


func _roll_free_upgrade() -> String:
	var chance := free_upgrade_chance()
	if chance <= 0.0 or randf() >= chance:
		return ""
	var pool: Array = []
	for k in temp.keys():
		if int(temp[k]) >= Balance.TEMP_MAX:
			continue
		if (k == "hp" or k == "defense") and not Save.is_unlocked("defense"):
			continue
		if (k == "thorns" or k == "regen") and not Save.is_unlocked("thorns_regen"):
			continue
		if (k == "cash_bonus" or k == "free_up") and not Save.is_unlocked("utility"):
			continue
		if k == "crit" and not Save.is_unlocked("crit"):
			continue
		pool.append(k)
	if pool.is_empty():
		return ""
	var picked := str(pool[randi() % pool.size()])
	temp[picked] = int(temp[picked]) + 1
	apply_stats()
	if hud != null and hud.upgrade_panel != null:
		hud.upgrade_panel.flash(picked)
	return "ارتقای خودکار رایگان!"


func _stage_cleared() -> void:
	stage_cleared = true
	if stage == 1:
		Save.unlock("emp")
		Save.unlock("hit_charge")
		Save.unlock("utility")
		emp_ready = true
		if not Save.tutorial_done("emp"):
			_emp_swarm_pending = true
	Save.record_stage(stage, stage_score())
	var clear_scrap := Balance.stage_clear_scrap(stage)
	Save.add_scrap(clear_scrap)
	scrap_earned += clear_scrap
	Save.save_game()
	Board.submit_if_better(Save.total_score())
	running = false
	paused = false
	emp_armed = false
	hud.set_boss(null)
	hud.banner("مرحله %s کامل شد" % UITheme.fa(stage), UITheme.CYAN, 32)
	Snd.play("checkpoint")
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return
	# The first boss teaches the card system with a single pick; every later
	# boss grants two, so the reward curve keeps pace with the difficulty.
	hud.show_cards(1 if stage == 1 else 2, _after_boss_card)


## Boss reward picked: keep the same run (temporary upgrades included) and move on.
func _after_boss_card() -> void:
	if stage >= 4:
		_victory()
	else:
		start_stage(stage + 1, true)


func stage_score() -> int:
	var s := 10 * stage_kills + 50 * stage_waves + 200 * stage_bosses
	if stage_cleared:
		s += 500
	return s


func attempt_score() -> int:
	return 10 * attempt_kills + 50 * attempt_waves + 200 * attempt_bosses + 500 * maxi(0, stage - 1)


func _start_destruction() -> void:
	if _destroy_started:
		return
	_destroy_started = true
	destroying = true
	running = false
	paused = false
	emp_armed = false
	reactor.hp = 0.0
	var was_first_defeat := not Save.is_first_run_done()
	Save.mark_first_run_done()
	if endless_mode:
		Save.record_endless(endless_wave, attempt_score())
	else:
		Save.record_stage(stage, stage_score())
	Save.save_game()
	var submitted_score := maxi(Save.total_score(), attempt_score())
	var is_new_record := (not was_first_defeat) and (submitted_score > _run_start_best)
	_near_miss_msg = ""
	if not endless_mode and stage == 1 and wave >= 8 and wave < 10:
		_near_miss_msg = "خیلی نزدیک بود! فقط %s موج تا رئیس اول فاصله داشتی." % UITheme.fa(10 - wave)
	elif boss != null and is_instance_valid(boss) and boss.max_hp > 0.0 and (boss.hp / boss.max_hp) <= 0.25:
		_near_miss_msg = "چقدر نزدیک! تنها %s درصد از جان رئیس مرحله باقی مانده بود!" % UITheme.fa(ceili((boss.hp / boss.max_hp) * 100.0))
	Board.submit_if_better(submitted_score)

	Snd.play("reactor_die", 0.02)
	reactor.begin_destruction()
	fx.burst(reactor.position, UITheme.YELLOW, 34, 7.5, "shard")
	fx.burst(reactor.position, Color(1.0, 0.97, 0.8), 16, 5.0, "circle")
	fx.ring(reactor.position, UITheme.YELLOW, reactor.radius, reactor.radius * 6.0, 0.85, 6.0)
	fx.ring(reactor.position, UITheme.RED, reactor.radius * 0.6, reactor.radius * 4.0, 0.65, 3.0)
	hud.screen_flash(UITheme.YELLOW, 0.55, 0.9)
	_shake = 0.45
	hud.sync()

	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	fx.ring(reactor.position, Color(1.0, 1.0, 1.0, 0.95), reactor.radius, reactor.radius * 8.0, 0.9, 3.0)
	fx.burst(reactor.position, Color("#ff8a5c"), 26, 6.0, "shard")
	hud.screen_flash(Color("#ff5a5f"), 0.35, 0.7)

	await get_tree().create_timer(1.3).timeout
	if not is_inside_tree():
		return
	position = Vector2.ZERO
	_shake = 0.0
	destroying = false
	OS.low_processor_usage_mode = true
	var go_opts := {
		"first_defeat": was_first_defeat,
		"near_miss": _near_miss_msg,
		"new_record": is_new_record,
	}
	if not Save.is_name_confirmed():
		Dialogs.name_registration(
			hud.overlays,
			func():
				Board.submit_if_better(submitted_score, true)
				hud.show_game_over(go_opts),
			"ثبت نام در جدول امتیازات",
			"نخستین نبردت تموم شد! اسمت رو بنویس تا امتیازت در جدول رتبه‌بندی ثبت بشه.",
			"ثبت نام و ادامه"
		)
	else:
		hud.show_game_over(go_opts)


func _victory() -> void:
	running = false
	OS.low_processor_usage_mode = true
	Save.mark_first_run_done()
	Save.unlock_endless()
	Save.record_stage(4, stage_score())
	Save.save_game()
	Board.submit_if_better(Save.total_score())
	Snd.play("checkpoint")
	hud.show_victory(_enter_endless_from_victory)


func _enter_endless_from_victory() -> void:
	hud.show_cards(2, func(): start_stage(4, true, true))


func restart_run() -> void:
	Save.record_stage(stage, stage_score())
	Save.save_game()
	Save.reset_cards()
	start_stage(1)


func abandon() -> void:
	Save.mark_first_run_done()
	Save.record_stage(stage, stage_score())
	Save.save_game()
	Save.reset_cards()
	Board.submit_if_better(Save.total_score())
	exit_to_menu.emit()


# ===========================================================================
# Enemies
# ===========================================================================
func _spawn(id: String) -> void:
	var spec := Balance.endless_enemy_spec(id, endless_wave) if endless_mode else Balance.enemy_spec(id, stage, wave)
	var e := Enemy.new()
	e.setup(spec, self)
	e.position = _spawn_point()
	enemy_layer.add_child(e)
	enemies.append(e)
	fx.ring(e.position, e.color, 6.0, e.radius * 1.7, 0.3, 2.0)
	if e.is_boss:
		boss = e
		hud.set_boss(e)
		hud.banner("رئیس مرحله!", e.color, 42)
		Snd.play("boss")


func _spawn_point() -> Vector2:
	var inset := 30.0 * world_scale
	inset = minf(inset, minf(arena.size.x, arena.size.y) * 0.25)
	match randi() % 4:
		0:
			return Vector2(randf_range(arena.position.x + inset, arena.end.x - inset), arena.position.y + inset)
		1:
			return Vector2(arena.end.x - inset, randf_range(arena.position.y + inset, arena.end.y - inset))
		2:
			return Vector2(randf_range(arena.position.x + inset, arena.end.x - inset), arena.end.y - inset)
	return Vector2(arena.position.x + inset, randf_range(arena.position.y + inset, arena.end.y - inset))


func award_hit_charge(hit_pos: Vector2) -> void:
	if not Save.is_unlocked("hit_charge") or not running or destroying:
		return
	charge += 1
	if fx != null:
		fx.burst(hit_pos, UITheme.CHARGE, 2, 1.8, "circle")


func on_enemy_died(e: Enemy) -> void:
	enemies.erase(e)
	charge += maxi(1, int(round(float(e.reward) * cash_mult())))
	if e.scrap_value > 0:
		var sc_drop := maxi(1, int(round(float(e.scrap_value) * coins_mult())))
		Save.add_scrap(sc_drop)
		scrap_earned += sc_drop
	attempt_kills += 1
	stage_kills += 1
	_streak_kills += 1
	_streak_t = 1.2
	if _streak_kills >= 4 and _streak_kills % 4 == 0 and fx != null:
		fx.pop_text(e.position, "زنجیره ×%s!" % UITheme.fa(_streak_kills), UITheme.CYAN, 14)
	var leech_lvl := Save.card_level("leech")
	if leech_lvl > 0 and reactor != null and reactor.hp > 0.0 and leech_lvl < Balance.CARD_LEECH_FRAC.size():
		var mult: float = 1.0 if (e.is_boss or e.id in ["blue", "pentagon"]) else 0.28
		var heal: float = float(reactor.max_hp) * float(Balance.CARD_LEECH_FRAC[leech_lvl]) * mult
		if heal > 0.05:
			reactor.hp = minf(reactor.max_hp, reactor.hp + heal)
			if fx != null:
				fx.ring(reactor.position, Color("#3fe07d"), reactor.radius * 0.85, reactor.radius * 1.45, 0.25, 2.0)
	_death_fx(e)
	Snd.play("death", 0.05)
	if e.is_boss:
		attempt_bosses += 1
		stage_bosses += 1
		var sc := maxi(1, int(round(float(Balance.boss_scrap(stage)) * coins_mult())))
		Save.add_scrap(sc)
		scrap_earned += sc
		Save.save_game()
		Snd.play("boss_die")
		boss = null
		hud.set_boss(null)
		hud.banner("رئیس شکست خورد", UITheme.CYAN, 38)
	hud.sync()


func _death_fx(e: Enemy) -> void:
	if e.is_boss:
		fx.burst(e.position, e.color, 34, 7.2, "shard")
		fx.burst(e.position, Color(1.0, 1.0, 1.0, 0.9), 14, 4.6, "circle")
		fx.ring(e.position, e.color, e.radius, e.radius * 3.6, 0.7, 5.0)
		fx.ring(e.position, Color(1.0, 1.0, 1.0, 0.9), e.radius * 0.4, e.radius * 2.4, 0.4, 2.5)
		return
	match e.shape:
		"circle":
			fx.burst(e.position, e.color, 12, 4.6, "circle")
			fx.ring(e.position, e.color, e.radius * 0.5, e.radius * 2.4, 0.34, 2.4)
		"triangle":
			fx.burst(e.position, e.color, 12, 4.4, "tri")
			fx.ring(e.position, e.color, e.radius * 0.4, e.radius * 1.7, 0.26, 1.6)
		"pentagon":
			fx.burst(e.position, e.color, 14, 4.8, "shard")
			fx.ring(e.position, Color(e.color, 0.8), e.radius * 0.6, e.radius * 2.2, 0.32, 2.4)
		_:
			fx.burst(e.position, e.color, 11, 4.4, "square")
			fx.ring(e.position, e.color, e.radius * 0.5, e.radius * 1.7, 0.22, 1.5)


func damage_reactor(amount: float, attacker: Enemy = null) -> void:
	if destroying or not running or reactor.hp <= 0.0:
		return
	var after_pct := amount * (1.0 - defense_pct())
	var mitigated := maxf(0.0, after_pct - defense_abs())
	if thorns_frac() > 0.0 and attacker != null and is_instance_valid(attacker) and not attacker.dead:
		var t_scale := 0.5 if attacker.is_boss else 1.0
		var reflect := maxf(amount, attacker.max_hp * 0.4) * thorns_frac() * t_scale
		attacker.take_damage(reflect)
		fx.ring(attacker.position, UITheme.CYAN, attacker.radius * 0.6, attacker.radius * 1.4, 0.20, 1.5)
	if mitigated <= 0.05:
		fx.ring(reactor.position, UITheme.CYAN, reactor.radius * 0.9, reactor.radius * 1.4, 0.22, 1.8)
		return
	reactor.hp = maxf(0.0, reactor.hp - mitigated)
	reactor.flash = 1.0
	fx.ring(reactor.position, Color("#ff5a5f"), reactor.radius, reactor.radius * 1.9, 0.3, 3.0)
	fx.burst(reactor.position, Color("#ff7a6a"), 8, 3.4, "shard")
	if reactor.hp <= 0.0:
		_start_destruction()
	if hud != null:
		hud.sync()


# ===========================================================================
# Player actions
# ===========================================================================
func buy_temp(stat: String) -> bool:
	if destroying:
		return false
	var lvl := int(temp.get(stat, 0))
	if lvl >= Balance.TEMP_MAX:
		return false
	var cost := Balance.temp_cost(lvl, stat)
	if charge < cost:
		Snd.play("deny")
		return false
	charge -= cost
	temp[stat] = lvl + 1
	apply_stats()
	Snd.play("buy", 0.03)
	fx.ring(reactor.position, UITheme.CYAN, reactor.radius * 1.1, reactor.radius * 2.4, 0.35, 2.5)
	fx.burst(reactor.position, UITheme.CYAN, 7, 3.2, "shard")
	if tutorial_step == "intro_upgrade" and stat == "damage":
		_start_tutorial("intro_rate")
	return true


func toggle_speed() -> void:
	if not bool(Save.data["speed_unlocked"]):
		Snd.play("deny")
		hud.banner("سرعت دوبرابر را از منوی اصلی بخرید", UITheme.MUTED, 17)
		return
	speed_mult = 2.0 if speed_mult < 1.5 else 1.0
	Save.data["settings"]["speed"] = speed_mult
	Save.save_game()
	Snd.play("click")
	hud.sync()


func arm_emp() -> void:
	if destroying or not emp_ready or emp_cd > 0.0 or not running or paused:
		Snd.play("deny")
		return
	emp_armed = not emp_armed
	Snd.play("click")
	hud.sync()
	if tutorial_step == "emp_arm" and emp_armed:
		_start_tutorial("emp_drop")


func _detonate_emp(p: Vector2) -> void:
	emp_armed = false
	emp_cd = Balance.EMP_COOLDOWN
	var radius := Balance.EMP_RADIUS_FRAC * minf(arena.size.x, arena.size.y)
	var dmg := turret_damage() * Balance.EMP_DAMAGE_MULT
	for e in enemies.duplicate():
		if is_instance_valid(e) and not e.dead and e.position.distance_to(p) <= radius + e.radius:
			e.take_damage(dmg)
	fx.ring(p, UITheme.CYAN, 12.0, radius, 0.55, 5.0)
	fx.ring(p, Color(1.0, 1.0, 1.0, 0.9), 4.0, radius * 0.72, 0.32, 2.0)
	fx.burst(p, UITheme.CYAN, 18, 4.0, "shard")
	Snd.play("emp")
	if tutorial_step == "emp_drop":
		Save.mark_tutorial("emp")
		_end_tutorial()
	hud.sync()


func _enemy_cluster_rect() -> Rect2:
	if enemies.is_empty():
		return arena.grow(-40.0)
	var sum := Vector2.ZERO
	var count := 0
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			sum += e.position
			count += 1
	if count == 0:
		return arena.grow(-40.0)
	var center := sum / float(count)
	return Rect2(center - Vector2(68.0, 68.0), Vector2(136.0, 136.0))


func _start_tutorial(step: String) -> void:
	if hud == null or hud.tutorial_overlay == null:
		return
	tutorial_step = step
	tutorial_pause = true
	hud.sync()
	match step:
		"intro_upgrade":
			hud.upgrade_panel.select_tab("attack", false)
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("damage")
			hud.tutorial_overlay.show_step(
				getter.call(), "شروع نبرد · قدم ۱ از ۷",
				"سلام فرمانده! هسته خودکار شلیک می‌کنه. برای اینکه قدرت گلوله‌هات بیشتر بشه، روی «آسیب شلیک» بزن!",
				false, "ادامه", Callable(), getter
			)
		"intro_rate":
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("rate")
			var next_cb := func() -> void: _start_tutorial("intro_range")
			hud.tutorial_overlay.show_step(
				getter.call(), "سرعت شلیک · قدم ۲ از ۷",
				"عالی شد! کنارش «سرعت شلیک» قرار داره؛ هر چی بالاتر ببری، هسته تندتر شلیک می‌کنه و توی شلوغی‌ها راحت‌تر از پس دشمن‌ها برمیای.",
				true, "بعدی", next_cb, getter
			)
		"intro_range":
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("range")
			var next_cb := func() -> void: _start_tutorial("intro_hud_hp")
			hud.tutorial_overlay.show_step(
				getter.call(), "برد شلیک · قدم ۳ از ۷",
				"اینم «برد شلیک»! این دایرهٔ خط‌چین دور هسته رو بزرگ‌تر می‌کنه تا دشمن‌ها رو از فاصلهٔ دورتری هدف بگیری.",
				true, "بعدی", next_cb, getter
			)
		"intro_hud_hp":
			var getter := func() -> Rect2: return hud.hp_panel.get_global_rect()
			var next_cb := func() -> void: _start_tutorial("intro_hud_charge")
			hud.tutorial_overlay.show_step(
				getter.call(), "نوار سلامت · قدم ۴ از ۷",
				"این نوار پایین «سلامت هسته» هست. دشمن‌هایی که بهت برسن یا تیر بزنن ازش کم می‌کنن و اگه صفر بشه نبرد تمومه! جلوتر بخش دفاع برای تقویتش باز می‌شه.",
				true, "بعدی", next_cb, getter
			)
		"intro_hud_charge":
			var getter := func() -> Rect2: return hud.charge_pill.get_global_rect()
			var next_cb := func() -> void: _start_tutorial("intro_hud_scrap")
			hud.tutorial_overlay.show_step(
				getter.call(), "شارژ نبرد · قدم ۵ از ۷",
				"این عدد آبی بالا «شارژ» همین نبرده؛ از نابودی دشمن‌ها و پایان موج‌ها به دست میاد و همین پایین فقط برای ارتقاهای همین دست خرج می‌شه.",
				true, "بعدی", next_cb, getter
			)
		"intro_hud_scrap":
			var getter := func() -> Rect2: return hud.scrap_pill.get_global_rect()
			var next_cb := func() -> void: _start_tutorial("intro_hud_wave")
			hud.tutorial_overlay.show_step(
				getter.call(), "اعتبار دائمی · قدم ۶ از ۷",
				"این سکهٔ طلایی «اعتبار دائمی هسته» هست! با زدن دشمن‌های ویژه و تموم کردن موج‌ها جمع می‌شه و حتی بعد از باخت هم برات می‌مونه تا توی منوی اصلی ارتقای دائمی بخری.",
				true, "بعدی", next_cb, getter
			)
		"intro_hud_wave":
			var getter := func() -> Rect2: return hud.wave_block.get_global_rect()
			var done_cb := func() -> void:
				Save.mark_tutorial("intro")
				_end_tutorial()
			hud.tutorial_overlay.show_step(
				getter.call(), "نوار موج‌ها · قدم ۷ از ۷",
				"این نوار بالا وضعیت «موج‌ها» رو نشون می‌ده. با شکست دادن هر موج پرتر می‌شه و توی موج دهم رئیس مرحله وارد می‌شه. بزن بریم!",
				true, "شروع نبرد", done_cb, getter
			)
		"defense_tab":
			var getter := func() -> Rect2: return hud.upgrade_panel.tab_rect("defense")
			hud.tutorial_overlay.show_step(
				getter.call(), "بخش «دفاع» باز شد!",
				"ایول فرمانده! تا موج ۴ دووم آوردی و تب «دفاع» آزاد شد. روش کلیک کن تا ابزارهای دفاعی رو بهت نشون بدم.",
				false, "ادامه", Callable(), getter
			)
		"defense_hp":
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("hp")
			var next_cb := func() -> void: _start_tutorial("defense_armor")
			hud.tutorial_overlay.show_step(
				getter.call(), "جان هسته",
				"اولین گزینه «جان هسته» هست! با ارتقاش سقف سلامت محفظه بالا می‌ره و همون لحظه یکم هم جونت پر می‌شه تا دیرتر آسیب ببینی.",
				true, "بعدی", next_cb, getter
			)
		"defense_armor":
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("defense")
			var done_cb := func() -> void:
				Save.mark_tutorial("defense")
				_end_tutorial()
			hud.tutorial_overlay.show_step(
				getter.call(), "زره حفاظتی",
				"اینم «زره حفاظتی» هست که بخشی از آسیب هر ضربهٔ دشمن رو دفع می‌کنه تا نوار جانت سریع خالی نشه.",
				true, "فهمیدم", done_cb, getter
			)
		"thorns_regen":
			hud.upgrade_panel.select_tab("defense", false)
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("thorns")
			var next_cb := func() -> void: _start_tutorial("regen_stat")
			hud.tutorial_overlay.show_step(
				getter.call(), "تیغ دفاعی باز شد!",
				"موج‌ها دارن سرسخت‌تر می‌شن و دوتا قابلیت تازه توی تب دفاع باز شد. اولیش «تیغ دفاعی» هست: هر دشمنی بهت ضربه بزنه بخشی از همون آسیب به خودش برمی‌گرده!",
				true, "بعدی", next_cb, getter
			)
		"regen_stat":
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("regen")
			var done_cb := func() -> void:
				Save.mark_tutorial("thorns_regen")
				_end_tutorial()
			hud.tutorial_overlay.show_step(
				getter.call(), "ترمیم خودکار باز شد!",
				"دومیش «ترمیم خودکار» هست؛ در طول نبرد ذره‌ذره سلامت هسته رو بازیابی می‌کنه تا بین برخوردها نفسی تازه کنی.",
				true, "فهمیدم", done_cb, getter
			)
		"hit_charge_info":
			var getter := func() -> Rect2: return hud.charge_pill.get_global_rect()
			var next_cb := func() -> void: _start_tutorial("utility_tab")
			hud.tutorial_overlay.show_step(
				getter.call(), "شارژ ضربه‌ای فعال شد!",
				"یه خبر عالی! از اینجا به بعد با هر گلوله‌ای که به دشمن بخوره هم «شارژ نبرد» می‌گیری، حتی قبل از اینکه نابود بشه!",
				true, "بعدی", next_cb, getter
			)
		"utility_tab":
			var getter := func() -> Rect2: return hud.upgrade_panel.tab_rect("utility")
			hud.tutorial_overlay.show_step(
				getter.call(), "بخش «اقتصاد» باز شد!",
				"تب «اقتصاد» هم برات باز شد تا درآمد و سرعت پیشرفتت بیشتر بشه. روش بزن تا زیربخش‌هاش رو ببینیم!",
				false, "ادامه", Callable(), getter
			)
		"utility_cash":
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("cash_bonus")
			var next_cb := func() -> void: _start_tutorial("utility_free")
			hud.tutorial_overlay.show_step(
				getter.call(), "ضریب شارژ",
				"این «ضریب شارژ» هست! پولی که از کشتن دشمن‌ها و پایان موج‌ها می‌گیری رو بیشتر می‌کنه تا سریع‌تر ارتقا بخری.",
				true, "بعدی", next_cb, getter
			)
		"utility_free":
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("free_up")
			var done_cb := func() -> void:
				Save.mark_tutorial("utility")
				_end_tutorial()
			hud.tutorial_overlay.show_step(
				getter.call(), "ارتقای خودکار",
				"اینم «ارتقای خودکار»! پایان هر موج یه شانس می‌ده که یکی از ارتقاهای این نبردت بدون خرج شارژ و کاملاً رایگان بره بالا.",
				true, "فهمیدم", done_cb, getter
			)
		"crit_stat":
			hud.upgrade_panel.select_tab("attack", false)
			var getter := func() -> Rect2: return hud.upgrade_panel.box_rect("crit")
			var done_cb := func() -> void:
				Save.mark_tutorial("crit")
				_end_tutorial()
			hud.tutorial_overlay.show_step(
				getter.call(), "ضربهٔ مرگبار باز شد!",
				"ابزار جدید بخش حمله باز شد: «ضربهٔ مرگبار»! این ارتقا شانس می‌ده گلوله‌هات آسیب دو برابر بزنن و زره‌ها رو راحت‌تر بشکافن.",
				true, "عالیه!", done_cb, getter
			)
		"emp_arm":
			var getter := func() -> Rect2: return hud.emp_btn.get_global_rect()
			hud.tutorial_overlay.show_step(
				getter.call(), "بمب انرژی · قدم ۱ از ۲",
				"دمت گرم، رئیس اول رو زدی و «بمب مغناطیسی» باز شد! الان دکمهٔ بمب رو بزن تا مسلح بشه.",
				false, "ادامه", Callable(), getter
			)
		"emp_drop":
			var getter := func() -> Rect2: return _enemy_cluster_rect()
			hud.tutorial_overlay.show_step(
				getter.call(), "بمب انرژی · قدم ۲ از ۲",
				"حالا وسط تجمع دشمن‌ها کلیک کن تا همه‌شون رو یک‌جا منفجر کنی!",
				false, "ادامه", Callable(), getter
			)


func on_tutorial_tab(tid: String) -> void:
	if tutorial_step == "defense_tab" and tid == "defense":
		_start_tutorial("defense_hp")
	elif tutorial_step == "utility_tab" and tid == "utility":
		_start_tutorial("utility_cash")


func _end_tutorial() -> void:
	tutorial_step = ""
	tutorial_pause = false
	if hud != null and hud.tutorial_overlay != null:
		hud.tutorial_overlay.visible = false
	hud.sync()


func toggle_pause() -> void:
	if not running or destroying or tutorial_pause:
		return
	if paused:
		resume()
	else:
		pause_game()


func pause_game() -> void:
	if paused or destroying:
		return
	paused = true
	emp_armed = false
	OS.low_processor_usage_mode = true
	hud.show_pause()
	hud.sync()


func resume() -> void:
	paused = false
	emp_armed = false
	OS.low_processor_usage_mode = false
	hud.close_overlays()


# ===========================================================================
# Arena backdrop & clipping frame (minimalist dark tactical field, The Tower)
# ===========================================================================
func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color("#060a10"))


func _draw_arena_fill() -> void:
	if arena.size.x <= 0.0:
		return
	arena_fill.draw_rect(arena, Color("#090f1a"))


func _draw_arena_frame() -> void:
	if arena.size.x <= 0.0:
		return
	var low_hp: bool = reactor != null and reactor.max_hp > 0.0 and (reactor.hp / reactor.max_hp) <= 0.35
	var boss_danger: bool = (boss != null and is_instance_valid(boss)) or wave >= 10
	var border_col := Color(0.20, 0.30, 0.45, 0.45)
	var border_w := 1.4
	if low_hp:
		var p := 0.5 + 0.5 * sin(_tension_t * 6.5)
		border_col = Color(1.0, 0.32, 0.35, 0.45 + 0.45 * p)
		border_w = 2.0 + 1.0 * p
	elif boss_danger:
		var p := 0.5 + 0.5 * sin(_tension_t * 3.5)
		border_col = Color(1.0, 0.48, 0.25, 0.40 + 0.25 * p)
		border_w = 1.8

	# Crisp minimalist boundary border sits over the clipped arena_mask edge
	arena_frame.draw_rect(arena, border_col, false, border_w)

	# Precision corner marks
	var accent := Color(1.0, 0.35, 0.35, 0.70) if low_hp else Color(1.0, 0.82, 0.29, 0.55)
	var l := 16.0
	arena_frame.draw_line(arena.position, arena.position + Vector2(l, 0), accent, 1.8)
	arena_frame.draw_line(arena.position, arena.position + Vector2(0, l), accent, 1.8)
	arena_frame.draw_line(Vector2(arena.end.x, arena.position.y), Vector2(arena.end.x - l, arena.position.y), accent, 1.8)
	arena_frame.draw_line(Vector2(arena.end.x, arena.position.y), Vector2(arena.end.x, arena.position.y + l), accent, 1.8)
	arena_frame.draw_line(Vector2(arena.position.x, arena.end.y), Vector2(arena.position.x + l, arena.end.y), accent, 1.8)
	arena_frame.draw_line(Vector2(arena.position.x, arena.end.y), Vector2(arena.position.x, arena.end.y - l), accent, 1.8)
	arena_frame.draw_line(arena.end, arena.end - Vector2(l, 0), accent, 1.8)
	arena_frame.draw_line(arena.end, arena.end - Vector2(0, l), accent, 1.8)
