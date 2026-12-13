extends SceneTree
## 内核机制自检（开发用）：godot --headless --path game -s res://tests/dnf/mechanics_check.gd
## 异常状态、buff、受击前钩子（格挡 / 远程格挡）、背击 / 破招、派生取消、投射物缩放、技能施加状态。

const K := DnfInput.Key
const S := DnfCharacter.State

var fails := 0


func _initialize() -> void:
	_status_basics()
	_buffs()
	_guard_and_back()
	_counter()
	_bulletguard()
	_backstep_cancel()
	_box_scale()
	_objects()
	_skill_statuses()
	_physics_override()
	print("MECHANICS %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)


func check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


func _world(c1: String, c2: String, dx := 70.0) -> DnfWorld:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	w.rng.seed = 12345
	root.add_child(w)
	w.add_character(c1, 0, Vector3(500, 90, 0), 1)
	w.add_character(c2, 1, Vector3(500 + dx, 90, 0), -1)
	return w


func _run(w: DnfWorld, ms: float) -> void:
	var t := 0.0
	while t < ms:
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS


func _status_basics() -> void:
	print("== 异常状态")
	var w := _world("swordman_weaponmaster", "fighter_striker")
	var a: DnfCharacter = w.chars[0]
	var b: DnfCharacter = w.chars[1]
	_run(w, 100)
	b.apply_status("stun", 1000.0)
	check(b.state == S.HIT, "眩晕进入硬直（%s）" % b.state_name())
	b.inp.press(K.RIGHT)
	_run(w, 500)
	check(b.state == S.HIT and absf(b.pos.x - 570.0) < 1.0, "眩晕中不能移动")
	_run(w, 700)
	check(b.state != S.HIT and not b.status.has("stun"), "眩晕结束恢复（%s）" % b.state_name())
	b.inp.release(K.RIGHT)
	_run(w, 200)
	b.apply_status("freeze", 600.0)
	var idx := b.ani.index
	_run(w, 300)
	check(b.ani.paused and b.ani.index == idx, "冰冻时动作定格")
	_run(w, 400)
	check(not b.status.has("freeze") and not b.ani.paused, "冰冻结束解除定格")
	b.apply_status("slow", 1000.0, {"move": 30.0, "attack": 10.0})
	check(is_equal_approx(b.rate("move"), 0.7) and is_equal_approx(b.rate("attack"), 0.9), "减速：移速 ×0.7、攻速 ×0.9（%.2f / %.2f）" % [b.rate("move"), b.rate("attack")])
	_run(w, 1100)
	check(is_equal_approx(b.rate("move"), 1.0) and not b.mods.has("move_rate"), "减速结束还原")
	var hp0 := b.hp
	b.apply_status("bleeding", 2050.0, {"dmg": 100.0}, a)
	_run(w, 2100)
	check(int(hp0 - b.hp) == 200, "出血 2 秒 2 跳共 200（实际 %d）" % int(hp0 - b.hp))
	b.apply_status("lightning", 3000.0, {"dmg": 50.0}, a)
	var info := DnfAttackInfo.new()
	info.power(0.0, 10.0)
	hp0 = b.hp
	var dealt := w.apply_hit(a, b, info)
	check(int(hp0 - b.hp) == dealt + 50, "感电：受击追加 50（扣 %d，命中 %d）" % [int(hp0 - b.hp), dealt])
	b.super_armor_ms = 1000.0
	check(not b.apply_status("stun", 500.0), "霸体时眩晕不生效")
	w.free()


func _buffs() -> void:
	print("== buff")
	var w := _world("gunner_ranger", "mage_elementalist")
	var a: DnfCharacter = w.chars[0]
	a.status.add_buff("t", 1000.0, {"phys_atk_pct": 20.0, "move_rate": 1.5, "super_armor": true})
	check(float(a.mods.get("phys_atk_pct", 0)) == 20.0 and is_equal_approx(a.rate("move"), 1.5) and a.is_super_armor(), "buff 写入 mods")
	a.status.add_buff("t", 1000.0, {"phys_atk_pct": 20.0})
	check(float(a.mods.get("phys_atk_pct", 0)) == 20.0 and not a.mods.has("move_rate") and not a.is_super_armor(), "同 key 刷新不叠加，旧效果还原")
	a.status.add_buff("d", 5000.0, {"attack_rate": 0.5}, true)
	a.status.dispel(false)
	check(not a.mods.has("phys_atk_pct") and a.mods.has("attack_rate"), "驱散只清 buff，不清减益")
	_run(w, 5100)
	check(not a.mods.has("attack_rate"), "减益到期还原")
	var fired := [0]
	a.status.add_timer(300.0, func(): fired[0] += 1, "k")
	a.status.add_timer(300.0, func(): fired[0] += 10, "k")
	_run(w, 400)
	check(fired[0] == 11, "计时器：同 key 先执行旧的（%d）" % fired[0])
	w.free()


func _guard_and_back() -> void:
	print("== 格挡 / 背击")
	var w := _world("fighter_striker", "swordman_weaponmaster")
	var a: DnfCharacter = w.chars[0]
	var g: DnfCharacter = w.chars[1]
	var hits := []
	w.hit_resolved.connect(func(h): hits.append(h))
	_run(w, 100)
	g.cast("guard", true)
	g.inp.press(K.ATTACK)
	_run(w, 50)
	var info := DnfAttackInfo.from_file("fighter_striker", "attack1")
	info.power(100.0)
	var hp0 := g.hp
	var full := w.compute_damage(a, g, info)
	w.apply_hit(a, g, info)
	check(g.state == S.SKILL and g.cur_skill != null and g.cur_skill.key == "guard", "正面攻击被格挡，不进硬直（%s）" % g.state_name())
	check(hp0 - g.hp < full * 0.5 and hits[-1].get("guard", false), "格挡减伤（%d / 全额 %d）" % [int(hp0 - g.hp), full])
	check(not hits[-1]["back"], "正面不是背击")
	a.pos.x = g.pos.x + 60.0   # 绕到身后（剑魂面朝左）
	a.facing = -1
	w.apply_hit(a, g, info)
	check(hits[-1]["back"] and g.state == S.HIT, "背后攻击：背击，格挡不生效（%s）" % g.state_name())
	check(g.now_ms() - g.last_back_hit_ms < 1.0, "记录被背击时间（逆转反击用）")
	w.free()


func _counter() -> void:
	print("== 破招")
	var w := _world("swordman_weaponmaster", "fighter_striker")
	var a: DnfCharacter = w.chars[0]
	var b: DnfCharacter = w.chars[1]
	var hits := []
	w.hit_resolved.connect(func(h): hits.append(h))
	_run(w, 100)
	b.inp.tap(K.ATTACK)
	_run(w, 34)
	check(b.state == S.ATTACK, "对手出招中（%s）" % b.state_name())
	var info := DnfAttackInfo.from_file("swordman_weaponmaster", "attack1")
	w.apply_hit(a, b, info)
	check(hits[-1]["counter"], "出招中被打 = 破招")
	_run(w, 1500)
	w.apply_hit(a, b, info)
	check(not hits[-1]["counter"], "硬直 / 站立时被打不是破招")
	w.free()


func _bulletguard() -> void:
	print("== 远程格挡")
	var w := _world("gunner_ranger", "fighter_striker", 200.0)
	var gn: DnfCharacter = w.chars[0]
	var ft: DnfCharacter = w.chars[1]
	_run(w, 100)
	gn.cast("bulletguard", true)
	_run(w, 30)
	ft.facing = -1
	var o: DnfPassiveObject = ft.spawn_object("energyball", Vector3(10, 0, 50), {"vel": Vector3(0, 0, 0), "life_ms": 50.0})
	var hp0 := gn.hp
	var full := w.compute_damage(ft, gn, o.info)
	w.apply_hit(ft, gn, o.info, o)
	check(gn.state == S.SKILL and hp0 - gn.hp < full, "投射物从正面命中：吸收伤害、不进硬直（扣 %d / 全额 %d）" % [int(hp0 - gn.hp), full])
	var melee := DnfAttackInfo.from_file("fighter_striker", "attack1")
	w.apply_hit(ft, gn, melee)
	check(gn.state == S.HIT, "近战攻击不被远程格挡（%s）" % gn.state_name())
	w.free()


func _backstep_cancel() -> void:
	print("== 派生取消")
	var w := _world("swordman_weaponmaster", "fighter_striker", 300.0)
	var a: DnfCharacter = w.chars[0]
	_run(w, 100)
	for s in a.skills.values():
		s.cooldown_ms = 0.0
	a.cast("backstep", true)
	_run(w, 50)
	a.inp.cast_slot(a.skill("gorecross").id)
	_run(w, 34)
	check(a.cur_skill != null and a.cur_skill.key == "backstep", "后跳中不能用其它技能取消（%s）" % (a.cur_skill.key if a.cur_skill else "无"))
	a.inp.tap(K.ATTACK)
	_run(w, 34)
	check(a.cur_skill != null and a.cur_skill.key == "backstepcutter", "后跳中按 X 派生后跳斩（%s）" % (a.cur_skill.key if a.cur_skill else "无"))
	w.free()


func _box_scale() -> void:
	print("== 投射物缩放")
	var w := _world("fighter_striker", "swordman_weaponmaster")
	var a: DnfCharacter = w.chars[0]
	var o: DnfPassiveObject = a.spawn_object("energyball", Vector3(40, 0, 50), {"life_ms": 1000.0})
	_run(w, 34)
	var b0: Array = o.world_atk_boxes()
	if b0.is_empty():
		check(false, "念气波有攻击框")
		w.free()
		return
	var size0: Vector3 = (b0[0] as AABB).size
	o.scale_boxes(2.0)
	var size1: Vector3 = (o.world_atk_boxes()[0] as AABB).size
	check(size1.is_equal_approx(size0 * 2.0) and o.draw_scale == Vector2(2, 2), "大小比率 200%：判定框和画面放大一倍")
	w.free()


func _objects() -> void:
	print("== 可受击 / 阻挡物件")
	var w := _world("mage_elementalist", "fighter_striker", 250.0)
	var mg: DnfCharacter = w.chars[0]
	var ft: DnfCharacter = w.chars[1]
	_run(w, 100)
	var wall: DnfPassiveObject = mg.spawn_object("", Vector3(100, 0, 0), {"life_ms": 5000.0, "hp": 3000.0,
		"body_box": [-12, -60, 0, 24, 120, 110], "blocks_projectiles": true, "blocks_movement": true})
	ft.facing = -1
	var ball: DnfPassiveObject = ft.spawn_object("energyball", Vector3(10, 0, 50), {"vel": Vector3(480, 0, 0), "life_ms": 2000.0, "pierce": false})
	var hp0 := mg.hp
	_run(w, 800)
	check(ball.dead and mg.hp == hp0, "投射物撞上冰墙消失，施法者没被打到")
	check(wall.hp < 3000.0, "冰墙被投射物扣 HP（%d）" % int(wall.hp))
	ft.inp.press(K.LEFT)
	_run(w, 2000)
	ft.inp.release(K.LEFT)
	check(ft.pos.x >= wall.pos.x + 12.0, "敌人走不过冰墙（x=%.0f 墙=%.0f）" % [ft.pos.x, wall.pos.x])
	w.free()
	# 人偶 / 分身：近战可打，分身挡投射物
	w = _world("fighter_striker", "swordman_weaponmaster", 120.0)
	ft = w.chars[0]
	var sm: DnfCharacter = w.chars[1]
	_run(w, 100)
	ft.cast("kensin", true)
	_run(w, 50)
	var clones: Array = w.objects.filter(func(o): return o.appearance_cid == "fighter_striker")
	check(clones.size() == 2 and clones[0].hittable and clones[0].blocks_projectiles, "分身：2 个、可受击、挡投射物")
	sm.facing = -1
	sm.pos.x = clones[0].pos.x + 50.0
	sm.pos.y = clones[0].pos.y
	_run(w, 700)
	sm.inp.tap(K.ATTACK)
	_run(w, 400)
	check(clones[0].dead or clones[0].hp < clones[0].hp_max, "剑魂普攻打到分身（hp %d）" % int(clones[0].hp))
	w.free()


func _physics_override() -> void:
	print("== physics.json 覆盖")
	var w := _world("swordman_weaponmaster", "fighter_striker", 600.0)
	var a: DnfCharacter = w.chars[0]
	_run(w, 50)
	a.inp.press(K.RIGHT)
	var x0 := a.pos.x
	_run(w, 500)
	var d1 := a.pos.x - x0
	var old := DnfConst.WALK_X
	check(DnfConst.apply({"WALK_X": old * 2.0, "_说明": "x", "未知": 1}) == ["WALK_X"], "apply 只覆盖已知键")
	x0 = a.pos.x
	_run(w, 500)
	var d2 := a.pos.x - x0
	DnfConst.apply({"WALK_X": old})
	check(absf(d2 / maxf(1.0, d1) - 2.0) < 0.15, "走速 ×2 后移动距离 ×2（%.0f → %.0f）" % [d1, d2])
	w.free()


func _skill_statuses() -> void:
	print("== 技能施加状态")
	_skill_status("fighter_striker", "crashlowkick", "slow", 60.0)
	_skill_status("swordman_weaponmaster", "gorecross", "bleeding", 110.0)
	_skill_status("gunner_ranger", "fastknee", "stun", 60.0)
	_skill_status("fighter_striker", "energyball", "lightning", 100.0)
	_skill_status("mage_elementalist", "launchfrosthead", "slow", 150.0)


## 多次释放直到目标出现该状态（几率技能），最多 30 次。
func _skill_status(cid: String, key: String, kind: String, dx: float) -> void:
	var got := false
	for i in 30:
		var w := _world(cid, "swordman_weaponmaster", dx)
		w.rng.seed = 1000 + i
		var a: DnfCharacter = w.chars[0]
		var b: DnfCharacter = w.chars[1]
		_run(w, 100)
		a.cast(key, true)
		var t := 0.0
		while t < 4000.0 and not got:
			w.step(DnfConst.TICK_MS)
			t += DnfConst.TICK_MS
			got = b.status.has(kind)
		w.free()
		if got:
			break
	check(got, "%s %s 命中后施加 %s" % [cid, key, kind])
