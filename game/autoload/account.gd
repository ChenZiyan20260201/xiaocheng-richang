extends Node
## 账号：官网注册、游戏里登录，凭证和存档都留在本机（user://）。
## 接口与官网共用：POST /api/login、GET /api/me

const API := "https://xcrc.pages.dev/api"
const PATH := "user://account.cfg"
const PROFILE_DIR := "user://profiles"

signal changed

var user_name := ""
var token := ""


func _ready() -> void:
	load_account()


func load_account() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	user_name = String(cfg.get_value("account", "name", ""))
	token = String(cfg.get_value("account", "token", ""))


func save_account() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("account", "name", user_name)
	cfg.set_value("account", "token", token)
	cfg.set_value("account", "saved_at", Time.get_datetime_string_from_system())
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
