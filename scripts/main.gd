extends Node
## Root node: hosts the current screen. Screens are swapped by the Game autoload.
## 自检模式（验证导出的 .app，不需要窗口）：<可执行文件> --headless --fixed-fps 60 -- --selftest
##   检查原版资源目录、进入人机对战（死亡之塔，剑魂 vs 元素师 AI 高手）跑 15 秒，输出 SELFTEST OK / FAIL。


func _ready() -> void:
	Game.root = self
	if "--selftest" in OS.get_cmdline_user_args():
		_selftest.call_deferred()
		return
	Game.goto("title")


func _selftest() -> void:
	var fails: Array[String] = []
	print("SELFTEST 资源目录：", Res.root)
	if Res.root == "":
		fails.append("找不到 assets_gen")
	if Data.class_order.size() < 10:
		fails.append("职业数据 %d" % Data.class_order.size())
	Game.match_cfg = {"mode": "pve", "p1": "swordman_weaponmaster", "p2": "mage_elementalist", "difficulty": "master",
		"stage": 2, "p1_level": 60, "p2_level": 60}
	Game.goto("battle")
	var bt = Game.current
	await get_tree().physics_frame
	if bt == null or not bt.has_method("start_round"):
		fails.append("没有进入对战")
	else:
		if bt.map == null:
			fails.append("地图未加载")
		if bt.ais[1] == null:
			fails.append("没有 AI")
		var dmg := 0.0
		var map_name: String = bt.map.map_name if bt.map else "-"
		for i in 900:   # 最多 15 秒：出现伤害或对局结束即可
			await get_tree().physics_frame
			if not is_instance_valid(bt):
				dmg = 1.0
				break
			dmg = 0.0
			for c in bt.players:
				dmg += c.hp_max - c.hp
			if dmg > 0.0:
				break
		if dmg <= 0.0:
			fails.append("15 秒内没有任何伤害")
		print("SELFTEST 地图=%s 伤害=%d" % [map_name, int(dmg)])
	Game.goto("viewer")
	await get_tree().process_frame
	var v = Game.current
	var n: int = v.anis.size() if v != null and v.get("anis") != null else 0
	if n < 50:
		fails.append("动作查看器动作列表 %d" % n)
	print("SELFTEST 动作查看器：%d 个动作" % n)
	print("SELFTEST %s %s" % ["OK" if fails.is_empty() else "FAIL", ", ".join(fails)])
	get_tree().quit(0 if fails.is_empty() else 1)
