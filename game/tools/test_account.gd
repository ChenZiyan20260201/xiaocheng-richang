extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var acc := root.get_node_or_null("/root/Account")
	var prof := root.get_node_or_null("/root/Profile")
	print("autoload Account=", acc != null, " Profile=", prof != null)
	print("start: logged=", acc.is_logged_in(), " path=", prof.path, " money=", prof.money)

	var bad: Dictionary = await acc.login("testacc001", "wrongpass")
	print("wrong pass -> ", bad)

	var ok: Dictionary = await acc.login("testacc001", "pass123456")
	print("login -> ", ok)
	if not bool(ok.get("ok", false)):
		quit(1)
		return
	print("logged=", acc.is_logged_in(), " name=", acc.user_name, " token_len=", acc.token.length())
	prof.reload()
	print("profile path=", prof.path, " money=", prof.money)
	prof.money = 4321
	prof.earned_total = 4321
	prof.jobs_done = 7
	prof.save_profile()

	# 换游客：读的是老档，钱不该是 4321
	acc.logout()
	prof.reload()
	print("guest path=", prof.path, " money=", prof.money)

	# 再登录：应当读回 4321
	var again: Dictionary = await acc.login("testacc001", "pass123456")
	print("relogin ok=", again.get("ok", false))
	prof.reload()
	print("restored path=", prof.path, " money=", prof.money, " jobs=", prof.jobs_done)

	var verified: bool = await acc.verify()
	print("verify token=", verified)
	acc.logout()
	quit(0)
