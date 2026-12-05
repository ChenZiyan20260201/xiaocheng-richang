extends Node
## 玩家档案：钱、打工记录。钱不进 HUD，只能在住宅/办公室的电脑里查。

var path := "user://profile.cfg"

var money := 0
var earned_total := 0
var jobs_done := 0
var chars_typed := 0
var best_job := 0


func _ready() -> void:
	reload()


## 切换账号：清零后从该账号自己的存档读（每个账号一份，存在本机）
func reload() -> void:
	money = 0
	earned_total = 0
	jobs_done = 0
	chars_typed = 0
	best_job = 0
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


func save_profile() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("wallet", "money", money)
	cfg.set_value("wallet", "earned_total", earned_total)
	cfg.set_value("work", "jobs_done", jobs_done)
	cfg.set_value("work", "chars_typed", chars_typed)
	cfg.set_value("work", "best_job", best_job)
	var dir := path.get_base_dir()
	if dir != "" and dir != "user://":
		DirAccess.make_dir_recursive_absolute(dir)
	cfg.save(path)


## 打工结算：按字数给钱（每字 0.2 元 + 整单奖励，几十个字也就几块钱），结算后立即存档
func pay_job(chars: int, tips: int) -> int:
	if chars <= 0:
		return 0
	var amount: int = int(round(float(chars) * 0.2)) + maxi(tips, 0)
	money += amount
	earned_total += amount
	jobs_done += 1
	chars_typed += chars
	best_job = maxi(best_job, amount)
	save_profile()
	return amount


func spend(amount: int) -> bool:
	if amount <= 0 or money < amount:
		return false
	money -= amount
	save_profile()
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
