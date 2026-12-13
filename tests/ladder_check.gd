extends Node
## 段位 / 闯关自检：godot --headless --fixed-fps 60 --path game res://tests/ladder_check.tscn
## 模拟胜负：升段胜场数、连胜加成、只在至尊 9 起扣经验且最多降回至尊 9、守关称号、解锁开局等级、存档往返、
## 战绩计数；最后打开段位界面 / 战绩界面 / 闯关结算（含升段弹出）各几帧。会先备份 user://records.json，结束时恢复。

var fails := 0
const CID := "fighter_striker"


func _ready() -> void:
	Game.root = self
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _res(mode: String, winner: int, p2 := "mage_elementalist") -> Dictionary:
	return {"winner": winner, "mode": mode, "p1": CID, "p2": p2, "wins": [0, 0], "time": 60.0}


func _run() -> void:
	var backup := FileAccess.get_file_as_string(Records.PATH) if FileAccess.file_exists(Records.PATH) else ""
	Records.reset_all()
	check(Records.thresholds.size() == 31 and int(Records.thresholds[29]) == 3344000, "原版 30 档门槛（至尊 10 = 3344000）")
	check(Records.unlocked_levels(CID) == [42, 52], "初始解锁 42 / 52 级")
	# 不连胜地升段：每赢一场插一场平局打断连胜，统计到至尊 10 的胜场
	var wins := 0
	var first_52 := -1
	var first_60 := -1
	while int(Records.cls(CID)["rank"]) < Records.MAX_RANK and wins < 500:
		var rep := Records.on_match_end(_res("ladder", 0))
		wins += 1
		if 52 in rep.get("unlocked", []): first_52 = int(rep["rank_after"])
		if 60 in rep.get("unlocked", []): first_60 = int(rep["rank_after"])
		Records.on_match_end(_res("ladder", -1))
	print("无连胜到至尊10 胜场 = ", wins)
	check(wins >= 50 and wins <= 65, "约 60 胜到至尊 10（实际 %d）" % wins)
	check(first_52 == -1 and first_60 == 19, "52 级一开始可用、10 段解锁 60（%d / %d）" % [first_52, first_60])
	# 扣经验：至尊 10 已在守关战，输了不扣；至尊 9 输了扣，但不低于至尊 9 门槛
	var exp10 := int(Records.cls(CID)["exp"])
	Records.on_match_end(_res("ladder", 1))
	check(int(Records.cls(CID)["exp"]) == exp10, "至尊 10（守关战）输了不扣经验")
	var c9 := Records.cls(CID)
	c9["exp"] = int(Records.thresholds[28]) + Records.base_gain(28); c9["rank"] = 28
	var rep_l := Records.on_match_end(_res("ladder", 1))
	check(int(rep_l["gain"]) < 0, "至尊 9 输了扣经验（%d）" % int(rep_l["gain"]))
	for i in 30:
		Records.on_match_end(_res("ladder", 1))
	check(int(Records.cls(CID)["rank"]) == 28 and int(Records.cls(CID)["exp"]) == int(Records.thresholds[28]), "连输最多降到至尊 9 门槛")
	check(int(Records.cls(CID)["best_rank"]) == 29 and Records.unlocked_levels(CID) == [42, 52, 60], "历史最高与解锁不受影响")
	# 低段输了不扣经验
	Records.reset_all()
	Records.on_match_end(_res("ladder", 0))
	var e1 := int(Records.cls(CID)["exp"])
	Records.on_match_end(_res("ladder", 1))
	check(int(Records.cls(CID)["exp"]) == e1, "10 级输了不扣经验")
	# 连胜加成
	Records.reset_all()
	var g: Array = []
	for i in 4:
		g.append(int(Records.on_match_end(_res("ladder", 0))["gain"]))
	print("连胜经验 ", g)
	# 守关：直接把经验拉满到至尊 10
	var c := Records.cls(CID)
	c["exp"] = int(Records.thresholds[29]); c["rank"] = 29; c["best_rank"] = 29
	check(Records.in_gauntlet(CID), "至尊 10 进入守关战")
	Records.on_match_end(_res("ladder", 1))
	check(int(Records.cls(CID)["title"]) == 0, "守关输了不得称号")
	for i in 5:
		var rp := Records.on_match_end(_res("ladder", 0))
		check(rp["promoted"], "守关第 %d 胜得称号" % (i + 1))
	check(int(Records.cls(CID)["title"]) == 5 and Records.rank_name(29, 5) == "斗神" and not Records.in_gauntlet(CID), "斗神")
	# 战绩计数 + 存档往返
	Records.on_match_end(_res("pve", 0))
	Records.on_match_end(_res("pve", 1))
	Records.on_match_end(_res("pvp", 1))
	var m: Dictionary = Records.cls(CID)["modes"]
	check(int(m["pve"]["w"]) == 1 and int(m["pve"]["l"]) == 1 and int(m["pvp"]["l"]) == 1, "人机 / 双人胜负")
	check(int(Records.cls("mage_elementalist")["modes"]["pvp"]["w"]) == 1, "双人 P2 职业计胜")
	var snap := JSON.stringify(JSON.parse_string(JSON.stringify(Records.data)))   # JSON 读回整数会变浮点：规范化后比较
	Records.load_records()
	check(JSON.stringify(Records.data) == snap, "存档往返一致")
	check(not Records.next_opponent(CID).is_empty(), "生成下一个对手")
	# 连续难度：段位锚点 0 / 10 / 19 / 20 → 0 / 0.7 / 1.4 / 2.0，之间单调上升；对手等级 60 级解锁前 52、之后 60
	var prev := -1.0
	var mono := true
	for r in 30:
		var d := Records.difficulty_at(r)
		mono = mono and d >= prev
		prev = d
	check(mono and is_equal_approx(Records.difficulty_at(0), 0.0) and is_equal_approx(Records.difficulty_at(20), 2.0), "闯关连续难度单调上升（0 → 2）")
	check(AiController.label_for(Data.difficulty, "1.35") == "熟练+" and AiController.label_for(Data.difficulty, "master") == "高手", "连续难度显示名")
	# 界面：段位 / 战绩 / 闯关结算（升段）
	Game.match_cfg["mode"] = "ladder"
	Game.match_cfg["p1"] = CID
	for scr in ["ladder", "records"]:
		Game.goto(scr)
		for i in 10:
			await get_tree().process_frame
	Records.reset_all()
	var rep2 := Records.on_match_end(_res("ladder", 0))
	Game.last_result = _res("ladder", 0)
	Game.last_result["ladder"] = rep2
	Game.goto("result")
	for i in 120:
		await get_tree().process_frame
	# 恢复玩家存档
	if backup != "":
		var f := FileAccess.open(Records.PATH, FileAccess.WRITE)
		f.store_string(backup)
		f = null
	else:
		DirAccess.remove_absolute(Records.PATH)
	Records.load_records()
	print("LADDER CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)
