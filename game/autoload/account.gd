extends Node
## 账号：官网注册、游戏里登录；账号本身留在本机，进度存云端（每个账号一份）。
## 接口与官网共用：POST /api/login、GET /api/me、GET/PUT /api/save、GET /api/version

const API := "https://xcrc.pages.dev/api"
const PATH := "user://account.cfg"
const PROFILE_DIR := "user://profiles"

signal changed
## 云端存档状态变化（成功/失败），给界面提示用
signal cloud_state(text: String, ok: bool)

var user_name := ""
var token := ""

## 内测通道：输过一次码就存下来，之后这台机器算内测设备（60 天，换码即失效）
var insider_token := ""
var insider_version := ""
var insider_expires := ""


func _ready() -> void:
	load_account()


func load_account() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	user_name = String(cfg.get_value("account", "name", ""))
	token = String(cfg.get_value("account", "token", ""))
	insider_token = String(cfg.get_value("insider", "token", ""))
	insider_version = String(cfg.get_value("insider", "version", ""))
	insider_expires = String(cfg.get_value("insider", "expires", ""))


func save_account() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("account", "name", user_name)
	cfg.set_value("account", "token", token)
	cfg.set_value("account", "saved_at", Time.get_datetime_string_from_system())
	cfg.set_value("insider", "token", insider_token)
	cfg.set_value("insider", "version", insider_version)
	cfg.set_value("insider", "expires", insider_expires)
	cfg.save(PATH)


func is_logged_in() -> bool:
	return user_name != ""


func display_name() -> String:
	return user_name if user_name != "" else "游客"


## 每个账号一份存档；游客继续用老的 profile.cfg
func profile_path() -> String:
	if user_name == "":
		return "user://profile.cfg"
	return "%s/%s.cfg" % [PROFILE_DIR, safe_name(user_name)]


func safe_name(raw: String) -> String:
	var out := ""
	for ch in raw:
		var code := ch.unicode_at(0)
		var keep: bool = (code >= 48 and code <= 57) or (code >= 65 and code <= 90) \
			or (code >= 97 and code <= 122) or (code >= 0x4E00 and code <= 0x9FA5)
		out += ch if keep else "_"
	if out.length() > 24:
		out = out.substr(0, 24)
	return "%s_%s" % [out, raw.md5_text().substr(0, 6)]


## 登录：返回 {"ok": bool, "error": String, "name": String}
func login(who: String, password: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var payload := JSON.stringify({"name": who, "password": password})
	var err := http.request(API + "/login", ["content-type: application/json"],
		HTTPClient.METHOD_POST, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "error": "网络请求发不出去（%d）" % err}
	var res: Array = await http.request_completed
	http.queue_free()
	var result := int(res[0])
	if result != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "error": "连不上账号服务器，检查一下网络"}
	var code := int(res[1])
	var body := (res[3] as PackedByteArray).get_string_from_utf8()
	var data: Variant = JSON.parse_string(body)
	if typeof(data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "服务器返回异常（%d）" % code}
	var info: Dictionary = data
	if not bool(info.get("ok", false)):
		return {"ok": false, "error": String(info.get("error", "登录失败（%d）" % code))}
	user_name = String(info.get("name", who))
	token = String(info.get("token", ""))
	save_account()
	changed.emit()
	return {"ok": true, "name": user_name, "error": ""}


## 校验本机保存的登录态是否还有效（登录过期就退回游客）
func verify() -> bool:
	if token == "":
		return false
	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var err := http.request(API + "/me", ["authorization: Bearer %s" % token],
		HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		return false
	var res: Array = await http.request_completed
	http.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return false
	var body := (res[3] as PackedByteArray).get_string_from_utf8()
	var data: Variant = JSON.parse_string(body)
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var info: Dictionary = data
	if not bool(info.get("ok", false)):
		logout()
		return false
	return true


func logout() -> void:
	user_name = ""
	token = ""
	save_account()
	changed.emit()


# ---------------- 通用请求 ----------------
## 发一个 JSON 请求，返回 {ok, code, data, error}
func _request_json(method: int, path: String, payload: Variant = null, timeout := 15.0,
		insider := false) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout
	add_child(http)
	var headers := PackedStringArray(["content-type: application/json"])
	if token != "":
		headers.append("authorization: Bearer %s" % token)
	if insider and insider_token != "":
		headers.append("x-insider: %s" % insider_token)
	var body := "" if payload == null else JSON.stringify(payload)
	var err := http.request(API + path, headers, method, body)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0, "data": null, "error": "网络请求发不出去（%d）" % err}
	var res: Array = await http.request_completed
	http.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "code": 0, "data": null, "error": "连不上服务器，检查一下网络"}
	var code := int(res[1])
	var text := (res[3] as PackedByteArray).get_string_from_utf8()
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return {"ok": false, "code": code, "data": null, "error": "服务器返回异常（%d）" % code}
	var info: Dictionary = data
	if not bool(info.get("ok", false)):
		return {"ok": false, "code": code, "data": info,
			"error": String(info.get("error", "请求失败（%d）" % code))}
	return {"ok": true, "code": code, "data": info, "error": ""}


# ---------------- 内测通道 ----------------

func has_insider() -> bool:
	return insider_token != ""


func insider_clear() -> void:
	insider_token = ""
	insider_version = ""
	insider_expires = ""
	save_account()
	changed.emit()


## 输码换凭证：{ok, build, expires_at, error}
func insider_redeem(code: String) -> Dictionary:
	var res: Dictionary = await _request_json(HTTPClient.METHOD_POST, "/insider/redeem",
		{"code": code}, 15.0)
	if not bool(res.get("ok", false)):
		return {"ok": false, "error": String(res.get("error", "内测码不对"))}
	var info: Dictionary = res["data"]
	insider_token = String(info.get("token", ""))
	insider_expires = String(info.get("expires_at", ""))
	var build: Dictionary = info.get("build", {}) if info.get("build") is Dictionary else {}
	insider_version = String(build.get("version", ""))
	save_account()
	changed.emit()
	return {"ok": true, "build": build, "expires_at": insider_expires, "error": ""}


## 带凭证读内测版信息：{ok, build, weekly, code_expires, error}
func insider_latest() -> Dictionary:
	if not has_insider():
		return {"ok": false, "error": "还没输内测码"}
	var res: Dictionary = await _request_json(HTTPClient.METHOD_GET, "/insider/latest",
		null, 12.0, true)
	if not bool(res.get("ok", false)):
		# 码被换掉 / 通道关了，本地凭证也没用了
		if int(res.get("code", 0)) == 403:
			insider_clear()
		return {"ok": false, "error": String(res.get("error", "内测凭证已失效"))}
	var info: Dictionary = res["data"]
	var build: Dictionary = info.get("build", {}) if info.get("build") is Dictionary else {}
	insider_version = String(build.get("version", insider_version))
	save_account()
	return {
		"ok": true,
		"build": build,
		"weekly": info.get("weekly", {}),
		"code_expires": String(info.get("code_expires", "")),
		"error": "",
	}


## 检查更新：拿站点上最新版本号，和本机比
func check_update() -> Dictionary:
	var res: Dictionary = await _request_json(HTTPClient.METHOD_GET, "/version", null, 10.0)
	if not bool(res.get("ok", false)):
		return {"ok": false, "error": String(res.get("error", "检查更新失败")), "newer": false}
	var info: Dictionary = res["data"]
	var latest := String(info.get("latest", ""))
	var mine := String(ProjectSettings.get_setting("application/config/version", ""))
	var notes: Array = []
	if info.get("notes") is Array:
		notes = info["notes"]
	var out := {
		"ok": true,
		"newer": _newer(latest, mine),
		"latest": latest,
		"mine": mine,
		"title": String(info.get("title", "")),
		"notes": notes,
		"insider": false,
		"insider_version": "",
		"insider_url": "",
		"error": "",
	}

	# 内测设备：内测包比正式版新就优先推内测版
	if has_insider():
		var ins: Dictionary = await insider_latest()
		if bool(ins.get("ok", false)):
			var build: Dictionary = ins.get("build", {})
			var ver := String(build.get("version", ""))
			out["insider"] = true
			out["insider_version"] = ver
			var files: Dictionary = build.get("files", {}) if build.get("files") is Dictionary else {}
			var win: Dictionary = files.get("windows", {}) if files.get("windows") is Dictionary else {}
			var rel := String(win.get("url", ""))
			if rel != "":
				out["insider_url"] = "https://xcrc.pages.dev" + rel
			if ver != "" and _newer(ver, mine):
				out["newer"] = true
				out["latest"] = ver
				if build.get("notes") is Array:
					out["notes"] = build["notes"]
				out["title"] = "内测版"
	return out


## 简单比较 x.y.z，latest 比 mine 新就返回 true
func _newer(latest: String, mine: String) -> bool:
	var a := latest.split(".")
	var b := mine.split(".")
	for i in maxi(a.size(), b.size()):
		var x := int(a[i]) if i < a.size() else 0
		var y := int(b[i]) if i < b.size() else 0
		if x > y:
			return true
		if x < y:
			return false
	return false


## 拉云端存档：{ok, empty, save, error}
func cloud_pull() -> Dictionary:
	if not is_logged_in():
		return {"ok": false, "empty": true, "save": null, "error": "没有登录"}
	var res: Dictionary = await _request_json(HTTPClient.METHOD_GET, "/save", null, 15.0)
	if not bool(res.get("ok", false)):
		cloud_state.emit(String(res.get("error", "读取云端存档失败")), false)
		return {"ok": false, "empty": true, "save": null, "error": String(res.get("error", ""))}
	var info: Dictionary = res["data"]
	var save: Variant = info.get("save", null)
	return {"ok": true, "empty": bool(info.get("empty", save == null)),
		"save": save, "error": ""}


## 推云端存档：payload 由 Profile 组装；base_rev 是本地记着的云端版本号
## 带版本号过去，云端发现比自己记的新，就会 409 + 把最新那份还回来（conflict）
func cloud_push(payload: Dictionary, version: String, base_rev: int = -1) -> Dictionary:
	if not is_logged_in():
		return {"ok": false, "error": "没有登录"}
	var body := {"data": payload, "version": version,
		"updated_at": String(payload.get("updated_at", ""))}
	if base_rev >= 0:
		body["base_rev"] = base_rev
	var res: Dictionary = await _request_json(HTTPClient.METHOD_PUT, "/save", body, 20.0)
	if not bool(res.get("ok", false)):
		var info: Variant = res.get("data", null)
		if res.get("code", 0) == 409 and info is Dictionary and bool(info.get("conflict", false)):
			cloud_state.emit("云端有更新的存档", true)
			return {"ok": false, "conflict": true, "save": info.get("save", null),
				"rev": int(info.get("rev", 0)), "error": String(info.get("error", ""))}
		cloud_state.emit("云端保存失败：%s" % String(res.get("error", "")), false)
		return {"ok": false, "error": String(res.get("error", ""))}
	cloud_state.emit("已保存到云端", true)
	return {"ok": true, "rev": int(res["data"].get("rev", -1)), "error": ""}
