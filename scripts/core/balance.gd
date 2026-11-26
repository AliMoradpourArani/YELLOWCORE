extends RefCounted
class_name Balance

# ============================================================================
# CENTRAL BALANCE CONFIG — inspired by The Tower (Idle Tower Defense).
#
# Economy shape (sub-exponential, two-currency The Tower model):
#   * scrap  = permanent Meta-Currency (Coins). Earned per kill, wave, boss
#              and stage clear. Income rises with stage (Tier) multiplier,
#              while Core Upgrade prices scale quadratically so early progress
#              feels immediate without inflating into triviality.
#   * charge = in-run Cash. Starts small, grows via kills, wave bonuses, and
#              10% Wave Interest (risk-reward saving vs immediate upgrades).
#              In-run upgrade costs scale quadratically per run purchase.
# ============================================================================

# --- Arena / reactor -------------------------------------------------------
const ARENA_INSET := 26.0
const ARENA_TOP := 92.0
const ARENA_BOTTOM := 76.0
const REF_ARENA_PX := 552.0
const REACTOR_RADIUS := 20.0

# --- Turret (The Tower Tier 1 baseline) ------------------------------------
const RANGE_START_FRAC := 0.34
const RANGE_MAX_FRAC := 0.65
const BASE_DAMAGE := 5.0
const BASE_INTERVAL := 1.0
const BULLET_SPEED := 950.0
const BULLET_RADIUS := 2.2
const ENEMY_BULLET_SPEED := 280.0
const CRIT_CHANCE := 0.06
const CRIT_CHANCE_PER_LVL := 0.03
const CRIT_MULT := 2.0
const KNOCKBACK_PX := 5.0

# --- Reactor ---------------------------------------------------------------
const BASE_HP := 20.0
const DEFENSE_ABS_PER_LVL := 0.25
const DEFENSE_PCT_PER_LVL := 0.02
const DEFENSE_PCT_CAP := 0.50
const THORNS_PER_LVL := 0.10
const ENEMY_HEATUP_STEP := 0.07
const ENEMY_HEATUP_MAX := 1.25

# --- Permanent (Core Workshop) upgrades ------------------------------------
const PERM_DAMAGE := 0.18
const PERM_RANGE := 0.05
const PERM_RATE := 0.14
const PERM_HP := 8.0
const PERM_CHARGE := 6.0
const PERM_CASH_MULT := 0.12
const PERM_COINS_MULT := 0.15
const PERM_REGEN := 0.06
const PERM_BASE_CAP := 8
const PERM_MAX := 14

# --- Pacing / difficulty --------------------------------------------------
## Early stages get slower spawns and longer breathers; stages 3-4 keep the
## tight cadence. Wave 1 of stage 1 spawns a single enemy.
const SPAWN_INTERVAL_MIN := 0.22
const SPAWN_INTERVAL_LATE := 0.26
const WAVE_DELAY_EARLY := 1.7
const WAVE_DELAY_LATE := 1.15
const EARLY_DAMAGE_MULT := 1.0

# --- Temporary (in-run Workshop) upgrades ----------------------------------
const TEMP_DAMAGE := 0.18
const TEMP_RATE := 0.12
const TEMP_RANGE := 0.04
const TEMP_HP := 0.20
const TEMP_FREE_UP_PER_LVL := 0.06
const TEMP_BASE_CAP := 8
const TEMP_MAX := 14

# --- Cards -----------------------------------------------------------------
const CARD_MAX := 3
const CARD_BARREL := 0.22
const CARD_LENS := 0.06
const CARD_CAPACITOR := 0.14
const CARD_NOVA_COOLDOWN := [0.0, 5.4, 4.1, 3.1]
const CARD_NOVA_BOLTS := [0, 10, 12, 14]
const CARD_NOVA_DMG_MULT := 0.72
const CARD_DUAL_MULT := [0.0, 0.55, 0.75, 0.95]
const CARD_RICOCHET_CHANCE := [0.0, 0.35, 0.55, 0.75]
const CARD_RICOCHET_MULT := 0.65
const CARD_LEECH_FRAC := [0.0, 0.014, 0.024, 0.036]
const DAILY_BONUS_SCRAP := 15

# --- Economy (The Tower two-currency calibration) -------------------------
const START_CHARGE_BASE := 10
const WAVE_CHARGE_BASE := 6
const WAVE_CHARGE_PER_WAVE := 2
const WAVE_INTEREST_RATE := 0.10
const WAVE_INTEREST_CAP := 15
const BOSS_CHARGE := 20
const STAGE_CLEAR_SCRAP := 12
const SPEED_UNLOCK_COST := 25
const REFERRAL_REWARD := 50
const SCRAP_DECAY_AGE := 25.0

# --- EMP -------------------------------------------------------------------
const EMP_RADIUS_FRAC := 0.22
const EMP_DAMAGE_MULT := 4.5
const EMP_COOLDOWN := 20.0

# --- Enemy behaviour -------------------------------------------------------
## All circles flank around the core AND evade incoming projectiles through
## agile lateral dashes. Circle boss rotates continuously and dodges 2 of 5 shots.
const CIRCLE_FLANK_TRIGGER_FRAC := 0.85
const CIRCLE_BOSS_TRIGGER_FRAC := 0.90
const CIRCLE_FLANK_COOLDOWN := 1.2
const CIRCLE_DODGE_COOLDOWN := 0.45
const TRIANGLE_STOP_MIN_FRAC := 0.45
const TRIANGLE_STOP_MAX_FRAC := 0.85
const TRIANGLE_BOSS_STOP_FRAC := 0.72
const PENTAGON_SHIELD_HP := 16.0
const PENTAGON_BOSS_SHIELD_HP := 90.0

# --- Enemy types (exact The Tower relative multipliers) -------------------
## Relative to Basic: Fast=1x HP / 2.1x spd; Tank=5x HP / 0.6x spd;
## Ranged=1.1x HP / 1.15x spd; Protector=1.8x HP + Shield; Boss=20x+ HP / 0.45x spd.
## Basic pays 0 base scrap (Wave bonuses + Coins/Kill + specials drive Coins).
const ENEMIES := {
	"red": {
		"name": "سرباز سرخ", "shape": "square", "color": Color("#ff5a5f"),
		"hp": 2.8, "speed": 52.0, "damage": 2.0, "size": 8.5,
		"interval": 1.15, "reward": 2, "scrap": 0, "score": 10, "mass": 1.0,
	},
	"yellow": {
		"name": "سرباز تند", "shape": "square", "color": Color("#ffd24a"),
		"hp": 3.5, "speed": 113.0, "damage": 1.7, "size": 7.0,
		"interval": 1.0, "reward": 3, "scrap": 1, "score": 15, "mass": 0.85,
	},
	"blue": {
		"name": "سرباز سنگین", "shape": "square", "color": Color("#4c8dff"),
		"hp": 17.5, "speed": 32.0, "damage": 4.0, "size": 12.0,
		"interval": 1.2, "reward": 6, "scrap": 2, "score": 25, "mass": 2.4,
	},
	"circle": {
		"name": "دایره", "shape": "circle", "color": Color("#9b6bff"),
		"hp": 6.3, "speed": 70.0, "damage": 2.8, "size": 9.5,
		"interval": 1.0, "reward": 4, "scrap": 2, "score": 25, "resist": 0.12, "mass": 1.1,
	},
	"triangle": {
		"name": "مثلث", "shape": "triangle", "color": Color("#ff9a3d"),
		"hp": 3.85, "speed": 62.0, "damage": 2.2, "size": 8.5,
		"interval": 1.0, "reward": 3, "scrap": 1, "score": 30,
		"ranged": true, "shoot": 2.3, "shot_damage": 2.5, "volley": 1, "mass": 1.0,
	},
	"pentagon": {
		"name": "پنج‌ضلعی", "shape": "pentagon", "color": Color("#46d9d2"),
		"hp": 6.3, "speed": 30.0, "damage": 4.4, "size": 11.5,
		"interval": 1.1, "reward": 5, "scrap": 3, "score": 45,
		"shield": true, "shield_hp": PENTAGON_SHIELD_HP, "mass": 1.8,
	},
}

const BOSSES := {
	"boss1": {
		"name": "مربع بزرگ", "shape": "square", "color": Color("#ff3b45"),
		"hp": 165.0, "speed": 26.0, "damage": 10.0, "size": 24.0,
		"interval": 1.15, "reward": 12, "scrap": 5, "score": 200, "mass": 6.0,
	},
	"boss2": {
		"name": "دایره بزرگ", "shape": "circle", "color": Color("#8b5cff"),
		"hp": 250.0, "speed": 38.0, "damage": 10.0, "size": 26.0,
		"interval": 1.05, "reward": 18, "scrap": 8, "score": 250, "resist": 0.12, "mass": 5.0,
	},
	"boss3": {
		"name": "مثلث بزرگ", "shape": "triangle", "color": Color("#ff8a2b"),
		"hp": 420.0, "speed": 26.0, "damage": 9.0, "size": 27.0,
		"interval": 1.0, "reward": 24, "scrap": 11, "score": 300,
		"ranged": true, "stop_frac": TRIANGLE_BOSS_STOP_FRAC,
		"shoot": 1.8, "shot_damage": 5.0, "volley": 3, "mass": 6.0,
	},
	"boss4": {
		"name": "پنج‌ضلعی نهایی", "shape": "pentagon", "color": Color("#2ee6a8"),
		"hp": 720.0, "speed": 28.0, "damage": 14.0, "size": 30.0,
		"interval": 1.0, "reward": 32, "scrap": 16, "score": 400,
		"shield": true, "shield_hp": PENTAGON_BOSS_SHIELD_HP, "mass": 7.0,
	},
}

const STAGE_NAMES := ["مربع‌ها", "دایره‌ها", "مثلث‌ها", "پنج‌ضلعی‌ها"]


# --- permanent progression (calibrated to The Tower Workshop sinks) -------
const ECON_PERM_STATS := ["charge", "coins"]
const ECON_TEMP_STATS := ["cash_bonus", "free_up"]


## Standard Attack/Defense Core cost: 10, 26, 54, 94, 146, 210, 286, 374 (total 1200).
## Economic Core cost (coins / cash): 24, 68, 144, 252, 392, 564, 768, 1004 — much
## harder to push so compounding income cannot trivialize the difficulty curve.
static func perm_cost(level: int, stat := "") -> int:
	var base: int = (24 + 28 * level + 16 * level * level) if (stat in ECON_PERM_STATS) else (10 + 10 * level + 6 * level * level)
	if level >= PERM_BASE_CAP:
		var over := level - PERM_BASE_CAP + 1
		base += over * over * (180 if (stat in ECON_PERM_STATS) else 95)
	return base


## In-run Workshop prices: Attack/Defense start at 6; tiers >= 8 scale steeper
## so Endless Mode remains a tactical Cash sink.
static func temp_cost(level: int, stat := "") -> int:
	var base: int = (16 + 14 * level + 6 * level * level) if (stat in ECON_TEMP_STATS) else (6 + 4 * level + 2 * level * level)
	if level >= TEMP_BASE_CAP:
		var over := level - TEMP_BASE_CAP + 1
		base += over * over * (28 if (stat in ECON_TEMP_STATS) else 16)
	return base


static func endless_wave_plan(ewave: int) -> Dictionary:
	var w := maxi(1, ewave)
	var groups: Array = [
		["red", clampi(10 + int(w * 1.4), 10, 28)],
		["yellow", clampi(4 + int(w * 0.8), 4, 16)],
		["blue", clampi(3 + int(w * 0.6), 3, 12)],
		["circle", clampi(3 + int(w * 0.6), 3, 12)],
		["triangle", clampi(2 + int(w * 0.5), 2, 10)],
		["pentagon", clampi(2 + int(w * 0.5), 2, 9)],
	]
	return {"groups": groups, "boss": ""}


static func endless_enemy_spec(id: String, ewave: int) -> Dictionary:
	var w := maxi(1, ewave)
	var src: Dictionary = ENEMIES[id]
	var spec: Dictionary = src.duplicate(true)
	spec["id"] = id
	spec["is_boss"] = false
	var hp_mult := pow(2.1, 3.0) * pow(1.14, 9.0) * pow(1.135, float(w))
	var dmg_mult := pow(1.45, 3.0) * pow(1.07, 9.0) * pow(1.065, float(w))
	spec["max_hp"] = float(src["hp"]) * hp_mult
	spec["hp"] = spec["max_hp"]
	if spec.has("shield_hp"):
		spec["shield_hp"] = float(src["shield_hp"]) * pow(1.85, 3.0) * pow(1.08, 9.0) * pow(1.10, float(w))
	spec["damage"] = float(src["damage"]) * dmg_mult
	spec["shot_damage"] = float(src.get("shot_damage", src["damage"] * 0.8)) * dmg_mult
	spec["scrap"] = int(src.get("scrap", 0)) + 1 + int(w / 6)
	spec["radius"] = float(src["size"])
	return spec


static func wave_scrap(stage: int) -> int:
	return 1 + stage


static func boss_scrap(stage: int) -> int:
	return 4 + 3 * stage


static func stage_clear_scrap(stage: int) -> int:
	return STAGE_CLEAR_SCRAP + 4 * maxi(0, stage - 1)


static func wave_charge(wave: int, stage := 1) -> int:
	return WAVE_CHARGE_BASE + WAVE_CHARGE_PER_WAVE * wave + 3 * maxi(0, stage - 1)


static func wave_interest(current_charge: int, stage: int) -> int:
	if current_charge <= 0:
		return 0
	return mini(WAVE_INTEREST_CAP * maxi(1, stage), int(floor(float(current_charge) * WAVE_INTEREST_RATE)))


static func spawn_interval(stage: int, wave: int) -> float:
	var early := 0.72 - 0.042 * float(maxi(0, wave - 1))
	var blend := clampf(float(stage - 1) / 2.0, 0.0, 1.0)
	return maxf(SPAWN_INTERVAL_MIN, lerpf(early, SPAWN_INTERVAL_LATE, blend))


static func wave_delay(stage: int) -> float:
	return WAVE_DELAY_EARLY if stage <= 1 else WAVE_DELAY_LATE


# Returns {"groups": [[type, count], ...], "boss": "bossN" or ""}
# Modeled on The Tower's steady wave streams: ~8 basic enemies on Wave 1 scaling
# upward with Fast, Tank, Circle, Ranged, Protector and Boss + escorts.
static func wave_plan(stage: int, wave: int) -> Dictionary:
	var groups: Array = []
	if wave >= 10:
		var escorts: Array = [["red", 4 + stage * 2], ["yellow", 2 + stage]]
		if stage >= 2:
			escorts.append(["circle", stage])
		if stage >= 3:
			escorts.append(["triangle", stage - 1])
		return {"groups": escorts, "boss": "boss%d" % stage}

	var basics := 5 + wave * 2 + (stage - 1) * 3
	groups.append(["red", clampi(basics, 6, 22)])
	if wave >= 2:
		groups.append(["yellow", clampi(1 + int(wave / 2) + (stage - 1), 1, 7)])
	if wave >= 5:
		groups.append(["blue", clampi(1 + int((wave - 4) / 2) + (stage - 1), 1, 5)])
	if stage >= 2:
		groups.append(["circle", clampi(2 + int(wave / 3), 2, 6)])
	if stage >= 3 and wave >= 2:
		groups.append(["triangle", clampi(1 + int((wave - 1) / 3), 1, 4)])
	if stage >= 4 and wave >= 3:
		groups.append(["pentagon", clampi(1 + int((wave - 2) / 3), 1, 4)])
	return {"groups": groups, "boss": ""}


static func enemy_spec(id: String, stage: int, wave: int) -> Dictionary:
	var boss := id.begins_with("boss")
	var src: Dictionary = BOSSES[id] if boss else ENEMIES[id]
	var spec: Dictionary = src.duplicate(true)
	spec["id"] = id
	spec["is_boss"] = boss
	var hp_mult := 1.0
	if not boss:
		# Authentic Tier + Wave sub-exponential scaling inspired by The Tower
		hp_mult = pow(2.1, float(stage - 1)) * pow(1.14, float(wave - 1))
	var dmg_mult := pow(1.45, float(stage - 1)) * (pow(1.07, float(wave - 1)) if not boss else 1.0)
	if stage <= 1 and not boss:
		dmg_mult *= EARLY_DAMAGE_MULT
	spec["max_hp"] = float(src["hp"]) * hp_mult
	spec["hp"] = spec["max_hp"]
	if spec.has("shield_hp") and not boss:
		spec["shield_hp"] = float(src["shield_hp"]) * pow(1.85, float(stage - 1)) * pow(1.08, float(wave - 1))
	spec["damage"] = float(src["damage"]) * dmg_mult
	spec["shot_damage"] = float(src.get("shot_damage", src["damage"] * 0.8)) * dmg_mult
	spec["scrap"] = int(src.get("scrap", 0)) + (1 if stage >= 3 and not boss else 0)
	spec["radius"] = float(src["size"])
	return spec


# --- edge / low-power profile --------------------------------------------
## Edge devices (mobile builds, touch screens) run a lighter effect budget and
## shorter bullet trails. Everything stays client-side: no network dependency.
static var _low_power := -1


static func low_power() -> bool:
	if _low_power < 0:
		var touch := DisplayServer.is_touchscreen_available()
		_low_power = 1 if (OS.has_feature("mobile") or OS.has_feature("web") or touch) else 0
	return _low_power == 1


static func fx_scale() -> float:
	return 0.6 if low_power() else 1.0


static func trail_len() -> int:
	return 2 if low_power() else 4
