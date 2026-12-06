extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var P: Node = root.get_node("/root/Profile")
	P.set("money", 0); P.set("earned_total", 0); P.set("wage_pool", 3.0); P.set("_wage_timer", 0.0)
	var pay: float = P.call("pay_flat", 0.3)
	print("WAGE pay_flat(0.3) -> %.2f pool=%.2f" % [pay, float(P.get("wage_pool"))])
	P.call("pay_job", 22, 1)
	print("WAGE pay_job(22 chars) pool=%.2f" % [float(P.get("wage_pool"))])
	# 模拟 3 个 60 秒
	for i in range(3):
		P.call("_process", 60.5)
		print("WAGE t+%d min money=%d pool=%.2f" % [i + 1, int(P.get("money")), float(P.get("wage_pool"))])
	# 再模拟 60 秒，池子不够 1 元时不该加钱
	P.call("_process", 60.0)
	print("WAGE drained money=%d pool=%.2f" % [int(P.get("money")), float(P.get("wage_pool"))])
	print("WAGE text=%s" % P.call("wage_text"))
	quit()
