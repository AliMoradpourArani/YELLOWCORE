extends Node
## Leaderboard & Referral Invite service. Local-first: works offline and
## hardens all remote HTTP payloads, authentication headers, rate limits,
## and ?ref=CODE invite handling when an ArvanCloud Edge endpoint is connected.

const ENDPOINT := "https://yellowcore-api.arvanedge.ir"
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

signal updated

var remote: Array = []
var fetched_at := -1.0
var last_error := ""
var busy := false

var _http: HTTPRequest
var _pending := ""
var _pending_submit_score := -1
var _queue: Array = []
var _last_submit_t := -100.0
var _last_refresh_t := -100.0


func _ready() -> void:
	_load_cache()
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	_http.body_size_limit = MAX_BODY_BYTES
	add_child(_http)
	_http.request_completed.connect(_on_http_done)
	call_deferred("_startup_sync")


func _startup_sync() -> void:
	_check_launch_referral()
	if Save != null and Save.test_mode:
		return
	if is_online():
		refresh()
		sync_referrals()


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


func _enqueue(mode: String, url: String, method := HTTPClient.METHOD_GET, body := "", submit_score := -1) -> bool:
	if Save != null and Save.test_mode:
		return false
	if not is_online() or _http == null:
		return false
	for item in _queue:
		if str(item.get("mode", "")) == mode and mode in ["list", "ref_sync"]:
			return true
	_queue.append({"mode": mode, "url": url, "method": method, "body": body, "submit_score": submit_score})
	_drain_queue()
	return true


func _drain_queue() -> void:
	if busy or _queue.is_empty() or _http == null:
		return
	var next_req: Dictionary = _queue.pop_front()
	busy = true
	_pending = str(next_req.get("mode", ""))
	_pending_submit_score = int(next_req.get("submit_score", -1))
	var err := _http.request(
		str(next_req.get("url", "")),
		_auth_headers(),
		int(next_req.get("method", HTTPClient.METHOD_GET)),
		str(next_req.get("body", ""))
	)
	if err != OK:
		busy = false
		_pending = ""
		_pending_submit_score = -1
		last_error = "request_failed"
		updated.emit()
		_drain_queue()


func claim_referral(code: String) -> bool:
	var clean := code.strip_edges().to_upper()
	if not is_valid_invite_code(clean):
		return false
	if not Save.record_referred_by(clean):
		return false
	if is_online():
		var body := JSON.stringify({
			"ref": clean,
			"joiner_code": Save.invite_code(),
		})
		_enqueue("ref_claim", ENDPOINT + "/referral/claim", HTTPClient.METHOD_POST, body)
	return true


func award_joined_friend(friend_code: String) -> bool:
	if not is_valid_invite_code(friend_code):
		return false
	return Save.apply_referral_reward(friend_code)


func sync_referrals() -> bool:
	if not is_online():
		return false
	return _enqueue("ref_sync", ENDPOINT + "/referral/status", HTTPClient.METHOD_GET)


func _auth_headers() -> PackedStringArray:
	return PackedStringArray([
		"Content-Type: application/json",
		"X-Invite-Code: %s" % Save.invite_code(),
		"X-Client-Token: %s" % Save.client_token(),
	])


func entries() -> Array:
	var list: Array = []
	var my_code := Save.invite_code()
	var remote_added := 0
	for row in remote:
		var row_code := str(row[2]) if row.size() >= 3 else ""
		if row_code != "" and row_code == my_code:
			continue
		list.append({"name": str(row[0]), "score": int(row[1]), "me": false})
		remote_added += 1
	if not is_online() or remote_added == 0:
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


## Called at the end of a stage or rename; validates payload & enforces client cooldown.
func submit_if_better(score: int, force := false) -> void:
	if not is_online():
		return
	var bounded := clampi(score, 0, MAX_SCORE)
	if not force and bounded <= int(Save.data.get("last_submitted", 0)):
		return
	var now := Time.get_unix_time_from_system()
	if not force and now - _last_submit_t < SUBMIT_COOLDOWN:
		return
	_last_submit_t = now
	var body := JSON.stringify({
		"name": Save.sanitize_name(str(Save.data.get("player_name", "بازیکن"))),
		"score": bounded,
		"code": Save.invite_code(),
		"ts": int(now),
	})
	_enqueue("submit", ENDPOINT + "/score", HTTPClient.METHOD_POST, body, bounded)


func refresh(force := false) -> bool:
	if not is_online():
		fetched_at = Time.get_unix_time_from_system()
		last_error = ""
		return true
	var now := Time.get_unix_time_from_system()
	if force and now - _last_refresh_t < REFRESH_COOLDOWN:
		return false
	if not force and fetched_at > 0.0 and now - fetched_at < CACHE_TTL:
		return true
	_last_refresh_t = now
	last_error = ""
	return _enqueue("list", ENDPOINT + "/top", HTTPClient.METHOD_GET)


func _on_http_done(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var mode := _pending
	var submit_score := _pending_submit_score
	_pending = ""
	_pending_submit_score = -1
	busy = false
	if response_code != 200:
		last_error = "http_%d" % response_code
		updated.emit()
		_drain_queue()
		return
	if body.size() > MAX_BODY_BYTES:
		last_error = "payload_too_large"
		updated.emit()
		_drain_queue()
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		last_error = "bad_payload"
		updated.emit()
		_drain_queue()
		return
	last_error = ""
	if mode == "submit":
		if submit_score > int(Save.data.get("last_submitted", 0)):
			Save.data["last_submitted"] = submit_score
			Save.save_game()
		_enqueue("list", ENDPOINT + "/top", HTTPClient.METHOD_GET)
		_drain_queue()
		return
	if mode == "ref_claim":
		updated.emit()
		_drain_queue()
		return
	if mode == "ref_sync":
		var friends: Variant = parsed.get("joined_friends", [])
		if typeof(friends) == TYPE_ARRAY:
			for fc in friends:
				award_joined_friend(str(fc))
		updated.emit()
		_drain_queue()
		return
	if typeof(parsed.get("entries")) != TYPE_ARRAY:
		last_error = "bad_payload"
		updated.emit()
		_drain_queue()
		return
	remote.clear()
	for row in parsed["entries"]:
		if typeof(row) == TYPE_DICTIONARY and row.has("name") and row.has("score"):
			var safe_name := Save.sanitize_name(str(row["name"]))
			if safe_name != "":
				var code := str(row.get("code", "")).strip_edges().to_upper()
				remote.append([safe_name, clampi(int(row["score"]), 0, MAX_SCORE), code])
		if remote.size() >= 100:
			break
	fetched_at = Time.get_unix_time_from_system()
	_save_cache()
	updated.emit()
	_drain_queue()


func _save_cache() -> void:
	var packed := []
	for row in remote:
		var item := {"name": str(row[0]), "score": int(row[1])}
		if row.size() >= 3 and str(row[2]) != "":
			item["code"] = str(row[2])
		packed.append(item)
	var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"entries": packed}))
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
				var code := str(row.get("code", "")).strip_edges().to_upper()
				remote.append([safe_name, clampi(int(row["score"]), 0, MAX_SCORE), code])
		if remote.size() >= 100:
			break
