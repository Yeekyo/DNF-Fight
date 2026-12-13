extends Node
## 界面与资源自检（开发用）：godot --headless --fixed-fps 60 --path game res://tests/ui_smoke.tscn
## 依次打开每个界面、检查职业数据和原版资源能加载，最后输出 UI SMOKE OK / FAIL。

var fails := 0


func _ready() -> void:
	Game.root = self
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _run() -> void:
	check(Res.root != "", "Res.root 找到 assets_gen")
	check(Data.class_order.size() >= 10, "10 个职业")
	for cid in Data.class_order:
		var c: Dictionary = Data.classes[cid]
		check(c["actives"].size() > 10, "%s 主动技能列表" % cid)
		check(c.get("awakening", "") != "", "%s 觉醒技" % cid)
		check(not c["stats"].is_empty(), "%s 公平决斗场属性" % cid)
	check(Data.maps.size() == 10, "10 张决斗场地图")
	for m in Data.maps:
		check(Res.pvf(m["file"]) != null, "地图数据 %s" % m["file"])
	var f := Res.frame("character/swordman/equipment/avatar/skin/sm_body0000", 0)
	check(not f.is_empty() and f["tex"] is Texture2D, "图集加载 sm_body0000")
	check(Res.music("intro") != null, "音乐 intro")
	check(Res.music("M_PVP_BWANGA") != null, "音乐 M_PVP_BWANGA")
	check(Res.sound("SM_JUMP") != null, "音效 SM_JUMP")
	var screens := [["title", {}], ["menu", {}], ["select", {}], ["stage", {}], ["versus", {}], ["battle", {}],
		["result", {}], ["settings", {}], ["keybind", {}], ["viewer", {}], ["ladder", {}], ["records", {}]]
	for cid in Data.class_order:
		screens.append(["movelist", {"char": cid}])
		screens.append(["quickslot", {"char": cid}])
	for mode in ["pve", "pvp", "training", "ladder"]:
		Game.match_cfg["mode"] = mode
		for s in screens:
			Game.goto(s[0], s[1])
			for i in 5:
				await get_tree().process_frame
	Game.last_result = {"winner": -1, "mode": "pve"}
	Game.goto("result")
	await get_tree().process_frame
	# 死亡之塔：塔界面、塔战斗（加载画面）、三种结算
	Game.match_cfg["mode"] = "tower"
	Game.match_cfg["tower_start"] = 1
	for s in [["tower", {}], ["select", {}], ["tower_battle", {}]]:
		Game.goto(s[0], s[1])
		for i in 8:
			await get_tree().process_frame
	for res in ["dead", "clear", "quit"]:
		Game.last_result = {"winner": 0 if res == "clear" else 1, "mode": "tower", "p1": Data.class_order[0], "p2": "", "time": 61.0,
			"tower": {"cid": Data.class_order[0], "start": 1, "reached": 3, "cleared": [2, 3], "result": res, "ms": 61000.0,
				"kills": {"apc": 2, "monster": 0}, "records": {"new_best": res == "clear", "best_floor": 3, "new_floor_best": [2]}}}
		Game.goto("result")
		for i in 3:
			await get_tree().process_frame
	# 局域网联机结算（无会话：有效胜局 / 认输 / 无效局），不写战绩
	Game.match_cfg["mode"] = "netplay"
	Game.match_cfg["net_session"] = null
	for nr in [["ko", true, 0], ["quit_remote", true, 1], ["timeout", false, -1]]:
		Game.last_result = {"winner": nr[2], "mode": "netplay", "p1": Data.class_order[0], "p2": Data.class_order[1], "wins": [1, 0],
			"time": 72.0, "damage": [30000, 12000], "net": {"valid": nr[1], "reason": nr[0], "side": 1, "stats": {"rtt": 4.0, "delay": 2}}}
		Game.goto("result")
		for i in 3:
			await get_tree().process_frame
	await _netplay_battle_smoke()
	Game.match_cfg["mode"] = "pve"
	# 局域网联机界面（尚未接入主菜单，直接实例化）：大厅 → 数据校验完成 → 创建房间 → 房间 → 离开
	var np = load("res://scripts/ui/netplay.gd").new()
	get_tree().root.add_child(np)
	# 指纹在后台线程算（约 2.3 秒）；按真实时间等，headless 下帧数和耗时不对应，机器繁忙时 600 帧可能不够
	var t0 := Time.get_ticks_msec()
	while not np._fp_ready and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	check(np._fp_ready, "联机：数据指纹计算完成")
	np._host()
	for i in 8:
		await get_tree().process_frame
	check(np.mode == "room" and np.session != null and np.session.state == NetSession.State.CONNECTING, "联机：创建房间")
	np._leave()
	for i in 5:
		await get_tree().process_frame
	check(np.mode == "lobby", "联机：离开房间回到大厅")
	np.queue_free()
	await get_tree().process_frame
	# 战绩 · 联机页：先空记录（“暂无联机记录”），再注入内存数据画一次；只改内存，结束还原，不写文件
	var rec_backup: Dictionary = Records.data.duplicate(true)
	Game.goto("records")
	Game.current.tab = 1
	for i in 3:
		await get_tree().process_frame
	check(Game.current._list().is_empty() or rec_backup.has("netplay"), "战绩联机页：无记录时列表为空")
	Records.data["netplay"] = {"w": 3, "l": 2, "d": 1, "invalid": 1}
	Records.cls(Data.class_order[0])["netplay"] = {"w": 3, "l": 2, "d": 1, "invalid": 1}
	for i in 3:
		await get_tree().process_frame
	check(Game.current._list().has(Data.class_order[0]), "战绩联机页：有记录的职业列出")
	Records.data = rec_backup
	print("UI SMOKE %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	get_tree().quit(1 if fails else 0)


## 联机对战场景：同进程房主 + 加入方走 127.0.0.1，只开房主的对战界面（加入方不出按键 → 房主显示“等待对方”），
## 然后加入方认输 → 房主进联机结算。备份 / 还原 records.json（结算会写联机战绩）。
func _netplay_battle_smoke() -> void:
	var rec := "user://records.json"
	var backup = FileAccess.get_file_as_string(rec) if FileAccess.file_exists(rec) else null
	var ha := NetSession.new()
	var gu := NetSession.new()
	for s in [ha, gu]:
		s.version = "smoke"
		s.fingerprint = "fp"
	ha.host({"name": "A", "cls": Data.class_order[0], "lv": 60}, 48311)
	gu.join("127.0.0.1", {"name": "B", "cls": Data.class_order[1], "lv": 60}, 48311)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000 and not (ha.state == NetSession.State.LOBBY and gu.state == NetSession.State.LOBBY):
		ha.poll(Time.get_ticks_msec())
		gu.poll(Time.get_ticks_msec())
		await get_tree().process_frame
	check(ha.state == NetSession.State.LOBBY and gu.state == NetSession.State.LOBBY, "联机对战：回环握手")
	ha.start_match(7, 2)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000 and gu.state != NetSession.State.PLAYING:
		ha.poll(Time.get_ticks_msec())
		gu.poll(Time.get_ticks_msec())
		await get_tree().process_frame
	var c := Game.match_cfg.duplicate()
	c.merge({"mode": "netplay", "p1": Data.class_order[0], "p2": Data.class_order[1], "p1_level": 60, "p2_level": 60,
		"stage": 0, "rounds": 1, "net_session": ha, "net_side": 0}, true)
	Game.match_cfg = c
	Game.goto("netplay_battle")
	for i in 40:
		gu.poll(Time.get_ticks_msec())
		await get_tree().process_frame
	gu.forfeit(Time.get_ticks_msec(), 0)
	for i in 40:
		gu.poll(Time.get_ticks_msec())
		await get_tree().process_frame
	check(Game.current != null and Game.current.get_script().resource_path.ends_with("result.gd"), "联机对战：对方认输 → 结算")
	check(Game.last_result.get("winner", -1) == 0 and Game.last_result.get("net", {}).get("reason", "") == "quit_remote", "联机对战：认输判胜")
	ha.close()
	gu.close()
	Game.match_cfg["net_session"] = null
	Game.goto("menu")
	if backup != null:
		var f := FileAccess.open(rec, FileAccess.WRITE)
		f.store_string(backup)
	elif FileAccess.file_exists(rec):
		DirAccess.remove_absolute(rec)
	Records.load_records()
