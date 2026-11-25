extends Node2D
class_name GameScreen
## Runs one attempt: arena, reactor, waves, economy, speed control, EMP.

signal exit_to_menu

var arena := Rect2()
var reactor
var bullets
var fx
var hud
var enemy_layer: Node2D

var stage := 1
var wave := 0
var charge := 0
var temp := {"damage": 0, "rate": 0, "range": 0}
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

var _hud_timer := 0.0
var _last_top := 0.0
var _last_bottom := 0.0


func _ready() -> void:
	reactor = Reactor.new()
	reactor.game = self
	add_child(reactor)

	bullets = BulletLayer.new()
	bullets.game = self
	add_child(bullets)

	enemy_layer = Node2D.new()
	enemy_layer.name = "Enemies"
	add_child(enemy_layer)

	fx = FxLayer.new()
	add_child(fx)

	hud = GameHUD.new()
	hud.game = self
	add_child(hud)

	get_viewport().size_changed.connect(_recalc_arena)
	_recalc_arena()
	start_stage(maxi(1, Save.checkpoint()))


# ===========================================================================
# Simulation
# ===========================================================================
func _process(delta: float) -> void:
	if destroying:
		fx.tick(delta)
		reactor.tick_destruction(delta)
		if _shake > 0.0:
			_shake = maxf(0.0, _shake - delta)
			var amp := 7.0 * (_shake / 0.45)
			position = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
		return
	if hud != null:
		_check_arena_bounds()
	if not running or paused:
		return
	var dt := delta * speed_mult

	emp_cd = maxf(0.0, emp_cd - dt)
	_update_waves(dt)
	for e in enemies.duplicate():
		if is_instance_valid(e):
			e.tick(dt)
	bullets.tick(dt, enemies, reactor.position, reactor.radius)
	reactor.tick(dt, enemies)
	_apply_regen(dt)
	fx.tick(dt)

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
	var top := _last_top if _last_top > 0.0 else Balance.ARENA_TOP
	var bottom := _last_bottom if _last_bottom > 0.0 else Balance.ARENA_BOTTOM
	var avail_w := maxf(360.0, vs.x - Balance.ARENA_INSET * 2.0)
	var h := maxf(260.0, vs.y - top - bottom)
	# Keep a focused, near-square playfield on very wide viewports.
	var w := minf(avail_w, h * 1.75)
	arena = Rect2(
		Balance.ARENA_INSET + (avail_w - w) * 0.5,
		top,
		w,
		h
	)
	reactor.position = arena.get_center()
	reactor.radius = Balance.REACTOR_RADIUS
	bullets.arena = arena
	apply_stats()
	queue_redraw()


func _check_arena_bounds() -> void:
	var top: float = hud.content_top()
	var bottom: float = hud.content_bottom()
	if absf(top - _last_top) > 1.0 or absf(bottom - _last_bottom) > 1.0:
		_last_top = top
		_last_bottom = bottom
		_recalc_arena()


func turret_damage() -> float:
	var d := Balance.BASE_DAMAGE
	d *= 1.0 + Save.perm_level("damage") * Balance.PERM_DAMAGE
	d *= 1.0 + Save.card_level("barrel") * Balance.CARD_BARREL
	d *= 1.0 + int(temp["damage"]) * Balance.TEMP_DAMAGE
	return d


func turret_interval() -> float:
	var i := Balance.BASE_INTERVAL
	i /= 1.0 + Save.perm_level("rate") * Balance.PERM_RATE
	i /= 1.0 + Save.card_level("capacitor") * Balance.CARD_CAPACITOR
	i /= 1.0 + int(temp["rate"]) * Balance.TEMP_RATE
	return maxf(0.12, i)


func range_frac() -> float:
	var f := Balance.RANGE_START_FRAC
	f *= 1.0 + Save.perm_level("range") * Balance.PERM_RANGE
	f *= 1.0 + Save.card_level("lens") * Balance.CARD_LENS
	f *= 1.0 + int(temp["range"]) * Balance.TEMP_RANGE
	return minf(f, Balance.RANGE_MAX_FRAC)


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
	return Balance.BASE_HP + Save.perm_level("hp") * Balance.PERM_HP


func reactor_regen() -> float:
	return Save.perm_level("regen") * Balance.PERM_REGEN


func _apply_regen(dt: float) -> void:
	if reactor == null or reactor.hp <= 0.0 or reactor.regen <= 0.0:
		return
	# Regeneration is a breather between waves, not an in-combat heal.
	if wave_active:
		return
	reactor.hp = minf(reactor.max_hp, reactor.hp + reactor.regen * dt)


func starting_charge() -> int:
	return Balance.START_CHARGE_BASE + int(Save.perm_level("charge") * Balance.PERM_CHARGE)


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
	reactor.regen = reactor_regen()
	if hud != null:
		hud.sync()
	queue_redraw()


# ===========================================================================
# Stage / wave flow
# ===========================================================================
func start_stage(s: int) -> void:
	stage = clampi(s, 1, 4)
	wave = 0
	_reset_stage()
	running = true
	paused = false
	wave_delay = Balance.wave_delay(stage)
	hud.banner("مرحله %s — %s" % [UITheme.fa(stage), Balance.STAGE_NAMES[stage - 1]], UITheme.YELLOW, 38)
	hud.banner_sub("موج ۱ از ۱۰")
	hud.sync()


func _reset_stage() -> void:
	charge = starting_charge()
	temp = {"damage": 0, "rate": 0, "range": 0}
	stage_kills = 0
	stage_waves = 0
	stage_bosses = 0
	stage_cleared = false
	emp_cd = 0.0
	emp_armed = false
	emp_ready = Save.checkpoint() >= 2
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
	wave += 1
	var plan := Balance.wave_plan(stage, wave)
	spawn_queue.clear()
	for g in plan["groups"]:
		for i in int(g[1]):
			spawn_queue.append(str(g[0]))
	boss_pending = str(plan["boss"])
	spawn_timer = 0.2
	wave_active = true
	if boss_pending != "":
		hud.banner("موج پایانی — رئیس مرحله", UITheme.RED, 32)
	else:
		hud.banner("موج %s از ۱۰" % UITheme.fa(wave), UITheme.TEXT, 28)
	hud.sync()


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
	charge += Balance.wave_charge(wave)
	var sc := Balance.wave_scrap(stage)
	Save.add_scrap(sc)
	scrap_earned += sc
	Save.save_game()
	Snd.play("wave")
	if wave >= 10:
		_stage_cleared()
	else:
		hud.banner("موج %s کامل شد" % UITheme.fa(wave), UITheme.CYAN, 26)
		hud.sync()
		wave_delay = Balance.wave_delay(stage) * 0.8


func _stage_cleared() -> void:
	stage_cleared = true
	Save.record_stage(stage, stage_score())
	Save.save_game()
	var new_cp := stage > Save.checkpoint()
	if new_cp:
		Save.data["checkpoint"] = stage
		Save.add_scrap(Balance.CHECKPOINT_SCRAP)
		scrap_earned += Balance.CHECKPOINT_SCRAP
		Save.save_game()
		Snd.play("checkpoint")
	Board.submit_if_better(Save.total_score())
	running = false
	paused = false
	emp_armed = false
	hud.set_boss(null)
	if new_cp:
		hud.banner("نقطه ذخیره %s فعال شد" % UITheme.fa(stage), UITheme.YELLOW, 36)
	else:
		hud.banner("مرحله %s کامل شد" % UITheme.fa(stage), UITheme.CYAN, 32)
	await get_tree().create_timer(0.9).timeout
	if new_cp:
		var cards := 2 if stage >= 3 else 1
		hud.show_cards(cards, _after_checkpoint)
	else:
		_after_checkpoint()


func _after_checkpoint() -> void:
	if stage >= 4:
		_victory()
	else:
		start_stage(stage + 1)


func stage_score() -> int:
	var s := 10 * stage_kills + 50 * stage_waves + 200 * stage_bosses
	if stage_cleared:
		s += 500
	return s


func attempt_score() -> int:
	return 10 * attempt_kills + 50 * attempt_waves + 200 * attempt_bosses + 500 * Save.checkpoint()


func _start_destruction() -> void:
	if _destroy_started:
		return
	_destroy_started = true
	destroying = true
	running = false
	paused = false
	emp_armed = false
	reactor.hp = 0.0
	Save.record_stage(stage, stage_score())
	Save.save_game()
	Board.submit_if_better(Save.total_score())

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
	hud.show_game_over()


func _victory() -> void:
	running = false
	Save.record_stage(4, stage_score())
	Save.save_game()
	Board.submit_if_better(Save.total_score())
	Snd.play("checkpoint")
	hud.show_victory()


func restart_stage() -> void:
	Save.record_stage(stage, stage_score())
	Save.save_game()
	attempt_kills = 0
	attempt_waves = 0
	attempt_bosses = 0
	scrap_earned = 0
	start_stage(maxi(1, Save.checkpoint()))


func abandon() -> void:
	Save.record_stage(stage, stage_score())
	Save.save_game()
	Board.submit_if_better(Save.total_score())
	exit_to_menu.emit()


# ===========================================================================
# Enemies
# ===========================================================================
func _spawn(id: String) -> void:
	var spec := Balance.enemy_spec(id, stage, wave)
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
	var inset := 30.0
	match randi() % 4:
		0:
			return Vector2(randf_range(arena.position.x + inset, arena.end.x - inset), arena.position.y + inset)
		1:
			return Vector2(arena.end.x - inset, randf_range(arena.position.y + inset, arena.end.y - inset))
		2:
			return Vector2(randf_range(arena.position.x + inset, arena.end.x - inset), arena.end.y - inset)
	return Vector2(arena.position.x + inset, randf_range(arena.position.y + inset, arena.end.y - inset))


func on_enemy_died(e: Enemy) -> void:
	enemies.erase(e)
	charge += e.reward
	attempt_kills += 1
	stage_kills += 1
	_death_fx(e)
	Snd.play("death", 0.05)
	if e.is_boss:
		attempt_bosses += 1
		stage_bosses += 1
		var sc := Balance.boss_scrap(stage)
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


func damage_reactor(amount: float) -> void:
	if destroying or not running or reactor.hp <= 0.0:
		return
	reactor.hp = maxf(0.0, reactor.hp - amount)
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
	var cost := Balance.temp_cost(lvl)
	if charge < cost:
		Snd.play("deny")
		return false
	charge -= cost
	temp[stat] = lvl + 1
	apply_stats()
	Snd.play("buy", 0.03)
	fx.ring(reactor.position, UITheme.CYAN, reactor.radius * 1.1, reactor.radius * 2.4, 0.35, 2.5)
	fx.burst(reactor.position, UITheme.CYAN, 7, 3.2, "shard")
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
	hud.sync()


func toggle_pause() -> void:
	if not running or destroying:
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
	hud.show_pause()
	hud.sync()


func resume() -> void:
	paused = false
	emp_armed = false
	hud.close_overlays()


# ===========================================================================
# Arena backdrop
# ===========================================================================
func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color("#070b12"))
	if arena.size.x <= 0.0:
		return
	draw_rect(arena, Color("#0a1220"))
	var grid := Color(0.24, 0.36, 0.52, 0.10)
	var step := 64.0
	var x := arena.position.x
	while x < arena.end.x:
		draw_line(Vector2(x, arena.position.y), Vector2(x, arena.end.y), grid, 1.0)
		x += step
	var y := arena.position.y
	while y < arena.end.y:
		draw_line(Vector2(arena.position.x, y), Vector2(arena.end.x, y), grid, 1.0)
		y += step
	draw_rect(arena, Color(0.35, 0.5, 0.7, 0.22), false, 1.5)
	var accent := Color(1.0, 0.82, 0.29, 0.30)
	var l := 20.0
	draw_line(arena.position, arena.position + Vector2(l, 0), accent, 2.0)
	draw_line(arena.position, arena.position + Vector2(0, l), accent, 2.0)
	draw_line(Vector2(arena.end.x, arena.position.y), Vector2(arena.end.x - l, arena.position.y), accent, 2.0)
	draw_line(Vector2(arena.end.x, arena.position.y), Vector2(arena.end.x, arena.position.y + l), accent, 2.0)
	draw_line(Vector2(arena.position.x, arena.end.y), Vector2(arena.position.x + l, arena.end.y), accent, 2.0)
	draw_line(Vector2(arena.position.x, arena.end.y), Vector2(arena.position.x, arena.end.y - l), accent, 2.0)
	draw_line(arena.end, arena.end - Vector2(l, 0), accent, 2.0)
	draw_line(arena.end, arena.end - Vector2(0, l), accent, 2.0)
