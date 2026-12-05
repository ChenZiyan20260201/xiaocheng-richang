extends SceneTree
## 云存档 / 检查更新 端到端自检（需要联网）
## CLOUD_USER / CLOUD_PASS 环境变量传测试账号
func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var acc: Node = root.get_node("/root/Account")
	var prof: Node = root.get_node("/root/Profile")
	var who: String = OS.get_environment("CLOUD_USER")
	var pwd: String = OS.get_environment("CLOUD_PASS")
	var r: Dictionary = await acc.login(who, pwd)
	print("LOGIN ", r)
	if not bool(r.get("ok", false)):
		quit()
		return
	prof.reload()
	var s1: Dictionary = await prof.sync_cloud()
	print("SYNC1 ", s1, " | money=", prof.money, " jobs=", prof.jobs_done, " zone=", prof.last_zone)

	prof.money += 7
	prof.save_profile()
	var p: Dictionary = await prof.push_cloud()
	print("PUSH ", p, " | text=", prof.cloud_text)

	var pulled: Dictionary = await acc.cloud_pull()
	var save: Dictionary = pulled.get("save", {})
	print("PULL2 money=", save.get("data", {}).get("money", -1))

	var u: Dictionary = await acc.check_update()
	print("UPDATE newer=", u.get("newer"), " latest=", u.get("latest"), " mine=", u.get("mine"),
		" notes=", (u.get("notes", []) as Array).size())
	quit()
