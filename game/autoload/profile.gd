extends Node
## 玩家档案：钱、打工记录、上次站位。
## 登录后进度跟账号走：云端存一份（每个账号一份），本机也留一份缓存，断网照常玩。

var path := "user://profile.cfg"

var money := 0

## 上次收工时站在哪儿（接着玩）
var last_pos := Vector3.ZERO
var last_yaw := 0.0
var last_zone := ""
var has_last := false
var _dirty := false
var _flush := 0.0
var earned_total := 0
## 待发工资：打工赚的先记在这儿，按分钟发放，每分钟最多到账 ¥1
var wage_pool := 0.0
var _wage_timer := 0.0
const WAGE_PERIOD := 60.0
const WAGE_MAX := 600.0
## 房产：买了哪一套（0 = 没买）
var house_floor := 0
var house_unit := 0
var house_price := 0

var jobs_done := 0
var chars_typed := 0
var best_job := 0

## 本机存档时间（ISO，UTC），用来和云端比新旧
var saved_at := ""
## 本地记着的云端存档版本号：后台改一次、游戏推一次都会 +1，数字大的是新的
var cloud_rev := 0
## 云端同步状态
var cloud_busy := false
var cloud_text := ""
var cloud_ok := true
var _push_wait := -1.0
const PUSH_DELAY := 5.0


func _ready() -> void:
	reload()


func _process(delta: float) -> void:
	if _dirty:
		_flush += delta
		if _flush >= 4.0:
			_flush = 0.0
			_dirty = false
			save_profile()
			_queue_push()
	# 工资发放：池子里有钱，每满 60 秒到账 ¥1（上限就是 1 元/分钟）
	if wage_pool >= 1.0:
		_wage_timer += delta
		while _wage_timer >= WAGE_PERIOD and wage_pool >= 1.0:
			_wage_timer -= WAGE_PERIOD
			wage_pool = maxf(wage_pool - 1.0, 0.0)
			money += 1
			earned_total += 1
			_dirty = true
			save_profile()
			_queue_push()
	else:
		_wage_timer = 0.0
	if _push_wait >= 0.0:
		_push_wait -= delta
		if _push_wait < 0.0:
			_push_wait = -1.0
			push_cloud()


## 买房：钱够就扣款记档，返回是否成交
func buy_house(floor_no: int, unit_no: int, price: int) -> bool:
	if house_floor > 0 or price <= 0 or money < price:
		return false
	money -= price
	house_floor = floor_no
	house_unit = unit_no
	house_price = price
	_dirty = true
	save_profile()
	_queue_push()
	return true


func has_house() -> bool:
	return house_floor > 0


func house_text() -> String:
	if house_floor <= 0:
		return "还没买房"
	return "云栖里 %dF · %d0%d" % [house_floor, house_floor, house_unit]


## 记下当前站位（只记站得稳的地方）
func note_last(pos: Vector3, yaw: float, zone: String) -> void:
	last_pos = pos
	last_yaw = yaw
	last_zone = zone
	has_last = true
	_dirty = true


## 切换账号：清零后从该账号自己的本机缓存读，登录态下再去云端对齐
func reload() -> void:
	money = 0
	earned_total = 0
	jobs_done = 0
	chars_typed = 0
	best_job = 0
	house_floor = 0
	house_unit = 0
	house_price = 0
	wage_pool = 0.0
	_wage_timer = 0.0
	last_pos = Vector3.ZERO
	last_yaw = 0.0
	last_zone = ""
	has_last = false
	_dirty = false
	saved_at = ""
	cloud_rev = 0
	cloud_text = ""
	cloud_ok = true
	_push_wait = -1.0
	var acc := get_node_or_null("/root/Account")
	path = String(acc.profile_path()) if acc != null else "user://profile.cfg"
	load_profile()


func load_profile() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	money = maxi(int(cfg.get_value("wallet", "money", money)), 0)
	earned_total = maxi(int(cfg.get_value("wallet", "earned_total", earned_total)), 0)
	jobs_done = maxi(int(cfg.get_value("work", "jobs_done", jobs_done)), 0)
	chars_typed = maxi(int(cfg.get_value("work", "chars_typed", chars_typed)), 0)
	best_job = maxi(int(cfg.get_value("work", "best_job", best_job)), 0)
	wage_pool = maxf(float(cfg.get_value("work", "wage_pool", wage_pool)), 0.0)
	house_floor = maxi(int(cfg.get_value("home", "floor", 0)), 0)
	house_unit = maxi(int(cfg.get_value("home", "unit", 0)), 0)
	house_price = maxi(int(cfg.get_value("home", "price", 0)), 0)
	has_last = bool(cfg.get_value("last", "valid", false))
	last_pos = cfg.get_value("last", "pos", Vector3.ZERO)
	last_yaw = float(cfg.get_value("last", "yaw", 0.0))
	last_zone = String(cfg.get_value("last", "zone", ""))
	saved_at = String(cfg.get_value("meta", "saved_at", ""))
	cloud_rev = int(cfg.get_value("meta", "cloud_rev", 0))


func save_profile() -> void:
	saved_at = Time.get_datetime_string_from_system(true) + "Z"
	var cfg := ConfigFile.new()
	cfg.set_value("wallet", "money", money)
	cfg.set_value("wallet", "earned_total", earned_total)
	cfg.set_value("work", "jobs_done", jobs_done)
	cfg.set_value("work", "chars_typed", chars_typed)
	cfg.set_value("work", "best_job", best_job)
	cfg.set_value("work", "wage_pool", snappedf(wage_pool, 0.01))
	cfg.set_value("home", "floor", house_floor)
	cfg.set_value("home", "unit", house_unit)
	cfg.set_value("home", "price", house_price)
	cfg.set_value("last", "valid", has_last)
	if has_last:
		cfg.set_value("last", "pos", last_pos)
		cfg.set_value("last", "yaw", last_yaw)
		cfg.set_value("last", "zone", last_zone)
	cfg.set_value("meta", "saved_at", saved_at)
	cfg.set_value("meta", "cloud_rev", cloud_rev)
	cfg.set_value("meta", "name", _account_name())
	var dir := path.get_base_dir()
	if dir != "" and dir != "user://":
		DirAccess.make_dir_recursive_absolute(dir)
	cfg.save(path)


func _account_name() -> String:
	var acc := get_node_or_null("/root/Account")
	return String(acc.user_name) if acc != null else ""


# ---------------- 云端存档 ----------------

func to_dict() -> Dictionary:
	return {
		"money": money,
		"earned_total": earned_total,
		"jobs_done": jobs_done,
		"chars_typed": chars_typed,
		"best_job": best_job,
		"wage_pool": snappedf(wage_pool, 0.01),
		"house": {
			"floor": house_floor,
			"unit": house_unit,
			"price": house_price,
		},
		"last": {
			"valid": has_last,
			"x": last_pos.x, "y": last_pos.y, "z": last_pos.z,
			"yaw": last_yaw,
			"zone": last_zone,
		},
		"updated_at": saved_at,
		"version": String(ProjectSettings.get_setting("application/config/version", "")),
	}


func apply_dict(data: Dictionary) -> void:
	money = maxi(int(data.get("money", 0)), 0)
	earned_total = maxi(int(data.get("earned_total", 0)), 0)
	jobs_done = maxi(int(data.get("jobs_done", 0)), 0)
	chars_typed = maxi(int(data.get("chars_typed", 0)), 0)
	best_job = maxi(int(data.get("best_job", 0)), 0)
	wage_pool = maxf(float(data.get("wage_pool", 0.0)), 0.0)
	var home_data: Dictionary = data.get("house", {}) if data.get("house") is Dictionary else {}
	house_floor = maxi(int(home_data.get("floor", 0)), 0)
	house_unit = maxi(int(home_data.get("unit", 0)), 0)
	house_price = maxi(int(home_data.get("price", 0)), 0)
	var last: Dictionary = data.get("last", {}) if data.get("last") is Dictionary else {}
	has_last = bool(last.get("valid", false))
	last_pos = Vector3(float(last.get("x", 0.0)), float(last.get("y", 0.0)), float(last.get("z", 0.0)))
	last_yaw = float(last.get("yaw", 0.0))
	last_zone = String(last.get("zone", ""))
	_dirty = false


## 登录 / 登录后对齐：云端更新就用云端，本机更新（或云端还没有）就上传
func sync_cloud() -> Dictionary:
	var acc := get_node_or_null("/root/Account")
	if acc == null or not acc.is_logged_in():
		return {"ok": false, "action": "none", "error": "没有登录"}
	if cloud_busy:
		return {"ok": false, "action": "busy", "error": "正在同步"}
	cloud_busy = true
	_set_cloud_text("正在读取云端存档…", true)
	var pulled: Dictionary = await acc.cloud_pull()
	if not bool(pulled.get("ok", false)):
		cloud_busy = false
		_set_cloud_text("云端存档读取失败，先用本机存档", false)
		return {"ok": false, "action": "none", "error": String(pulled.get("error", ""))}

	var save: Variant = pulled.get("save", null)
	var data: Dictionary = {}
	if save is Dictionary and save.get("data") is Dictionary:
		data = save["data"]
		var cloud_at := String(save.get("updated_at", ""))
		var server_rev := int(save.get("rev", 0))
		# 版本号优先：后台改过（或别的设备推过）就是新的，直接换成本机存档
		var newer: bool = server_rev > cloud_rev
		# 老存档没有版本号时，退回按时间比
		if not newer and server_rev == cloud_rev and _epoch(cloud_at) > _epoch(saved_at):
			newer = true
		if not data.is_empty() and newer:
			apply_dict(data)
			cloud_rev = server_rev
			save_profile()
			cloud_busy = false
			_set_cloud_text("已从云端读取「%s」的进度" % String(acc.user_name), true)
			return {"ok": true, "action": "pulled", "error": ""}

	# 云端没有，或本机更新：把本机这份传上去
	var ver := String(ProjectSettings.get_setting("application/config/version", ""))
	var pushed: Dictionary = await acc.cloud_push(to_dict(), ver, cloud_rev)
	if bool(pushed.get("conflict", false)):
		# 推的时候云端已经变了（多半是后台刚改完），以云端为准
		var changed: bool = _apply_remote(pushed.get("save", null), int(pushed.get("rev", 0)))
		cloud_busy = false
		if changed:
			_set_cloud_text("云端有更新的存档，已换成云端那份", true)
			return {"ok": true, "action": "pulled", "error": ""}
	cloud_busy = false
	if bool(pushed.get("ok", false)):
		if int(pushed.get("rev", -1)) >= 0:
			cloud_rev = int(pushed.get("rev", cloud_rev))
			save_profile()
		_set_cloud_text("进度已存到云端（%s）" % String(acc.user_name), true)
		return {"ok": true, "action": "pushed", "error": ""}
	_set_cloud_text("云端保存失败，先存本机", false)
	return {"ok": false, "action": "none", "error": String(pushed.get("error", ""))}


## 把云端那份原样写进本机（不看时间、不看版本），用于「以云端为准」
func _apply_remote(save: Variant, rev: int) -> bool:
	if not (save is Dictionary) or not (save.get("data") is Dictionary):
		return false
	var data: Dictionary = save["data"]
	if data.is_empty():
		return false
	apply_dict(data)
	cloud_rev = maxi(rev, int(save.get("rev", 0)))
	save_profile()
	return true


## 手动「从云端覆盖本机」：按钮用，返回是否成功
func force_pull_cloud() -> Dictionary:
	var acc := get_node_or_null("/root/Account")
	if acc == null or not acc.is_logged_in():
		return {"ok": false, "error": "没有登录"}
	if cloud_busy:
		return {"ok": false, "error": "正在同步"}
	cloud_busy = true
	var pulled: Dictionary = await acc.cloud_pull()
	if not bool(pulled.get("ok", false)):
		cloud_busy = false
		_set_cloud_text(String(pulled.get("error", "读取云端存档失败")), false)
		return {"ok": false, "error": String(pulled.get("error", ""))}
	var save: Variant = pulled.get("save", null)
	var rev := 0 if not (save is Dictionary) else int(save.get("rev", 0))
	var ok: bool = _apply_remote(save, rev)
	cloud_busy = false
	if not ok:
		_set_cloud_text("云端还没有存档，先在本机玩一会儿再同步", false)
		return {"ok": false, "error": "云端没有存档"}
	_set_cloud_text("已用云端存档覆盖本机", true)
	return {"ok": true, "error": ""}


## 后台推一次（不阻塞游戏）；没有登录就直接跳过
func push_cloud() -> Dictionary:
	var acc := get_node_or_null("/root/Account")
	if acc == null or not acc.is_logged_in():
		return {"ok": false, "error": "没有登录"}
	if cloud_busy:
		_push_wait = PUSH_DELAY
		return {"ok": false, "error": "正在同步"}
	cloud_busy = true
	var res: Dictionary = await acc.cloud_push(to_dict(), String(ProjectSettings.get_setting("application/config/version", "")), cloud_rev)
	cloud_busy = false
	if bool(res.get("conflict", false)):
		var changed: bool = _apply_remote(res.get("save", null), int(res.get("rev", 0)))
		if changed:
			_set_cloud_text("云端有更新的存档，已换成云端那份", true)
			return {"ok": true, "action": "pulled"}
		return {"ok": false, "error": "云端有更新的存档"}
	if bool(res.get("ok", false)):
		if int(res.get("rev", -1)) >= 0:
			cloud_rev = int(res.get("rev", cloud_rev))
			save_profile()
		_set_cloud_text("已保存到云端 · %s" % _clock_text(), true)
	else:
		_set_cloud_text("云端保存失败，存档在本机", false)
	return res


func _queue_push() -> void:
	var acc := get_node_or_null("/root/Account")
	if acc == null or not acc.is_logged_in():
		return
	_push_wait = PUSH_DELAY


func _set_cloud_text(text: String, ok: bool) -> void:
	cloud_text = text
	cloud_ok = ok


func _clock_text() -> String:
	var t := Time.get_time_dict_from_system()
	return "%02d:%02d" % [int(t["hour"]), int(t["minute"])]


## "2026-12-05T09:30:00.000Z" / "2026-12-05 09:30:00" 都能算成秒
func _epoch(iso: String) -> int:
	var s := iso.strip_edges()
	if s == "":
		return 0
	s = s.replace("T", " ")
	if s.ends_with("Z"):
		s = s.substr(0, s.length() - 1)
	if s.contains("."):
		s = s.split(".")[0]
	if s.length() > 19:
		s = s.substr(0, 19)
	return int(Time.get_unix_time_from_datetime_string(s))


## 打工结算：按字数给钱（每字 0.2 元 + 整单奖励），结算后立即存档并同步云端
func pay_job(chars: int, tips: int) -> float:
	if chars <= 0:
		return 0.0
	var amount: float = snappedf(float(chars) * 0.02 + float(maxi(tips, 0)) * 0.1, 0.1)
	return add_wage(amount, chars)


## 把一笔工资放进待发池：不会立刻进余额，按 1 元/分钟发放
func add_wage(amount: float, chars: int = 0) -> float:
	if amount <= 0.0:
		return 0.0
	wage_pool = minf(wage_pool + amount, WAGE_MAX)
	jobs_done += 1
	chars_typed += chars
	best_job = maxi(best_job, int(round(amount * 10.0)))
	save_profile()
	_queue_push()
	return amount


## 其它小活（清点、算账、手速）的结算：金额由玩法自己算好再进来
func pay_flat(amount: float, jobs: int = 1) -> float:
	if amount <= 0.0:
		return 0.0
	wage_pool = minf(wage_pool + amount, WAGE_MAX)
	jobs_done += maxi(jobs, 1)
	best_job = maxi(best_job, int(round(amount * 10.0)))
	save_profile()
	_queue_push()
	return amount


## 待发工资还剩多少，给界面显示用
func wage_text() -> String:
	return "¥%.1f" % wage_pool


func spend(amount: int) -> bool:
	if amount <= 0 or money < amount:
		return false
	money -= amount
	save_profile()
	_queue_push()
	return true


func money_text() -> String:
	return "¥ %s" % _thousands(money)


func _thousands(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var n := s.length()
	for i in n:
		out += s[i]
		var left := n - i - 1
		if left > 0 and left % 3 == 0:
			out += ","
	return ("-" if v < 0 else "") + out
