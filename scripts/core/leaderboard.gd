extends Node
## Leaderboard service. Local-first: works fully offline.
## Set ENDPOINT to a server-side API (never put storage secrets in the client)
## to enable online scores. Offline mode is the default until credentials exist.

const ENDPOINT := ""
const CACHE_PATH := "user://leaderboard_cache.json"
const CACHE_TTL := 120.0

const SEED := [
	["آرش", 11800], ["نیلوفر", 9400], ["سینا", 8600], ["مهسا", 7200],
	["کاوه", 6100], ["رها", 5200], ["پارسا", 4400], ["آوا", 3700],
	["بردیا", 3100], ["ترانه", 2500],
]

var remote: Array = []
var fetched_at := -1.0
var last_error := ""
var busy := false

var _http: HTTPRequest
var _pending := ""


func _ready() -> void:
	_load_cache()
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_http_done)


func is_online() -> bool:
	return ENDPOINT != ""


func entries() -> Array:
	var list: Array = []
	for row in remote:
		list.append({"name": str(row[0]), "score": int(row[1]), "me": false})
	for row in SEED:
		list.append({"name": str(row[0]), "score": int(row[1]), "me": false})
	list.append({"name": str(Save.data.get("player_name", "بازیکن")), "score": Save.total_score(), "me": true})
	list.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	var rank := 1
	for row in list:
		row["rank"] = rank
		rank += 1
	return list


func top(n := 10) -> Array:
	return entries().slice(0, n)


func my_row() -> Dictionary:
	var me := {"name": Save.data.get("player_name", "بازیکن"), "score": Save.total_score(), "me": true, "rank": 1}
	for row in entries():
		if row["me"]:
			return row
	return me


## Called at the end of a stage; only submits when the score improves.
func submit_if_better(score: int) -> void:
	if not is_online():
		return
	if score <= int(Save.data.get("last_submitted", 0)):
		return
	Save.data["last_submitted"] = score
	Save.save_game()
	var body := JSON.stringify({"name": Save.data.get("player_name", "بازیکن"), "score": score})
	var headers := PackedStringArray(["Content-Type: application/json"])
	_http.request(ENDPOINT + "/score", headers, HTTPClient.METHOD_POST, body)


func refresh(force := false) -> bool:
	if not is_online():
		fetched_at = Time.get_unix_time_from_system()
		last_error = ""
		return true
	if busy:
		return false
	if not force and fetched_at > 0.0 and Time.get_unix_time_from_system() - fetched_at < CACHE_TTL:
		return true
	busy = true
	_pending = "list"
	last_error = ""
	var err := _http.request(ENDPOINT + "/top")
	if err != OK:
		busy = false
		last_error = "request_failed"
		return false
	return true


func _on_http_done(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if response_code != 200:
		last_error = "http_%d" % response_code
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("entries")) != TYPE_ARRAY:
		last_error = "bad_payload"
		return
	remote.clear()
	for row in parsed["entries"]:
		if typeof(row) == TYPE_DICTIONARY and row.has("name") and row.has("score"):
			remote.append([str(row["name"]).left(24), maxi(0, int(row["score"]))])
	fetched_at = Time.get_unix_time_from_system()
	_save_cache()


func _save_cache() -> void:
	var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"entries": remote}))
	f.close()


func _load_cache() -> void:
	if not FileAccess.file_exists(CACHE_PATH):
		return
	var f := FileAccess.open(CACHE_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("entries")) != TYPE_ARRAY:
		return
	for row in parsed["entries"]:
		if typeof(row) == TYPE_DICTIONARY and row.has("name") and row.has("score"):
			remote.append([str(row["name"]).left(24), maxi(0, int(row["score"]))])
