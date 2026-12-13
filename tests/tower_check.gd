extends Node
## 死亡之塔自检：godot --headless --fixed-fps 60 --path game res://tests/tower_check.tscn
## 1) 数据：45 层、开放层数、每个开放层地图可加载、入口 / 出口 / APC 位 / 随机出生点在可走区、APC 映射到已实现职业；
## 2) 规则：起始层解锁、回复表（1~5 层 HP 20% → +30%，41 层不回复）、随机 APC 预算抽取、等级曲线；
## 3) 流程（真实 TowerBattle）：加载 → 台词 → 开打 → 敌人清零即通关并回复 → 走到右侧楼梯换层（无残留物件 / 角色，冷却保留）
##    → 随机层补位不超出生点数 → 倒下进结算并写记录；最高开放层通关走 clear 结算。
## 4) 全部 45 层（二期）：逐层进入，刷出数量与 floors.json 一致（怪物同屏 ≤ max_alive 只且威胁 ≤ max_threat，其余排队），反复清场后通关。
## 会先备份 user://records.json，结束时恢复。输出 TOWER CHECK OK / FAIL。

var fails := 0
var _backup = null
var _flow_done := false   # 流程测试走到最后（中途脚本出错时协程会静默中断，不能当作通过）


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _ready() -> void:
	Game.root = self
	_run.call_deferred()


func _run() -> void:
	if FileAccess.file_exists(Records.PATH):
		_backup = FileAccess.get_file_as_string(Records.PATH)
	_check_data()
	await _check_flow()
	check(_flow_done, "流程测试完整跑完（没有中途中断）")
	if _backup != null:
		var f := FileAccess.open(Records.PATH, FileAccess.WRITE)
		f.store_string(_backup)
		f.close()
	else:
		DirAccess.remove_absolute(Records.PATH)
	Records.load_records()
	print("TOWER CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	get_tree().quit(1 if fails else 0)


# ------------------------------------------------------------------ 数据与规则
func _check_data() -> void:
	var run := TowerRun.load_default()
	check(run.is_ready(), "塔数据存在（build_assets.py --only tower + build_tower.py）")
	check(run.order.size() == 45, "45 层（实际 %d）" % run.order.size())
	var open := run.open_floors()
	print("开放楼层 %d：%s" % [open.size(), str(open)])
	check(open.size() == 45, "二期开放全部 45 层（实际 %d）" % open.size())
	var types := {}
	for n in run.order:
		types[run.floors[n]["type"]] = types.get(run.floors[n]["type"], 0) + 1
	check(types.get("apc", 0) == 20 and types.get("monster", 0) == 14 and types.get("mixed", 0) == 11,
		"楼层类型 20 APC / 14 怪物 / 11 混合（%s）" % str(types))
	for n in open:
		var f: Dictionary = run.floors[n]
		var m := DnfMap.load_map(Res.path("pvf"), String(f["map"]))
		check(m != null, "%d 层地图加载" % n)
		if m == null:
			continue
		check(m.walk_rect.size.x > 200.0 and m.walk_rect.size.y > 50.0, "%d 层可走区" % n)
		check(m.stair_left != Vector2.INF and m.stair_right != Vector2.INF, "%d 层左右楼梯" % n)
		check(not m.banners.is_empty(), "%d 层层数标识牌" % n)
		var entry := m.nearest_walkable(Vector2(m.stair_left.x + 100.0, m.stair_left.y))
		check(m.walkable(entry.x, entry.y), "%d 层入口在可走区" % n)
		var fixed := run.fixed_apcs(n)
		check(fixed.size() == f["apcs"].size(), "%d 层固定 APC 数 %d = 地图 APC 位 %d" % [n, fixed.size(), f["apcs"].size()])
		check(m.tower_apcs.size() == f["apcs"].size(), "%d 层 DnfMap 解析 [ai character]" % n)
		check(m.tower_monsters.size() == f["monsters"].size(), "%d 层 DnfMap 解析 [monster]（%d）" % [n, f["monsters"].size()])
		for e in f["monsters"]:
			var mp := m.nearest_walkable(Vector2(e["x"], e["y"]))
			check(m.walkable(mp.x, mp.y), "%d 层怪物 %d 落点可走" % [n, e["mob"]])
			check(FileAccess.file_exists(DnfData.class_file("common/mob/" + DnfSummon.mob_key_of(int(e["mob"])), "character.json")),
				"%d 层怪物 %d 有数据" % [n, e["mob"]])
		for e in fixed:
			var p := m.nearest_walkable(Vector2(e["x"], e["y"]))
			check(m.walkable(p.x, p.y), "%d 层 APC %d 落点可走" % [n, e["id"]])
			check(Data.classes.has(run.apc_opts(int(e["id"]), n)["cid"]), "%d 层 APC %d 映射到已实现职业" % [n, e["id"]])
		if run.random_budget(n) > 0:
			check(m.spawn_points.size() == f["random"]["spawns"].size() and m.spawn_points.size() > 0, "%d 层随机出生点" % n)
			check(m.apc_random_point == run.random_budget(n), "%d 层随机预算" % n)
	for id in run.random_ids:
		check(Data.classes.has(run.pool[str(int(id))]["cid"]), "随机池 APC %d 映射到已实现职业" % id)
	# 起始层解锁
	var o0 := run.start_options(0)
	check(o0[0]["unlocked"] and not o0[1]["unlocked"], "rank 0 只解锁 1 层")
	var o10 := run.start_options(10)
	check(o10[1]["unlocked"] and not o10[2]["unlocked"], "1 段解锁 11 层")
	var o25 := run.start_options(25)
	check(o25.all(func(x): return x["unlocked"]), "至尊 6 全部解锁")
	check(int(o10[1]["start"]) == run.first_open_from(11) and int(o10[1]["start"]) >= 11, "11 层起始落到之后第一个开放层")
	# 回复表
	check(run.recovery_for(3, 0.2) == Vector2(30, 20), "1~5 层 HP 20%% 回复 30%%（%s）" % str(run.recovery_for(3, 0.2)))
	check(run.recovery_for(8, 0.5) == Vector2(15, 10), "6~10 层 HP 50% 回复 15%")
	check(run.recovery_for(20, 0.95) == Vector2(0, 0), "HP 90% 以上不回复")
	check(run.recovery_for(41, 0.1) == Vector2.ZERO, "41 层起不回复")
	# 随机抽取与等级曲线
	run.rng.seed = 7
	for i in 30:
		var id := run.pick_random(200)
		check(id >= 0 and run.apc_point(id) <= 200, "预算 200 抽到的 APC 点数不超预算")
	check(run.pick_random(50) == -1, "预算不足时抽不到")
	check(is_equal_approx(run.level_scale(60), 1.0) and is_equal_approx(run.level_scale(52), 0.9), "等级曲线 52 / 60")
	check(run.level_scale(15) >= 0.35 and run.level_scale(15) < run.level_scale(30), "等级曲线低等级外推")
	check(run.floor_scale(45) > run.floor_scale(1), "楼层系数递增")


# ------------------------------------------------------------------ 流程
func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _battle():
	return Game.current


## 等到某阶段（最多 max_frames 帧）。
func _wait_phase(p: String, max_frames := 600) -> bool:
	for i in max_frames:
		var b = _battle()
		if b == null or not is_instance_valid(b) or not "tphase" in b:
			return false
		if b.tphase == p:
			return true
		await get_tree().physics_frame
	return false


func _kill_all(b) -> void:
	for c in b.alive_enemies():
		c.hp = 0.0


func _check_flow() -> void:
	Data.tower["loading_ms"] = 200
	Data.tower["dialog_ms"] = 150
	Data.tower["dead_wait_ms"] = 300
	var cid: String = Data.class_order[0]
	Game.match_cfg["mode"] = "tower"
	Game.match_cfg["p1"] = cid
	Game.match_cfg["p1_level"] = 60
	Game.match_cfg["p1_weapon"] = ""
	Game.match_cfg["tower_start"] = 1
	var runs_before := int(Records.cls(cid)["tower"]["runs"])
	Game.goto("tower_battle")
	await _frames(2)
	var b = _battle()
	check(b.floor_no == 1, "从 1 层开始（实际 %d）" % b.floor_no)
	check(b.tphase == "loading", "先显示加载画面")
	check(await _wait_phase("fight"), "加载 → 台词 → 开打")
	check(b.alive_enemies().size() == b.floor_def["monsters"].size(), "1 层怪物数 = floors.json（%d）" % b.alive_enemies().size())
	check(b.players[1] != b.me and b.players[1].has_meta("tower_mob_face") and b.players[1].display_name == "哥布林",
		"HUD 目标是怪物（%s，带头像）" % b.players[1].display_name)
	check(b.player_label(1) == "怪物", "目标标签为怪物")
	# 通关回复
	b.me.hp = b.me.hp_max * 0.2
	var sk: DnfSkill = b.me.skills.values().filter(func(s): return not s.is_passive())[0]
	sk.cooldown_ms = 30000.0
	_kill_all(b)
	check(await _wait_phase("clear", 120), "敌人清零 → 通关")
	check(absf(b.me.hp / b.me.hp_max - 0.5) < 0.02, "1 层 HP 20%% → 回复 30%% ≈ 50%%（%.2f）" % (b.me.hp / b.me.hp_max))
	check(b.run.reached == 1, "记录到达 1 层")
	check(int(b.run.kills["monster"]) == 3 and int(b.run.kills["apc"]) == 0, "击败数分开计：怪物 3（%s）" % str(b.run.kills))
	# 走到出口换层
	b.me.pos.x = b.exit_x()
	check(await _wait_phase("fade", 120), "走到右侧楼梯 → 换层")
	check(await _wait_phase("loading", 60), "换层后进入加载画面")
	check(b.floor_no == 2, "下一层是 2（实际 %d）" % b.floor_no)
	check(b.world.objects.is_empty() and b.world.ghosts.is_empty(), "换层后没有残留物件")
	check(b.world.chars.size() == 1 + b.run.fixed_apcs(2).size(), "换层后只剩玩家 + 新层 APC，怪物已清（%d）" % b.world.chars.size())
	check(sk.cooldown_ms > 20000.0, "冷却跨层保留（%.0f）" % sk.cooldown_ms)
	check(b.map_view != null and b.map.file.contains("002f"), "地图换成 2 层")
	# 随机层：从 7 层开始
	Game.match_cfg["tower_start"] = 7
	Game.goto("tower_battle")
	await _frames(2)
	b = _battle()
	check(await _wait_phase("fight"), "7 层开打")
	var spawns: int = b.map.spawn_points.size()
	var seen := 0
	for round in 12:
		var alive: int = b.alive_enemies().filter(func(c): return c.get_meta("tower_random", false)).size()
		check(alive <= spawns, "随机 APC 同时在场 %d ≤ 出生点 %d" % [alive, spawns])
		seen += alive
		_kill_all(b)
		await _frames(int(Data.tower.get("random_respawn_ms", 1500) / 16.6) + 5)
		if b.tphase == "clear":
			break
	check(b.tphase == "clear", "7 层随机预算打完后通关（budget_left=%d）" % b.budget_left)
	check(b.run.kills["apc"] >= 1 and b.budget_left == 0, "随机层击败数累计、预算用完（击败 %d；7 层预算 150、最便宜 100 点，只出 1 个）" % b.run.kills["apc"])
	# 上楼到下一个开放层，开打后倒下 → 结算
	b.me.pos.x = b.exit_x()
	check(await _wait_phase("loading", 120), "7 层上楼")
	check(await _wait_phase("fight", 900), "下一层开打（%d 层）" % b.floor_no)
	_kill_me(b)
	check(await _wait_phase("dead", 60), "玩家倒下 → dead")
	for i in 300:
		await get_tree().physics_frame
		if not is_instance_valid(b) or Game.current != b:
			break
	check(Game.current != null and Game.current.get_script().resource_path.ends_with("result.gd"), "倒下后进结算")
	var tw: Dictionary = Records.cls(cid)["tower"]
	check(int(tw["runs"]) == runs_before + 1, "倒下结算后挑战次数 +1（中途切走的那次不结算）")
	check(int(tw["deaths"]) >= 1 and int(tw["best_floor"]) >= 7, "记录倒下次数与最高层（best=%d）" % int(tw["best_floor"]))
	# 最高开放层通关
	var last: int = TowerRun.load_default().open_floors()[-1]
	Game.match_cfg["tower_start"] = last
	Game.goto("tower_battle")
	await _frames(2)
	b = _battle()
	check(await _wait_phase("fight", 900), "%d 层开打" % last)
	for round in 20:
		_kill_all(b)
		await _frames(int(Data.tower.get("random_respawn_ms", 1500) / 16.6) + 5)
		if b.tphase in ["clear", "done"]:
			break
	check(await _wait_phase("done", 600), "最高开放层通关 → done")
	for i in 300:
		await get_tree().physics_frame
		if Game.current != b:
			break
	check(Game.last_result.get("tower", {}).get("result", "") == "clear", "最高开放层通关结算 = clear")
	check(int(Records.cls(cid)["tower"]["clears"]) >= 1, "通关次数记录")
	await _check_all_floors(cid)
	_flow_done = true


## 全部 45 层：逐层从该层开始，核对刷出数量（固定 APC、怪物同屏上限、混合层两者同时出场），反复清场直到通关。
func _check_all_floors(cid: String) -> void:
	var cap := int(Data.tower.get("monster", {}).get("max_alive", 0))
	var run := TowerRun.load_default()
	var ok_floors := 0
	for n in run.order:
		Game.match_cfg["tower_start"] = n
		Game.goto("tower_battle")
		await _frames(2)
		var b = _battle()
		if not await _wait_phase("fight", 900):
			check(false, "%d 层开打" % n)
			continue
		var mobs: Array = b.floor_def.get("monsters", [])
		var alive_m: int = b.alive_enemies().filter(func(c): return c.has_meta("tower_monster")).size()
		var alive_a: int = b.alive_enemies().filter(func(c): return c.has_meta("tower_apc") and not c.get_meta("tower_random", false)).size()
		var max_threat := float(Data.tower.get("monster", {}).get("max_threat", 0.0))
		var threat := 0.0
		for c in b.alive_enemies().filter(func(c): return c.has_meta("tower_monster")):
			threat += b.monster_threat(int(c.get_meta("tower_monster")))
		check(alive_m + b._mob_queue.size() == mobs.size(), "%d 层怪物：同屏 %d + 排队 %d = %d" % [n, alive_m, b._mob_queue.size(), mobs.size()])
		if not mobs.is_empty():
			check(alive_m >= 1 and (cap <= 0 or alive_m <= cap) and (max_threat <= 0.0 or alive_m == 1 or threat <= max_threat + 0.001),
				"%d 层同屏 %d 只、威胁 %.1f 不超限" % [n, alive_m, threat])
			if not b._mob_queue.is_empty():
				var nt: float = b.monster_threat(int(b._mob_queue[0]["mob"]))
				check((cap > 0 and alive_m >= cap) or threat + nt > max_threat, "%d 层排队的下一只放进来会超限（放满）" % n)
		check(alive_a == b.run.fixed_apcs(n).size(), "%d 层固定 APC %d" % [n, alive_a])
		var killed_before: int = int(b.run.kills["monster"])
		for round in 40:
			_kill_all(b)
			await _frames(int(maxf(float(Data.tower.get("random_respawn_ms", 1500)), float(Data.tower.get("monster", {}).get("respawn_ms", 800))) / 16.6) + 5)
			if b.tphase in ["clear", "done"]:
				break
		var cleared: bool = b.tphase in ["clear", "done"]
		check(cleared, "%d 层清场后通关（剩余 %d）" % [n, b.remaining_count()])
		check(int(b.run.kills["monster"]) - killed_before == mobs.size(), "%d 层击败怪物 %d = %d" % [n, int(b.run.kills["monster"]) - killed_before, mobs.size()])
		if cleared:
			ok_floors += 1
	print("全部楼层：%d / %d 层可开打并通关" % [ok_floors, run.order.size()])
	check(ok_floors == run.order.size(), "45 层全部可打")


func _kill_me(b) -> void:
	b.me.hp = 0.0
