extends Node
## 对战流程自检（开发用，headless）：godot --headless --fixed-fps 60 --path game res://tests/battle_check.tscn
## 不按键盘：测试直接让 P1 强制放技能打 P2，并把 HP / 计时调低，检查 KO、超时、3 局 2 胜都能走到结算。

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _ready() -> void:
	Game.root = self
	_run.call_deferred()
	_watchdog()


func _watchdog() -> void:
	await get_tree().create_timer(600.0, true, true, true).timeout
	print("BATTLE CHECK FAIL (timeout)")
	get_tree().quit(2)


func _wait_result(max_frames: int, each: Callable) -> bool:
	for i in max_frames:
		await get_tree().physics_frame
		if Game.current == null or not Game.current.has_method("start_round"):
			return Game.current != null and Game.current.get_script().resource_path.ends_with("result.gd")
		each.call(Game.current, i)
	return false


func _key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _run() -> void:
	var saved := Settings.rounds_to_win
	# 0) 世界每个物理帧只推进一次（DnfWorld 自己的 _physics_process 必须关掉）
	Game.match_cfg = {"mode": "training", "p1": "swordman_weaponmaster", "p2": "swordman_weaponmaster", "difficulty": "skilled", "stage": 0}
	Game.goto("battle")
	await get_tree().physics_frame
	var t0: float = Game.current.world.now_ms
	for i in 60:
		await get_tree().physics_frame
	var adv: float = Game.current.world.now_ms - t0
	check(absf(adv - 1000.0) < 40.0, "60 帧世界推进 1000ms（实际 %.0f）" % adv)
	# 0.5) 键盘输入路径：模拟物理按键（单人键位；练习场木桩站立，不受 AI 干扰）
	Game.match_cfg = {"mode": "training", "p1": "swordman_weaponmaster", "p2": "swordman_weaponmaster", "difficulty": "skilled", "stage": 0}
	Game.goto("battle")
	var bt = Game.current
	while bt.phase != "fight":
		await get_tree().physics_frame
	var kp: DnfCharacter = bt.players[0]
	var x0 := kp.pos.x
	_key(KEY_RIGHT, true)
	for i in 30:
		await get_tree().physics_frame
	_key(KEY_RIGHT, false)
	check(kp.pos.x > x0 + 20.0, "按 → 角色右移（%.0f → %.0f）" % [x0, kp.pos.x])
	for i in 30:
		await get_tree().physics_frame
	_key(KEY_X, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_key(KEY_X, false)
	check(kp.state == DnfCharacter.State.ATTACK, "按 X 普攻（状态 %s）" % kp.state_name())
	for i in 90:
		await get_tree().physics_frame
	kp.mp = kp.mp_max
	for sk in kp.skills.values():
		sk.cooldown_ms = 0.0   # 快捷栏 1 = 拔刀斩，有 18 秒开场冷却
	_key(KEY_A, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_key(KEY_A, false)
	await get_tree().physics_frame
	check(kp.cur_skill != null and kp.cur_skill.key == bt.slots[0][0], "按 A 放快捷栏 1（%s）" % (kp.cur_skill.key if kp.cur_skill else "无"))
	_key(KEY_ESCAPE, true)
	await get_tree().physics_frame
	_key(KEY_ESCAPE, false)
	await get_tree().physics_frame
	check(bt.paused, "Esc 暂停")
	for i in 5:
		await get_tree().physics_frame
	check(bt.paused, "暂停后保持暂停")
	_key(KEY_ESCAPE, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(bt.paused, "再按 Esc：按住期间仍暂停")
	_key(KEY_ESCAPE, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not bt.paused, "再按 Esc 松开后继续")
	# 0.6) 双人键盘：P1 F（攻击）+ P2 ;（攻击）同时按
	Game.match_cfg = {"mode": "pvp", "p1": "fighter_striker", "p2": "gunner_ranger", "difficulty": "skilled", "stage": 0}
	Game.goto("battle")
	var b2 = Game.current
	while b2.phase != "fight":
		await get_tree().physics_frame
	_key(KEY_F, true)
	_key(KEY_SEMICOLON, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_key(KEY_F, false)
	_key(KEY_SEMICOLON, false)
	check(b2.players[0].state == DnfCharacter.State.ATTACK and b2.players[1].state == DnfCharacter.State.ATTACK,
		"双人同时普攻（P1 %s / P2 %s）" % [b2.players[0].state_name(), b2.players[1].state_name()])
	# 0.65) 人机对战：AI 会主动进攻；等级：42 级没有觉醒、属性打折
	Game.match_cfg = {"mode": "pve", "p1": "swordman_weaponmaster", "p2": "fighter_striker", "difficulty": "master", "stage": 0,
		"p1_level": 42, "p2_level": 60}
	Game.goto("battle")
	var ba = Game.current
	while ba.phase != "fight":
		await get_tree().physics_frame
	var me: DnfCharacter = ba.players[0]
	var hp_full := me.hp
	check(ba.ais[1] != null, "人机对战 P2 由 AI 控制")
	check(me.skill("hundredsword") == null and ba.players[1].skill("strongestlowkick") != null, "42 级没有觉醒、60 级有")
	check(is_equal_approx(me.hp_max, me.stats["HP MAX"] * 0.75), "42 级 HP ×0.75（%d / %d）" % [int(me.hp_max), int(me.stats["HP MAX"])])
	for i in 600:
		await get_tree().physics_frame
		if me.hp < hp_full:
			break
	check(me.hp < hp_full, "AI 10 秒内主动打到站着不动的玩家")
	# 0.7) 10 张原版地图：加载、出生点在可走区域内、镜头不出地图
	for mi in Data.maps.size():
		Game.match_cfg = {"mode": "pve", "p1": "swordman_weaponmaster", "p2": "gunner_ranger", "difficulty": "skilled", "stage": mi}
		Game.goto("battle")
		var bm = Game.current
		for i in 10:
			await get_tree().physics_frame
		var name: String = Data.maps[mi]["name"]
		check(bm.map != null and bm.map_view != null, "%s 地图加载" % name)
		if bm.map == null:
			continue
		var r: Rect2 = bm.world.stage_rect.grow(1.0)
		for c in bm.players:
			check(r.has_point(Vector2(c.pos.x, c.pos.y)) and bm.map.walkable(c.pos.x, c.pos.y), "%s 出生点可走 (%.0f, %.0f)" % [name, c.pos.x, c.pos.y])
		check(bm.cam_x >= 0.0 and bm.cam_x <= maxf(0.0, bm.map.width - 800.0), "%s 镜头在地图内（%.0f）" % [name, bm.cam_x])
	# 1) 单局：KO
	for pair in [["swordman_weaponmaster", "swordman_weaponmaster"], ["fighter_striker", "gunner_ranger"], ["mage_elementalist", "fighter_striker"]]:
		Settings.rounds_to_win = 1
		Game.match_cfg = {"mode": "pvp", "p1": pair[0], "p2": pair[1], "difficulty": "skilled", "stage": 0}
		Game.goto("battle")
		var actives: Array = Data.classes[pair[0]]["actives"]
		var ok = await _wait_result(60 * 60, func(b, i):
			if b.phase != "fight":
				return
			var p1: DnfCharacter = b.players[0]
			var p2: DnfCharacter = b.players[1]
			p2.hp = minf(p2.hp, p2.hp_max * 0.15)
			p1.mp = p1.mp_max
			if i % 40 == 0 and p1.is_controllable():
				p1.pos = Vector3(p2.pos.x - 60.0, p2.pos.y, 0)
				p1.facing = 1
				var s = actives[(i / 40) % actives.size()]
				var sk: DnfSkill = p1.skill(s["key"])
				if sk != null:
					sk.cooldown_ms = 0.0
				p1.cast(s["key"], true))
		check(ok, "%s vs %s KO 后进入结算" % pair)
		check(Game.last_result.get("winner", -9) == 0, "%s vs %s 胜者为 P1（实际 %s）" % [pair[0], pair[1], str(Game.last_result.get("winner"))])
	# 2) 超时：P2 剩余 HP 少
	Game.match_cfg = {"mode": "pve", "p1": "gunner_ranger", "p2": "mage_elementalist", "difficulty": "skilled", "stage": 3}
	Game.goto("battle")
	var ok2 = await _wait_result(60 * 20, func(b, _i):
		if b.phase == "fight":
			b.players[1].hp = b.players[1].hp_max * 0.5
			b.timer_ms = minf(b.timer_ms, 500.0))
	check(ok2 and Game.last_result.get("winner", -9) == 0, "超时按剩余 HP 判 P1 胜")
	# 3) 3 局 2 胜：P2 连赢两局
	Settings.rounds_to_win = 2
	Game.match_cfg = {"mode": "pvp", "p1": "swordman_weaponmaster", "p2": "fighter_striker", "difficulty": "skilled", "stage": 1}
	Game.goto("battle")
	var rounds := {}
	var ok3 = await _wait_result(60 * 40, func(b, _i):
		rounds[b.round_no] = true
		if b.phase == "fight":
			b.players[0].hp = 0.0
			b.players[0].take_hit(null, DnfAttackInfo.new(), 1))
	check(ok3 and Game.last_result.get("winner", -9) == 1 and Game.last_result["wins"] == [0, 2], "3 局 2 胜：P2 2:0（实际 %s）" % str(Game.last_result.get("wins")))
	check(rounds.size() == 2, "打了 2 局（实际 %d）" % rounds.size())
	Settings.rounds_to_win = saved
	# 4) 练习场：木桩不会死、会回血
	Game.match_cfg = {"mode": "training", "p1": "swordman_weaponmaster", "p2": "fighter_striker", "difficulty": "skilled", "stage": 0}
	Game.goto("battle")
	var b = Game.current
	for i in 240:
		await get_tree().physics_frame
		if b.phase == "fight" and i == 120:
			b.players[1].hp = 0.0
	check(b.players[1].hp >= 1.0 and b.phase == "fight", "练习场木桩不死（hp=%d phase=%s）" % [int(b.players[1].hp), b.phase])
	print("BATTLE CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	get_tree().quit(1 if fails else 0)
