extends Node
## Local persistence + permanent progression. Validates every loaded value.

const PATH := "user://yellowcore_save.json"
## Hard cap on the display name. The registration field uses the same value.
const NAME_MAX := 16

var data: Dictionary = {}
## Test harnesses flip this so in-memory mutations never touch the player's save.
var test_mode := false


func _ready() -> void:
	load_game()


static func defaults() -> Dictionary:
	return {
		"version": 3,
		"scrap": 0,
		"perm": {
			"damage": 0, "range": 0, "rate": 0, "crit": 0,
			"hp": 0, "defense": 0, "thorns": 0, "regen": 0,
			"charge": 0, "coins": 0,
		},
		"speed_unlocked": false,
		"first_run_done": false,
		"intro_seen": false,
		"unlocks": {
			"defense": false, "thorns_regen": false, "emp": false,
			"hit_charge": false, "utility": false, "crit": false,
		},
		"tutorials": {
			"intro": false, "defense": false, "thorns_regen": false,
			"emp": false, "utility": false, "crit": false, "first_defeat_menu": false,
		},
		"checkpoint": 0,
		"endless_unlocked": false,
		"endless_best_wave": 0,
		"endless_best_score": 0,
		"last_daily_date": "",
		"daily_streak": 0,
		"total_runs": 0,
		"cards": {
			"barrel": 0, "lens": 0, "capacitor": 0,
			"nova": 0, "dual_barrel": 0, "ricochet": 0, "leech": 0,
		},
		"best_scores": [0, 0, 0, 0],
		"settings": {"volume": 0.8, "muted": false, "speed": 1.0},
		"player_name": "بازیکن",
		"name_confirmed": false,
		"last_submitted": 0,
		"invite_code": "",
		"client_token": "",
		"referred_by": "",
		"referrals_count": 0,
		"referral_credits": 0,
		"claimed_invites": [],
	}


static func _gen_hex(byte_len: int) -> String:
	var cr := Crypto.new()
	return cr.generate_random_bytes(byte_len).hex_encode().to_upper()


static func sanitize_name(n: String) -> String:
	var clean := ""
	var trimmed := n.strip_edges()
	for i in trimmed.length():
		var code := trimmed.unicode_at(i)
		if code < 32 or code == 127:
			continue
		if code == 60 or code == 62: # strip < and >
			continue
		if (code >= 0x202A and code <= 0x202E) or (code >= 0x2066 and code <= 0x2069):
			continue
		clean += trimmed[i]
		if clean.length() >= NAME_MAX:
			break
	return clean.strip_edges()


static func is_valid_name(n: String) -> bool:
	var s := n.strip_edges()
	if s.is_empty() or s.length() > NAME_MAX:
		return false
	for i in s.length():
		var code := s.unicode_at(i)
		if code < 32 or code == 127 or code == 60 or code == 62:
			return false
		if (code >= 0x202A and code <= 0x202E) or (code >= 0x2066 and code <= 0x2069):
			return false
	return true


func load_game() -> void:
	data = defaults()
	if not FileAccess.file_exists(PATH):
		_ensure_identity()
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		_ensure_identity()
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		_ensure_identity()
		return
	_merge(parsed)
	_ensure_identity()


func _ensure_identity() -> void:
	var dirty := false
	if str(data.get("invite_code", "")) == "":
		data["invite_code"] = "YC-" + _gen_hex(3)
		dirty = true
	if str(data.get("client_token", "")) == "":
		data["client_token"] = _gen_hex(16)
		dirty = true
	if dirty:
		save_game()


func _merge(src: Dictionary) -> void:
	data["scrap"] = clampi(_as_int(src.get("scrap", 0)), 0, 9999999)
	data["invite_code"] = str(src.get("invite_code", "")).strip_edges().left(12)
	data["client_token"] = str(src.get("client_token", "")).strip_edges().left(64)
	data["referred_by"] = str(src.get("referred_by", "")).strip_edges().left(12)
	data["referrals_count"] = clampi(_as_int(src.get("referrals_count", 0)), 0, 100000)
	data["referral_credits"] = clampi(_as_int(src.get("referral_credits", 0)), 0, 5000000)
	var src_claims: Variant = src.get("claimed_invites", [])
	if typeof(src_claims) == TYPE_ARRAY:
		var claims: Array = []
		for item in src_claims:
			var cid := str(item).strip_edges().left(32)
			if cid != "" and not claims.has(cid):
				claims.append(cid)
			if claims.size() >= 200:
				break
		data["claimed_invites"] = claims
	data["speed_unlocked"] = bool(src.get("speed_unlocked", false))
	data["first_run_done"] = bool(src.get("first_run_done", src.get("checkpoint", 0) > 0 or src.get("scrap", 0) > 0))
	data["intro_seen"] = bool(src.get("intro_seen", src.get("first_run_done", false)))
	var unlocks: Dictionary = data["unlocks"]
	var src_unlocks: Variant = src.get("unlocks", {})
	if typeof(src_unlocks) == TYPE_DICTIONARY:
		for k in unlocks.keys():
			unlocks[k] = bool(src_unlocks.get(k, false))
	var tutorials: Dictionary = data["tutorials"]
	var src_tuts: Variant = src.get("tutorials", {})
	if typeof(src_tuts) == TYPE_DICTIONARY:
		for k in tutorials.keys():
			tutorials[k] = bool(src_tuts.get(k, false))
	data["checkpoint"] = clampi(_as_int(src.get("checkpoint", 0)), 0, 4)
	data["endless_unlocked"] = bool(src.get("endless_unlocked", false))
	data["endless_best_wave"] = clampi(_as_int(src.get("endless_best_wave", 0)), 0, 100000)
	data["endless_best_score"] = clampi(_as_int(src.get("endless_best_score", 0)), 0, 100000000)
	data["last_daily_date"] = str(src.get("last_daily_date", "")).left(16)
	data["daily_streak"] = clampi(_as_int(src.get("daily_streak", 0)), 0, 3650)
	data["total_runs"] = clampi(_as_int(src.get("total_runs", 0)), 0, 1000000)
	var loaded_name := sanitize_name(str(src.get("player_name", "بازیکن")))
	data["player_name"] = loaded_name if loaded_name != "" else "بازیکن"
	data["name_confirmed"] = bool(src.get("name_confirmed", src.has("player_name") and loaded_name != ""))
	data["last_submitted"] = clampi(_as_int(src.get("last_submitted", 0)), 0, 10000000)

	var perm: Dictionary = data["perm"]
	var src_perm: Variant = src.get("perm", {})
	if typeof(src_perm) == TYPE_DICTIONARY:
		for k in perm.keys():
			perm[k] = clampi(_as_int(src_perm.get(k, 0)), 0, Balance.PERM_MAX)

	var cards: Dictionary = data["cards"]
	var src_cards: Variant = src.get("cards", {})
	if typeof(src_cards) == TYPE_DICTIONARY:
		for k in cards.keys():
			cards[k] = clampi(_as_int(src_cards.get(k, 0)), 0, Balance.CARD_MAX)

	var scores: Array = data["best_scores"]
	var src_scores: Variant = src.get("best_scores", [])
	if typeof(src_scores) == TYPE_ARRAY:
		for i in 4:
			if i < src_scores.size():
				scores[i] = maxi(0, _as_int(src_scores[i]))

	var sets: Dictionary = data["settings"]
	var src_sets: Variant = src.get("settings", {})
	if typeof(src_sets) == TYPE_DICTIONARY:
		sets["volume"] = clampf(float(src_sets.get("volume", 0.8)), 0.0, 1.0)
		sets["muted"] = bool(src_sets.get("muted", false))
		sets["speed"] = 2.0 if float(src_sets.get("speed", 1.0)) >= 1.5 else 1.0

	Snd.set_volume(float(data["settings"]["volume"]))
	Snd.set_muted(bool(data["settings"]["muted"]))


func _as_int(v: Variant) -> int:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			return int(v)
		TYPE_STRING:
			return int(v) if v.is_valid_int() else 0
	return 0


func save_game() -> void:
	if test_mode:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


# --- currency --------------------------------------------------------------
func add_scrap(n: int) -> void:
	data["scrap"] = maxi(0, int(data["scrap"]) + n)


func spend_scrap(cost: int) -> bool:
	if int(data["scrap"]) < cost:
		return false
	data["scrap"] = int(data["scrap"]) - cost
	return true


# --- permanent upgrades ----------------------------------------------------
func perm_level(stat: String) -> int:
	return int(data["perm"].get(stat, 0))


func buy_perm(stat: String) -> bool:
	var lvl := perm_level(stat)
	if lvl >= Balance.PERM_MAX:
		return false
	if not spend_scrap(Balance.perm_cost(lvl, stat)):
		return false
	data["perm"][stat] = lvl + 1
	save_game()
	return true


func is_first_run_done() -> bool:
	return bool(data.get("first_run_done", false))


func mark_first_run_done() -> void:
	if bool(data.get("first_run_done", false)):
		return
	data["first_run_done"] = true
	save_game()


func is_intro_seen() -> bool:
	return bool(data.get("intro_seen", false))


func mark_intro_seen() -> void:
	if bool(data.get("intro_seen", false)):
		return
	data["intro_seen"] = true
	save_game()


func is_unlocked(key: String) -> bool:
	var u: Variant = data.get("unlocks", {})
	return typeof(u) == TYPE_DICTIONARY and bool((u as Dictionary).get(key, false))


func unlock(key: String) -> bool:
	if typeof(data.get("unlocks")) != TYPE_DICTIONARY:
		data["unlocks"] = defaults()["unlocks"]
	if bool((data["unlocks"] as Dictionary).get(key, false)):
		return false
	(data["unlocks"] as Dictionary)[key] = true
	save_game()
	return true


func tutorial_done(key: String) -> bool:
	var t: Variant = data.get("tutorials", {})
	return typeof(t) == TYPE_DICTIONARY and bool((t as Dictionary).get(key, false))


func mark_tutorial(key: String) -> void:
	if typeof(data.get("tutorials")) != TYPE_DICTIONARY:
		data["tutorials"] = defaults()["tutorials"]
	if bool((data["tutorials"] as Dictionary).get(key, false)):
		return
	(data["tutorials"] as Dictionary)[key] = true
	save_game()


# --- cards -----------------------------------------------------------------
func card_level(id: String) -> int:
	return int(data["cards"].get(id, 0))


func upgrade_card(id: String) -> void:
	data["cards"][id] = clampi(card_level(id) + 1, 0, Balance.CARD_MAX)
	save_game()


## Cards are a per-run reward track: a fresh run always starts with none, so
## replaying the early stages cannot hand the player the whole collection.
func reset_cards() -> void:
	for k in data["cards"].keys():
		data["cards"][k] = 0
	save_game()


func unlock_speed() -> bool:
	if bool(data["speed_unlocked"]):
		return true
	if not spend_scrap(Balance.SPEED_UNLOCK_COST):
		return false
	data["speed_unlocked"] = true
	save_game()
	return true


# --- progression -----------------------------------------------------------
func best_score(stage: int) -> int:
	var arr: Array = data["best_scores"]
	if stage < 1 or stage > arr.size():
		return 0
	return int(arr[stage - 1])


func record_stage(stage: int, score: int) -> void:
	if stage < 1 or stage > 4:
		return
	var arr: Array = data["best_scores"]
	arr[stage - 1] = maxi(int(arr[stage - 1]), maxi(0, score))
	save_game()


func total_score() -> int:
	var total := 0
	for s in data["best_scores"]:
		total += int(s)
	return total


func checkpoint() -> int:
	return clampi(int(data["checkpoint"]), 0, 4)


func reset_progress() -> void:
	var keep_name: String = str(data.get("player_name", "بازیکن"))
	var keep_confirmed: bool = bool(data.get("name_confirmed", false))
	var keep_sets: Dictionary = {}
	if typeof(data.get("settings")) == TYPE_DICTIONARY:
		keep_sets = (data["settings"] as Dictionary).duplicate()
	data = defaults()
	data["player_name"] = keep_name
	data["name_confirmed"] = keep_confirmed
	for k in data["settings"].keys():
		if keep_sets.has(k):
			data["settings"][k] = keep_sets[k]
	save_game()


func set_player_name(n: String) -> bool:
	if not is_valid_name(n):
		return false
	data["player_name"] = n.strip_edges()
	data["name_confirmed"] = true
	save_game()
	return true


func is_name_confirmed() -> bool:
	return bool(data.get("name_confirmed", false))


func invite_code() -> String:
	_ensure_identity()
	return str(data.get("invite_code", ""))


func client_token() -> String:
	_ensure_identity()
	return str(data.get("client_token", ""))


func record_referred_by(code: String) -> bool:
	var c := code.strip_edges().to_upper().left(12)
	if c == "" or c == invite_code() or str(data.get("referred_by", "")) != "":
		return false
	data["referred_by"] = c
	# Mutual reward: invitee receives +50 welcome credits just like the inviter!
	add_scrap(Balance.REFERRAL_REWARD)
	data["referral_credits"] = int(data.get("referral_credits", 0)) + Balance.REFERRAL_REWARD
	save_game()
	return true


func is_endless_unlocked() -> bool:
	return bool(data.get("endless_unlocked", false))


func unlock_endless() -> void:
	if bool(data.get("endless_unlocked", false)):
		return
	data["endless_unlocked"] = true
	save_game()


func record_endless(wave_n: int, run_score: int) -> bool:
	var prev_best := maxi(total_score(), int(data.get("endless_best_score", 0)))
	data["endless_best_wave"] = maxi(int(data.get("endless_best_wave", 0)), wave_n)
	data["endless_best_score"] = maxi(int(data.get("endless_best_score", 0)), run_score)
	save_game()
	return run_score > prev_best


func claim_daily_bonus() -> int:
	var today := Time.get_date_string_from_system()
	if str(data.get("last_daily_date", "")) == today:
		return 0
	data["last_daily_date"] = today
	data["daily_streak"] = int(data.get("daily_streak", 0)) + 1
	var bonus := Balance.DAILY_BONUS_SCRAP + mini(20, int(data["daily_streak"]) * 3)
	add_scrap(bonus)
	save_game()
	return bonus


func wipe_all_and_restart() -> void:
	data = defaults()
	if not test_mode:
		if FileAccess.file_exists(PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
		var cache_p := "user://leaderboard_cache.json"
		if FileAccess.file_exists(cache_p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(cache_p))
	_ensure_identity()
	save_game()


func apply_referral_reward(friend_id := "") -> bool:
	var fid := friend_id.strip_edges().left(32)
	if fid != "":
		if fid == invite_code():
			return false
		var claimed: Array = data.get("claimed_invites", [])
		if claimed.has(fid):
			return false
		claimed.append(fid)
		data["claimed_invites"] = claimed
	add_scrap(Balance.REFERRAL_REWARD)
	data["referrals_count"] = int(data.get("referrals_count", 0)) + 1
	data["referral_credits"] = int(data.get("referral_credits", 0)) + Balance.REFERRAL_REWARD
	save_game()
	return true


func set_volume(v: float, persist := true) -> void:
	data["settings"]["volume"] = clampf(v, 0.0, 1.0)
	Snd.set_volume(float(data["settings"]["volume"]))
	if persist:
		save_game()


func set_muted(m: bool) -> void:
	data["settings"]["muted"] = m
	Snd.set_muted(m)
	save_game()


func is_muted() -> bool:
	return bool(data["settings"].get("muted", false))
