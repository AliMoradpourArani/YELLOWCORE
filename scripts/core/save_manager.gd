extends Node
## Local persistence + permanent progression. Validates every loaded value.

const PATH := "user://yellowcore_save.json"

var data: Dictionary = {}


func _ready() -> void:
	load_game()


static func defaults() -> Dictionary:
	return {
		"version": 2,
		"scrap": 0,
		"perm": {"damage": 0, "range": 0, "rate": 0, "hp": 0, "charge": 0, "regen": 0},
		"speed_unlocked": false,
		"checkpoint": 0,
		"cards": {"barrel": 0, "lens": 0, "capacitor": 0},
		"best_scores": [0, 0, 0, 0],
		"settings": {"volume": 0.8, "muted": false, "speed": 1.0},
		"player_name": "بازیکن",
		"name_confirmed": false,
		"last_submitted": 0,
	}


static func is_valid_name(n: String) -> bool:
	var s := n.strip_edges()
	if s.is_empty() or s.length() > 24:
		return false
	for i in s.length():
		var code := s.unicode_at(i)
		if code < 32 and code != 9:
			return false
	return true


func load_game() -> void:
	data = defaults()
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	_merge(parsed)


func _merge(src: Dictionary) -> void:
	data["scrap"] = maxi(0, _as_int(src.get("scrap", 0)))
	data["speed_unlocked"] = bool(src.get("speed_unlocked", false))
	data["checkpoint"] = clampi(_as_int(src.get("checkpoint", 0)), 0, 4)
	var loaded_name := str(src.get("player_name", "بازیکن")).strip_edges().left(24)
	data["player_name"] = loaded_name if loaded_name != "" else "بازیکن"
	data["name_confirmed"] = bool(src.get("name_confirmed", src.has("player_name") and loaded_name != ""))
	data["last_submitted"] = maxi(0, _as_int(src.get("last_submitted", 0)))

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
	if not spend_scrap(Balance.perm_cost(lvl)):
		return false
	data["perm"][stat] = lvl + 1
	save_game()
	return true


# --- cards -----------------------------------------------------------------
func card_level(id: String) -> int:
	return int(data["cards"].get(id, 0))


func upgrade_card(id: String) -> void:
	data["cards"][id] = clampi(card_level(id) + 1, 0, Balance.CARD_MAX)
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
