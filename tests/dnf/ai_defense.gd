extends SceneTree
## AI 防守表（开发工具）：godot --headless --path game -s res://tests/dnf/ai_defense.gd -- [职业id ...]（不给 = 全部有画像的职业）
## 在战斗世界里模拟：对手（本职业）放每个主动技能 / 普攻 / 跑攻，防守方（标准体型的剑魂，只用通用动作）站在若干相对位置，
## 在对手起手后 REACT_MS 执行一种防守，记录是否被打中。结果写进 data/ai/skills/<职业>.json 每招的 def 字段：
##   def = {"<横向档>_<纵深档>": [成功的防守选项, ...]}（按代价排序：原地不动 stay 成功 = 这个位置本来就打不到）
##   横向档 DX_BINS（以对手朝向为前方，防守方在对手前方的距离），纵深档 DY_BINS（纵深差绝对值）
## 防守选项：stay 原地 / y_away 纵深远离 / walk_away 横向后退 / backstep 后跳 / jump 起跳 / dash_away 冲刺远离。
## 防守方自己的霸体 / 无敌技能不在表里：运行时按画像 armor_ms 判断（AiExpert.defense_reflex）。
## 移动类防守与防守方职业关系不大（移速差 10% 以内，估），所以只按标准剑魂算一张表。
## 运行顺序：ai_profile.gd → ai_timing.gd → ai_ev.gd → 本工具。
const K := DnfInput.Key
const REACT_MS := 40.0                     # 高手档反应（看到起手 1~3 帧）
const DX_BINS := [30, 70, 110, 150, 200, 260, 340, 440]
const DY_BINS := [0, 25, 50]
const OPTIONS := ["stay", "y_away", "walk_away", "backstep", "jump", "dash_away"]
const MAX_MS := 3000.0
const DEFENDER := "swordman_weaponmaster"


func _initialize() -> void:
	var cids: Array = OS.get_cmdline_user_args()
	if cids.is_empty():
		for f in DirAccess.get_files_at("res://data/ai/skills"):
			if f.ends_with(".json"):
				cids.append(f.get_basename())
	for cid in cids:
		_class(cid)
	quit()


static func bin_key(dx: float, dy: float) -> String:
	var bx: int = DX_BINS[-1]
	for b in DX_BINS:
		if dx <= float(b) + 20.0:
			bx = b
			break
	var by: int = DY_BINS[-1]
	for b in DY_BINS:
		if dy <= float(b) + 12.0:
			by = b
			break
	return "%d_%d" % [bx, by]


func _class(cid: String) -> void:
	var path := "res://data/ai/skills/%s.json" % cid
	var prof = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not prof is Dictionary:
		return
	var t0 := Time.get_ticks_msec()
	var cells := 0
	for key in prof:
		var e = prof[key]
		if not e is Dictionary or e.get("buff", true) or not e.has("dx_max") or float(e.get("t_start", -1.0)) < 0.0:
			continue
		var def := {}
		for dx in DX_BINS:
			if float(dx) > float(e["dx_max"]) + 80.0:
				continue
			for dy in DY_BINS:
				if float(dy) > float(e.get("dy_max", 12.0)) + 30.0:
					continue
				var ok: Array = []
				for opt in OPTIONS:
					var r := _sim(cid, String(key), float(dx), float(dy), opt)
					if r < 0:
						ok = []
						break   # 这招放不出来（状态 / 条件不满足）
					if r == 0:
						ok.append(opt)
					if opt == "stay" and r == 0:
						break   # 原地都打不到：不用再试
				def["%d_%d" % [dx, dy]] = ok
				cells += 1
		if not def.is_empty():
			e["def"] = def
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(prof, " ", false))
	f.close()
	print("== %s：%d 个位置格，%.1f 秒" % [cid, cells, (Time.get_ticks_msec() - t0) / 1000.0])


## 返回 1 = 被打中，0 = 没被打中，-1 = 这招放不出来
func _sim(cid: String, key: String, dx: float, dy: float, opt: String) -> int:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	w.rng.seed = 11
	w.stage_rect = Rect2(-4000, -500, 9000, 1500)
	root.add_child(w)
	var atk := w.add_character(cid, 0, Vector3(1000, 200, 0), 1)
	var dfn := w.add_character(DEFENDER, 1, Vector3(1000 + dx, 200 + dy, 0), -1)
	for s in atk.skills.values():
		s.cooldown_ms = 0.0
	var hit := {"v": false}
	dfn.damaged.connect(func(_a, _i, _d): hit["v"] = true)
	var ok := false
	match key:
		"_attack":
			atk.inp.tap(K.ATTACK)
			ok = true
		"_dashattack":
			atk.to_state(DnfCharacter.State.DASH)
			atk.start_dash_attack()
			ok = true
		_:
			ok = atk.has_skill(key) and atk.cast(key, true)
	if not ok:
		w.free()
		return -1
	var t := 0.0
	var acted := false
	var away := K.RIGHT   # 防守方在对手右边（前方），远离 = 向右
	while t < MAX_MS:
		if not acted and t >= REACT_MS:
			acted = true
			match opt:
				"y_away":
					dfn.inp.press(K.DOWN)
				"walk_away":
					dfn.inp.press(away)
				"backstep":
					if dfn.has_skill("backstep"):
						dfn.cast("backstep", true)
				"jump":
					dfn.inp.tap(K.JUMP)
				"dash_away":
					dfn.inp.tap(away)
		if opt == "dash_away" and acted and t >= REACT_MS + 2.0 * DnfConst.TICK_MS and t < REACT_MS + 3.0 * DnfConst.TICK_MS:
			dfn.inp.press(away)   # 双击：点一下后按住
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		if hit["v"]:
			break
		var busy := not atk.is_controllable()
		for o in w.objects:
			if o.owner_char == atk:
				busy = true
				break
		if not busy and t > 300.0:
			break
	w.free()
	return 1 if hit["v"] else 0
