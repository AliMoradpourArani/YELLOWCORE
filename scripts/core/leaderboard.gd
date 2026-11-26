extends Node
## Leaderboard & Referral Invite service. Local-first: works offline and
## hardens all remote HTTP payloads, authentication headers, rate limits,
## and ?ref=CODE invite handling when an ArvanCloud Edge endpoint is connected.

const ENDPOINT := ""
const PUBLIC_URL := "https://yellowcore.arvanedge.ir"
const CACHE_PATH := "user://leaderboard_cache.json"
const CACHE_TTL := 120.0
const SUBMIT_COOLDOWN := 8.0
const REFRESH_COOLDOWN := 5.0
const MAX_BODY_BYTES := 262144
const MAX_SCORE := 10000000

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
var _last_submit_t := -100.0
var _last_refresh_t := -100.0


func _ready() -> void:
	_load_cache()
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	_http.body_size_limit = MAX_BODY_BYTES
	add_child(_http)
	_http.request_completed.connect(_on_http_done)
	call_deferred("_check_launch_referral")


func is_online() -> bool:
	return ENDPOINT != "" and (ENDPOINT.begins_with("https://") or ENDPOINT.begins_with("http://localhost") or ENDPOINT.begins_with("http://127.0.0.1"))


static func is_valid_invite_code(code: String) -> bool:
	var c := code.strip_edges().to_upper()
	if not c.begins_with("YC-") or c.length() < 6 or c.length() > 12:
		return false
	for i in range(3, c.length()):
		var ch := c.unicode_at(i)
		var is_digit := ch >= 48 and ch <= 57
		var is_alpha := ch >= 65 and ch <= 90
		if not is_digit and not is_alpha:
			return false
	return true


func share_payload(score: int) -> Dictionary:
	var code := Save.invite_code()
	var origin := PUBLIC_URL
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var js := Engine.get_singleton("JavaScriptBridge")
		var js_origin: Variant = js.call("eval", "window.location.origin", true)
		if typeof(js_origin) == TYPE_STRING and str(js_origin).begins_with("http"):
			origin = str(js_origin)
	var link := "%s/?ref=%s" % [origin, code]
	var score_txt := UIKit.money(maxi(0, score))
	var msg := "من در بازی «هستهٔ زرد» امتیاز %s گرفتم! با لینک دعوت من وارد شو (با ورودت ۵۰ اعتبار هدیه می‌گیرم):\n%s" % [score_txt, link]
	return {"code": code, "url": link, "text": msg}


func copy_share(score: int) -> Dictionary:
	var payload := share_payload(score)
	var txt := str(payload["text"])
	DisplayServer.clipboard_set(txt)
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var js := Engine.get_singleton("JavaScriptBridge")
		var escaped := JSON.stringify(txt)
		js.call("eval", "if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(%s).catch(()=>{});}" % escaped, true)
	return payload


func native_share(score: int) -> Dictionary:
	var payload := copy_share(score)
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var js := Engine.get_singleton("JavaScriptBridge")
		var share_obj := JSON.stringify({
			"title": "هستهٔ زرد — رکورد نبرد!",
			"text": str(payload["text"]),
			"url": str(payload["url"]),
		})
		# Triggers native share sheet on Windows Edge/Chrome, iOS Safari, and Android browsers.
		js.call("eval", "if(navigator.share){navigator.share(%s).catch(()=>{});}" % share_obj, true)
	return payload


func _check_launch_referral() -> void:
	var ref := ""
	for arg in OS.get_cmdline_user_args():
		if str(arg).begins_with("--ref="):
			ref = str(arg).substr(6)
			break
	if ref == "" and OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var js := Engine.get_singleton("JavaScriptBridge")
		var val: Variant = js.call("eval", "new URLSearchParams(window.location.search).get('ref') || ''", true)
		if typeof(val) == TYPE_STRING:
			ref = str(val)
	if ref != "":
		claim_referral(ref)


func claim_referral(code: String) -> bool:
	var clean := code.strip_edges().to_upper()
	if not is_valid_invite_code(clean):
		return false
	if not Save.record_referred_by(clean):
		return false
	if is_online() and not busy:
		busy = true
		_pending = "ref_claim"
		var body := JSON.stringify({
			"ref": clean,
			"joiner_code": Save.invite_code(),
		})
		_http.request(ENDPOINT + "/referral/claim", _auth_headers(), HTTPClient.METHOD_POST, body)
	return true


func award_joined_friend(friend_code: String) -> bool:
	if not is_valid_invite_code(friend_code):
		return false
	return Save.apply_referral_reward(friend_code)


func sync_referrals() -> bool:
	if not is_online() or busy:
		return false
	busy = true
	_pending = "ref_sync"
	var err := _http.request(ENDPOINT + "/referral/status", _auth_headers(), HTTPClient.METHOD_GET)
	if err != OK:
		busy = false
		return false
	return true


func _auth_headers() -> PackedStringArray:
	return PackedStringArray([
		"Content-Type: application/json",
		"X-Invite-Code: %s" % Save.invite_code(),
		"X-Client-Token: %s" % Save.client_token(),
	])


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


## Called at the end of a stage; validates payload & enforces client cooldown.
func submit_if_better(score: int) -> void:
	if not is_online():
		return
	var bounded := clampi(score, 0, MAX_SCORE)
	if bounded <= int(Save.data.get("last_submitted", 0)):
		return
	var now := Time.get_unix_time_from_system()
	if now - _last_submit_t < SUBMIT_COOLDOWN or busy:
		return
	_last_submit_t = now
	Save.data["last_submitted"] = bounded
	Save.save_game()
	var body := JSON.stringify({
		"name": Save.sanitize_name(str(Save.data.get("player_name", "بازیکن"))),
		"score": bounded,
		"code": Save.invite_code(),
		"ts": int(now),
	})
	_http.request(ENDPOINT + "/score", _auth_headers(), HTTPClient.METHOD_POST, body)


func refresh(force := false) -> bool:
	if not is_online():
		fetched_at = Time.get_unix_time_from_system()
		last_error = ""
		return true
	if busy:
		return false
	var now := Time.get_unix_time_from_system()
	if force and now - _last_refresh_t < REFRESH_COOLDOWN:
		return false
	if not force and fetched_at > 0.0 and now - fetched_at < CACHE_TTL:
		return true
	_last_refresh_t = now
	busy = true
	_pending = "list"
	last_error = ""
	var err := _http.request(ENDPOINT + "/top", _auth_headers())
	if err != OK:
		busy = false
		last_error = "request_failed"
		return false
	return true


func _on_http_done(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var mode := _pending
	_pending = ""
	busy = false
	if response_code != 200:
		last_error = "http_%d" % response_code
		return
	if body.size() > MAX_BODY_BYTES:
		last_error = "payload_too_large"
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		last_error = "bad_payload"
		return
	if mode == "ref_sync":
		var friends: Variant = parsed.get("joined_friends", [])
		if typeof(friends) == TYPE_ARRAY:
			for fc in friends:
				award_joined_friend(str(fc))
		return
	if typeof(parsed.get("entries")) != TYPE_ARRAY:
		last_error = "bad_payload"
		return
	remote.clear()
	for row in parsed["entries"]:
		if typeof(row) == TYPE_DICTIONARY and row.has("name") and row.has("score"):
			var safe_name := Save.sanitize_name(str(row["name"]))
			if safe_name != "":
				remote.append([safe_name, clampi(int(row["score"]), 0, MAX_SCORE)])
		if remote.size() >= 100:
			break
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
	if f == null or f.get_length() > MAX_BODY_BYTES:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("entries")) != TYPE_ARRAY:
		return
	for row in parsed["entries"]:
		if typeof(row) == TYPE_DICTIONARY and row.has("name") and row.has("score"):
			var safe_name := Save.sanitize_name(str(row["name"]))
			if safe_name != "":
				remote.append([safe_name, clampi(int(row["score"]), 0, MAX_SCORE)])
		if remote.size() >= 100:
			break
