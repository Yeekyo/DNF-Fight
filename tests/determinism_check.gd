extends SceneTree
## 确定性自检（联机锁步前提）：godot --headless --path game -s res://tests/determinism_check.gd [-- 职业id ... | --frames N]
## 每个职业对下一个职业，在原版地图上（含地图物件 / 妖精），用固定种子生成双方按键（方向、普攻、跳跃、Z、Space、快捷栏技能），
## 同样的世界种子跑两遍，逐帧比对 StateHash.components()，报告第一处不一致的帧和字段。

const K := DnfInput.Key
const MAP_FILE := "map/deadtower/tower_pvp.map"
var frames := 1500
var fails := 0
var dump_path := ""     # --dump <文件>：写出每个对局的逐帧总校验值（跨进程比对：两个独立进程各跑一次后 diff）
var _dump: Dictionary = {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var cids: Array = []
	var i := 0
	while i < args.size():
		if args[i] == "--frames" and i + 1 < args.size():
			frames = int(args[i + 1])
			i += 2
			continue
		if args[i] == "--dump" and i + 1 < args.size():
			dump_path = args[i + 1]
			i += 2
			continue
		cids.append(args[i])
		i += 1
	var all := _all_classes()
	if cids.is_empty():
		cids = all
	print("== determinism_check（%d 帧 × 2 遍）" % frames)
	for cid in cids:
		var foe: String = all[(all.find(cid) + 1) % all.size()]
		_check(cid, foe)
	if dump_path != "":
		var fa := FileAccess.open(dump_path, FileAccess.WRITE)
		fa.store_string(JSON.stringify(_dump))
	print("DETERMINISM CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func _all_classes() -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
	var arr: Array = d if d is Array else d.get("classes", [])
	var out: Array = []
	for c in arr:
		out.append(String(c["id"]) if c is Dictionary else String(c))
	return out


func _world(p1: String, p2: String, world_seed: int) -> DnfWorld:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	root.add_child(w)
	w.set_physics_process(false)
	w.rng.seed = world_seed
	var m := DnfMap.load_map(ProjectSettings.globalize_path("res://assets_gen/pvf"), MAP_FILE)
	if m != null:
		w.set_map(m)
	var r: Rect2 = w.stage_rect
	var cx := r.get_center().x
	var cy := r.get_center().y
	w.add_character(p1, 0, Vector3(cx - 120, cy, 0), 1)
	w.add_character(p2, 1, Vector3(cx + 120, cy, 0), -1)
	return w


func _run(p1: String, p2: String) -> Array:
	var w := _world(p1, p2, 20261212)
	var inr := RandomNumberGenerator.new()
	inr.seed = hash(p1 + "|" + p2)
	var players: Array = [w.chars[0], w.chars[1]]
	var actives: Array = []
	for c in players:
		var ids: Array = []
		for id in c.skills.keys():
			if not c.skills[id].is_passive():
				ids.append(id)
		ids.sort()
		actives.append(ids)
	var out: Array = []
	for f in frames:
		for pi in 2:
			_drive(players[pi], players[1 - pi], actives[pi], inr, f)
		w.step(DnfConst.TICK_MS)
		out.append(StateHash.components(w))
	_last_hp = [players[0].hp / maxf(1.0, players[0].hp_max), players[1].hp / maxf(1.0, players[1].hp_max)]
	w.free()
	return out


var _last_hp: Array = [1.0, 1.0]


## 一帧的按键（只用测试自己的 RNG，与世界 RNG 无关）：
##   每 CAST_EVERY 帧按顺序放下一个主动技能（放前补满 MP），保证每个技能都至少放一次；
##   其余时间随机走位（60% 朝对手）+ 普攻 / 跳 / Z / Space。
const CAST_EVERY := 40


func _drive(c: DnfCharacter, foe: DnfCharacter, actives: Array, r: RandomNumberGenerator, f: int) -> void:
	if not actives.is_empty() and f % CAST_EVERY == 0:
		c.mp = c.mp_max
		c.inp.cast_slot(int(actives[(f / CAST_EVERY) % actives.size()]))
	if r.randf() < 0.08:
		for k in [K.LEFT, K.RIGHT, K.UP, K.DOWN]:
			c.inp.release(k)
		if r.randf() < 0.6:
			c.inp.press(K.RIGHT if foe.pos.x > c.pos.x else K.LEFT)
			if absf(foe.pos.y - c.pos.y) > 10.0:
				c.inp.press(K.DOWN if foe.pos.y > c.pos.y else K.UP)
		else:
			for k in [K.LEFT, K.RIGHT, K.UP, K.DOWN]:
				if r.randf() < 0.3:
					c.inp.press(k)
	if r.randf() < 0.15:
		c.inp.tap(K.ATTACK)
	if r.randf() < 0.03:
		c.inp.tap(K.JUMP)
	if r.randf() < 0.03:
		c.inp.tap(K.SKILL)
	if r.randf() < 0.01:
		c.inp.tap(K.BUFF)


func _check(p1: String, p2: String) -> void:
	var t0 := Time.get_ticks_msec()
	var a := _run(p1, p2)
	var b := _run(p1, p2)
	var bad := -1
	var key := ""
	for f in mini(a.size(), b.size()):
		key = StateHash.first_diff(a[f], b[f])
		if key != "":
			bad = f
			break
	var sec := (Time.get_ticks_msec() - t0) / 1000.0
	if dump_path != "":
		var tot: Array = []
		for comp in a:
			var ks: Array = comp.keys()
			ks.sort()
			var v: Array = []
			for k in ks:
				v.append(comp[k])
			tot.append(hash(v))
		_dump[p1 + "|" + p2] = tot
	if bad >= 0:
		fails += 1
		print("  FAIL %-22s vs %-22s 第 %d 帧不一致：%s（%.1fs）" % [p1, p2, bad, key, sec])
	else:
		print("  ok   %-22s vs %-22s %d 帧一致（%.1fs）  结束血量 %.0f%% / %.0f%%" % [p1, p2, a.size(), sec, _last_hp[0] * 100.0, _last_hp[1] * 100.0])
