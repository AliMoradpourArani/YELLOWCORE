extends RefCounted
class_name Stats
## Single source of truth for every derived gameplay number.
## The HUD, the upgrade panels and the turret all read from here so a displayed
## value can never drift away from the value the simulation actually uses.

# --- turret ---------------------------------------------------------------
static func damage(perm_level: int, card_level: int, temp_level: int) -> float:
	var d := Balance.BASE_DAMAGE
	d *= 1.0 + float(perm_level) * Balance.PERM_DAMAGE
	d *= 1.0 + float(card_level) * Balance.CARD_BARREL
	d *= 1.0 + float(temp_level) * Balance.TEMP_DAMAGE
	return d


static func interval(perm_level: int, card_level: int, temp_level: int) -> float:
	var i := Balance.BASE_INTERVAL
	i /= 1.0 + float(perm_level) * Balance.PERM_RATE
	i /= 1.0 + float(card_level) * Balance.CARD_CAPACITOR
	i /= 1.0 + float(temp_level) * Balance.TEMP_RATE
	return maxf(0.12, i)


static func shots_per_second(perm_level: int, card_level: int, temp_level: int) -> float:
	return 1.0 / interval(perm_level, card_level, temp_level)


static func range_frac(perm_level: int, card_level: int, temp_level: int) -> float:
	var f := Balance.RANGE_START_FRAC
	f *= 1.0 + float(perm_level) * Balance.PERM_RANGE
	f *= 1.0 + float(card_level) * Balance.CARD_LENS
	f *= 1.0 + float(temp_level) * Balance.TEMP_RANGE
	return minf(f, Balance.RANGE_MAX_FRAC)


## Playfield size used to turn a range fraction into world units. Mirrors the
## arena maths in GameScreen so the menu and the live HUD agree.
static func reference_arena(viewport: Vector2) -> Vector2:
	var avail_w := maxf(360.0, viewport.x - Balance.ARENA_INSET * 2.0)
	var h := maxf(260.0, viewport.y - Balance.ARENA_TOP - Balance.ARENA_BOTTOM)
	return Vector2(minf(avail_w, h * 1.75), h)


static func reference_short_side(viewport: Vector2) -> float:
	var a := reference_arena(viewport)
	var ref := minf(a.x, a.y)
	if a.x > 0.0 and a.y > a.x * 1.05:
		ref = sqrt(a.x * a.y)
	return maxf(120.0, ref)


static func world_scale_for_ref(ref_px: float) -> float:
	return clampf(ref_px / Balance.REF_ARENA_PX, 0.72, 3.0)


static func range_px(frac: float, viewport: Vector2) -> float:
	return frac * reference_short_side(viewport)


# --- reactor --------------------------------------------------------------
static func max_hp(perm_level: int, temp_level := 0) -> float:
	var h := Balance.BASE_HP + float(perm_level) * Balance.PERM_HP
	h *= 1.0 + float(temp_level) * Balance.TEMP_HP
	return h


static func regen(perm_level: int) -> float:
	return float(perm_level) * Balance.PERM_REGEN


static func start_charge(perm_level: int) -> int:
	return Balance.START_CHARGE_BASE + int(float(perm_level) * Balance.PERM_CHARGE)


static func crit_chance(perm_level: int, temp_level := 0) -> float:
	return minf(0.65, Balance.CRIT_CHANCE + float(perm_level + temp_level) * Balance.CRIT_CHANCE_PER_LVL)


static func defense_abs(perm_level: int, temp_level := 0) -> float:
	return float(perm_level + temp_level) * Balance.DEFENSE_ABS_PER_LVL


static func defense_pct(perm_level: int, temp_level := 0) -> float:
	return minf(Balance.DEFENSE_PCT_CAP, float(perm_level + temp_level) * Balance.DEFENSE_PCT_PER_LVL)


static func thorns_frac(perm_level: int, temp_level := 0) -> float:
	return float(perm_level + temp_level) * Balance.THORNS_PER_LVL


static func cash_mult(perm_level: int, temp_level := 0) -> float:
	return 1.0 + float(perm_level + temp_level) * Balance.PERM_CASH_MULT


static func coins_mult(perm_level: int) -> float:
	return 1.0 + float(perm_level) * Balance.PERM_COINS_MULT


static func free_upgrade_chance(temp_level: int) -> float:
	return minf(0.48, float(temp_level) * Balance.TEMP_FREE_UP_PER_LVL)
