extends SceneTree
## AI 出招收益表（开发工具，自对战统计）：
##   godot --headless --fixed-fps 60 --path game -s res://tests/dnf/ai_ev.gd -- <每个对手每职业局数> [职业id ...]
## 被统计方用高手参数（默认关掉 ev 修正学基础表；环境变量 EV_ONPOLICY=1 时带着当前表再学一轮），对手轮流用 legacy_master / skilled / sim_human
## （不用验收对手 punisher，避免对着验收对手过拟合）。同职业镜像，双方轮流站左右。
## 每次被统计方开始出招（技能 / 普攻 / 跑攻 / 跳攻），记录：招式 key、横向距离段、对手当时是否处于破绽；
## 之后 EV_WINDOW 毫秒内“我造成的伤害 − 我受到的伤害”。按 key × 距离段 × 破绽 汇总成 [次数, 平均收益]，
## 写入 data/ai/skills/<职业>.json 每招的 "ev" 字段：{"open": {段: [n, 均值]}, "neutral": {...}}。
## AiController._attack 用它给技能打分（ev_weight），AiExpert 用它决定当前距离是否值得出手。技能 / 内核 / AI 改动后重跑。

const S := DnfCharacter.State
const ACT := [S.ATTACK, S.SKILL, S.DASH_ATTACK, S.JUMP_ATTACK]
const EV_WINDOW := 1200.0
const BUCKETS := [80, 160, 260, 400, 99999]
const OPPONENTS := ["legacy_master", "skilled", "sim_human"]


static func bucket(adx: float) -> int:
	for i in BUCKETS.size():
		if adx < BUCKETS[i]:
			return i
	return BUCKETS.size() - 1


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if not a.is_empty() else 20
	var cids: Array = a.slice(1)
	if cids.is_empty():
		for f in DirAccess.get_files_at("res://data/ai/skills"):
			if f.ends_with(".json"):
				cids.append(f.get_basename())
	var diff: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ai/difficulty.json"))
	var learner := AiController.params_for(diff, "master")
	if OS.get_environment("EV_ONPOLICY") == "":   # 默认：关掉收益修正学基础表；EV_ONPOLICY=1 时按当前表的策略再学一轮（表与实际行为对齐）
		learner["ev_weight"] = 0.0
		learner["ev_hold"] = 0.0
	var root_pvf := ProjectSettings.globalize_path("res://assets_gen/pvf")
	var map := DnfMap.load_map(root_pvf, "map/bwanga/bwanga_pvp.map")
	for cid in cids:
		var acc := {}   # key → {"open"/"neutral" → {bucket → [n, sum]}}
		var casts := 0
		for opp in OPPONENTS:
			var po := AiController.params_for(diff, opp)
			for i in n:
				casts += _game(cid, learner, po, i, map, root_pvf, acc)
		_write(cid, acc)
		print("== %s 出招样本 %d" % [cid, casts])
	quit()


func _game(cid: String, pa: Dictionary, pb: Dictionary, i: int, map, root_pvf: String, acc: Dictionary) -> int:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	w.rng.seed = 7000 + i
	root.add_child(w)
	w.set_physics_process(false)
	w.set_map(map)
	var swap := i % 2 == 1
	var c0 := w.add_character(cid, 0, Vector3(map.starts[0].x, map.starts[0].y, 0), 1)
	var c1 := w.add_character(cid, 1, Vector3(map.starts[1].x, map.starts[1].y, 0), -1)
	var me: DnfCharacter = c1 if swap else c0
	var foe: DnfCharacter = c0 if swap else c1
	var ai_a := AiController.create(me, foe, pa, 3100 + i * 7, root_pvf)
	var ai_b := AiController.create(foe, me, pb, 3101 + i * 7, root_pvf)
	var open: Array = []   # 进行中的样本 [t0, key, open, bucket, dealt0, taken0]
	var dealt := [0.0]
	var taken := [0.0]
	foe.damaged.connect(func(att, _i, d):
		if att == me or (att is DnfSummon and att.owner_char == me):
			dealt[0] += float(d))
	me.damaged.connect(func(_att, _i, d): taken[0] += float(d))
	var t := 0.0
	var was := false
	var count := 0
	while t < 90000.0 and me.hp > 0.0 and foe.hp > 0.0:
		ai_a.tick(DnfConst.TICK_MS)
		ai_b.tick(DnfConst.TICK_MS)
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		var acting: bool = me.state in ACT
		if acting and not was:
			var key := "_attack"
			match me.state:
				S.SKILL:
					key = me.cur_skill.key if me.cur_skill != null else ""
				S.DASH_ATTACK:
					key = "_dashattack"
				S.JUMP_ATTACK:
					key = "_jumpattack"
			if key != "":
				var snap := ai_a.seen()
				open.append([t, key, ai_a.foe_open(snap) or bool(snap["down"]), bucket(absf(foe.pos.x - me.pos.x)), dealt[0], taken[0]])
		was = acting
		while not open.is_empty() and t - float(open[0][0]) >= EV_WINDOW:
			_add(acc, open.pop_front(), dealt[0], taken[0])
			count += 1
	for o in open:
		_add(acc, o, dealt[0], taken[0])
		count += 1
	w.free()
	return count


static func _add(acc: Dictionary, o: Array, dealt: float, taken: float) -> void:
	var v := (dealt - float(o[4])) - (taken - float(o[5]))
	var k: String = o[1]
	var side := "open" if o[2] else "neutral"
	if not acc.has(k):
		acc[k] = {"open": {}, "neutral": {}}
	var b := str(o[3])
	var cell: Array = acc[k][side].get(b, [0, 0.0])
	cell[0] += 1
	cell[1] += v
	acc[k][side][b] = cell


func _write(cid: String, acc: Dictionary) -> void:
	var path := "res://data/ai/skills/%s.json" % cid
	var prof = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not prof is Dictionary:
		return
	for k in prof:
		if prof[k] is Dictionary:
			prof[k].erase("ev")
	for k in acc:
		if not prof.has(k):
			continue
		var ev := {"open": {}, "neutral": {}}
		for side in ["open", "neutral"]:
			for b in acc[k][side]:
				var cell: Array = acc[k][side][b]
				ev[side][b] = [int(cell[0]), snappedf(float(cell[1]) / maxf(1.0, float(cell[0])), 1.0)]
		prof[k]["ev"] = ev
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(prof, " ", false))
	f.close()
