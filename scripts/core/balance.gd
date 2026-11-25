extends RefCounted
class_name Balance

# ============================================================================
# CENTRAL BALANCE CONFIG — every tunable number lives here.
# ============================================================================

# --- Arena / reactor -------------------------------------------------------
const ARENA_INSET := 26.0
const ARENA_TOP := 92.0
const ARENA_BOTTOM := 76.0
const REACTOR_RADIUS := 42.0

# --- Turret ----------------------------------------------------------------
const RANGE_START_FRAC := 0.29
const RANGE_MAX_FRAC := 0.42
const BASE_DAMAGE := 11.0
const BASE_INTERVAL := 0.55
const BULLET_SPEED := 880.0
const BULLET_RADIUS := 3.4
const ENEMY_BULLET_SPEED := 300.0

# --- Reactor ---------------------------------------------------------------
const BASE_HP := 120.0

# --- Permanent upgrades ----------------------------------------------------
const PERM_DAMAGE := 0.10
const PERM_RANGE := 0.05
const PERM_RATE := 0.08
const PERM_HP := 20.0
const PERM_CHARGE := 25.0
const PERM_REGEN := 0.3
const PERM_MAX := 5

# --- Pacing / difficulty --------------------------------------------------
## Early stages get slower spawns and longer breathers; stages 3-4 keep the
## original 0.30 s cadence. Wave 1 of stage 1 spawns a single enemy.
const SPAWN_INTERVAL_MIN := 0.26
const SPAWN_INTERVAL_LATE := 0.30
const WAVE_DELAY_EARLY := 2.3
const WAVE_DELAY_LATE := 1.6
const EARLY_DAMAGE_MULT := 0.85

# --- Temporary (in-stage) upgrades ----------------------------------------
const TEMP_DAMAGE := 0.15
const TEMP_RATE := 0.10
const TEMP_RANGE := 0.06
const TEMP_MAX := 8

# --- Cards -----------------------------------------------------------------
const CARD_MAX := 3
const CARD_BARREL := 0.20
const CARD_LENS := 0.08
const CARD_CAPACITOR := 0.12

# --- Economy ---------------------------------------------------------------
const START_CHARGE_BASE := 20
const WAVE_CHARGE_BASE := 6
const WAVE_CHARGE_PER_WAVE := 2
const BOSS_CHARGE := 40
const CHECKPOINT_SCRAP := 25
const SPEED_UNLOCK_COST := 35

# --- EMP -------------------------------------------------------------------
const EMP_RADIUS_FRAC := 0.22
const EMP_DAMAGE_MULT := 4.0
const EMP_COOLDOWN := 20.0

# --- Enemy types -----------------------------------------------------------
const ENEMIES := {
	"red": {
		"name": "سرباز سرخ", "shape": "square", "color": Color("#ff5a5f"),
		"hp": 24.0, "speed": 62.0, "damage": 5.0, "size": 16.0,
		"interval": 1.15, "reward": 3, "score": 10,
	},
	"yellow": {
		"name": "سرباز تند", "shape": "square", "color": Color("#ffd24a"),
		"hp": 15.0, "speed": 118.0, "damage": 3.0, "size": 13.0,
		"interval": 1.0, "reward": 4, "score": 15,
	},
	"blue": {
		"name": "سرباز سنگین", "shape": "square", "color": Color("#4c8dff"),
		"hp": 82.0, "speed": 40.0, "damage": 10.0, "size": 23.0,
		"interval": 1.2, "reward": 6, "score": 25,
	},
	"circle": {
		"name": "دایره", "shape": "circle", "color": Color("#9b6bff"),
		"hp": 62.0, "speed": 66.0, "damage": 9.0, "size": 17.0,
		"interval": 1.0, "reward": 6, "score": 25, "resist": 0.18,
	},
	"triangle": {
		"name": "مثلث", "shape": "triangle", "color": Color("#ff9a3d"),
		"hp": 44.0, "speed": 58.0, "damage": 6.0, "size": 16.0,
		"interval": 1.0, "reward": 7, "score": 30,
		"ranged": true, "stop": 210.0, "shoot": 2.3, "shot_damage": 7.0, "volley": 1,
	},
	"pentagon": {
		"name": "پنج‌ضلعی", "shape": "pentagon", "color": Color("#46d9d2"),
		"hp": 128.0, "speed": 50.0, "damage": 14.0, "size": 21.0,
		"interval": 1.1, "reward": 9, "score": 40, "shield": true,
	},
}

const BOSSES := {
	"boss1": {
		"name": "مربع بزرگ", "shape": "square", "color": Color("#ff3b45"),
		"hp": 420.0, "speed": 34.0, "damage": 24.0, "size": 52.0,
		"interval": 1.2, "reward": 20, "score": 200,
	},
	"boss2": {
		"name": "دایره بزرگ", "shape": "circle", "color": Color("#8b5cff"),
		"hp": 760.0, "speed": 40.0, "damage": 26.0, "size": 54.0,
		"interval": 1.1, "reward": 24, "score": 250, "resist": 0.15,
	},
	"boss3": {
		"name": "مثلث بزرگ", "shape": "triangle", "color": Color("#ff8a2b"),
		"hp": 1080.0, "speed": 34.0, "damage": 22.0, "size": 56.0,
		"interval": 1.0, "reward": 30, "score": 300,
		"ranged": true, "stop": 250.0, "shoot": 1.9, "shot_damage": 11.0, "volley": 3,
	},
	"boss4": {
		"name": "پنج‌ضلعی نهایی", "shape": "pentagon", "color": Color("#2ee6a8"),
		"hp": 1600.0, "speed": 38.0, "damage": 30.0, "size": 62.0,
		"interval": 1.0, "reward": 40, "score": 400,
		"shield": true, "shield_reduction": 0.5,
	},
}

const STAGE_NAMES := ["مربع‌ها", "دایره‌ها", "مثلث‌ها", "پنج‌ضلعی‌ها"]


static func perm_cost(level: int) -> int:
	return 25 + 20 * level + 5 * level * level


static func temp_cost(level: int) -> int:
	return 18 + 14 * level + 2 * level * level


static func wave_scrap(stage: int) -> int:
	return 1 + stage


static func boss_scrap(stage: int) -> int:
	return 8 + 4 * stage


static func wave_charge(wave: int) -> int:
	return WAVE_CHARGE_BASE + WAVE_CHARGE_PER_WAVE * wave


static func spawn_interval(stage: int, wave: int) -> float:
	var early := 0.55 - 0.035 * float(maxi(0, wave - 1))
	var blend := clampf(float(stage - 1) / 2.0, 0.0, 1.0)
	return maxf(SPAWN_INTERVAL_MIN, lerpf(early, SPAWN_INTERVAL_LATE, blend))


static func wave_delay(stage: int) -> float:
	return WAVE_DELAY_EARLY if stage <= 1 else WAVE_DELAY_LATE


# Returns {"groups": [[type, count], ...], "boss": "bossN" or ""}
static func wave_plan(stage: int, wave: int) -> Dictionary:
	var groups: Array = []
	if wave >= 10:
		var escorts: Array = [["red", 2 + stage]]
		if stage >= 2:
			escorts.append(["yellow", 2])
		if stage >= 3:
			escorts.append(["circle", stage - 1])
		return {"groups": escorts, "boss": "boss%d" % stage}

	groups.append(["red", clampi((1 if stage == 1 else 2) + int(wave / 2), 1, 6)])
	if wave >= (4 if stage == 1 else 3):
		groups.append(["yellow", clampi(1 + int((wave - 3) / 3), 1, 3)])
	if wave >= 6:
		groups.append(["blue", clampi(1 + int((wave - 6) / 3), 1, 2)])
	if stage >= 2:
		groups.append(["circle", clampi(1 + int((wave - 1) / 4), 1, 3)])
	if stage >= 3:
		groups.append(["triangle", clampi(1 + int((wave - 2) / 4), 1, 2)])
	if stage >= 4 and wave >= 3:
		groups.append(["pentagon", clampi(1 + int((wave - 3) / 4), 1, 2)])
	return {"groups": groups, "boss": ""}


static func enemy_spec(id: String, stage: int, wave: int) -> Dictionary:
	var boss := id.begins_with("boss")
	var src: Dictionary = BOSSES[id] if boss else ENEMIES[id]
	var spec: Dictionary = src.duplicate(true)
	spec["id"] = id
	spec["is_boss"] = boss
	var hp_mult := 1.0
	if not boss:
		hp_mult = (1.0 + 0.32 * float(stage - 1)) * (1.0 + 0.055 * float(wave - 1))
	var dmg_mult := 1.0 + 0.10 * float(stage - 1)
	if stage <= 1 and not boss:
		dmg_mult = EARLY_DAMAGE_MULT
	spec["max_hp"] = float(src["hp"]) * hp_mult
	spec["hp"] = spec["max_hp"]
	spec["damage"] = float(src["damage"]) * dmg_mult
	spec["shot_damage"] = float(src.get("shot_damage", src["damage"] * 0.8)) * dmg_mult
	spec["radius"] = float(src["size"])
	return spec
