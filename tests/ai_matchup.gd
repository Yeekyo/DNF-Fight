extends SceneTree
## AI 档位对打（开发用，headless，不经过界面）：
##   godot --headless --fixed-fps 60 --path game -s res://tests/ai_matchup.gd -- <难度A> <难度B> <每职业局数> <职业...>
## 难度可以是档位名（beginner / skilled / master，测试档 legacy_master / punisher / sim_human）或 0~2.5 的连续值。
## 同职业镜像对打，双方轮流站左右，每局最多 90 秒（超时按剩余 HP% 判）。
## 另统计 A、B 两方：出招落空率（一次出了攻击框的出手期间没有命中；后跳 / 增益不算）、单次吃到连段的平均伤害（受击间隔 < 1 秒算同一套）、被确反次数（出手中或收招后 0.3 秒内被打中）。
const ACT := [DnfCharacter.State.ATTACK, DnfCharacter.State.SKILL, DnfCharacter.State.DASH_ATTACK, DnfCharacter.State.JUMP_ATTACK]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var diff: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ai/difficulty.json"))
	var pa := AiController.params_for(diff, a[0])
	var pb := AiController.params_for(diff, a[1])
	var n := int(a[2])
	var root_pvf := ProjectSettings.globalize_path("res://assets_gen/pvf")
	var map := DnfMap.load_map(root_pvf, "map/bwanga/bwanga_pvp.map")
	var tw := 0; var tt := 0
	var DS := {}   # A 方防守反射统计（AiExpert.def_stats）
	var FH := {}   # A 方每套连段的第一下被打时自己在做什么（诊断）
	var M := [{"acts": 0, "whiff": 0, "combos": 0, "combo_dmg": 0.0, "punished": 0, "hits": 0, "dmg": 0.0, "ms": 0.0}, {"acts": 0, "whiff": 0, "combos": 0, "combo_dmg": 0.0, "punished": 0, "hits": 0, "dmg": 0.0, "ms": 0.0}]
	for cid in a.slice(3):
		var wins := 0
		for i in n:
			var swap := i % 2 == 1
			var w := DnfWorld.new()
			w.draw_debug = false
			w._rules = DnfData.pvp_rules()
			w.rng.seed = 500 + i
			root.add_child(w)
			w.set_physics_process(false)
			w.set_map(map)
			var c0 := w.add_character(cid, 0, Vector3(map.starts[0].x, map.starts[0].y, 0), 1)
			var c1 := w.add_character(cid, 1, Vector3(map.starts[1].x, map.starts[1].y, 0), -1)
			var x: DnfCharacter = c1 if swap else c0
			var y: DnfCharacter = c0 if swap else c1
			var ai_a := AiController.create(x, y, pa, 900 + i * 3, root_pvf)
			var ai_b := AiController.create(y, x, pb, 901 + i * 3, root_pvf)
			var side := [x, y]
			var st := [{"acting": false, "hit": false, "act_end": -1e9, "last_dmg": -1e9, "cur": 0.0, "pun_act": false, "atk": false}, {"acting": false, "hit": false, "act_end": -1e9, "last_dmg": -1e9, "cur": 0.0, "pun_act": false, "atk": false}]
			var clock := [0.0]
			for j in 2:
				var c: DnfCharacter = side[j]
				c.hit_landed.connect(func(_t, _i, _d): st[j]["hit"] = true)
				c.damaged.connect(func(_at, _info, dmg):
					var tnow: float = clock[0]
					M[j]["dmg"] += float(dmg)
					if tnow - float(st[j]["last_dmg"]) > 250.0:
						M[j]["hits"] += 1   # 被命中次数：间隔 > 250ms 的受伤算一次（多段招算一次）
					if j == 0 and tnow - float(st[j]["last_dmg"]) > 1000.0:
						var ps: int = int(st[j].get("prev", -1))
						var cat := ("出手·起手中被打断" if not bool(st[j]["atk"]) else ("出手·命中后被反打" if bool(st[j]["hit"]) else "出手·出框后落空被打")) if ps in ACT else ("跳" if ps in [DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK] else ("倒地/起身" if ps in [DnfCharacter.State.DOWN, DnfCharacter.State.GETUP] else ("受击/浮空" if ps in [DnfCharacter.State.HIT, DnfCharacter.State.AIR] else "走位/站立")))
						if cat == "走位/站立" and ai_a.expert != null:
							cat += "·防守中" if ai_a.expert.defending() else ""
						FH[cat] = int(FH.get(cat, 0)) + 1
					if tnow - float(st[j]["last_dmg"]) > 1000.0:
						if float(st[j]["cur"]) > 0.0:
							M[j]["combos"] += 1
							M[j]["combo_dmg"] += float(st[j]["cur"])
						st[j]["cur"] = 0.0
					st[j]["cur"] = float(st[j]["cur"]) + float(dmg)
					st[j]["last_dmg"] = tnow
					if (bool(st[j]["acting"]) or tnow - float(st[j]["act_end"]) < 300.0) and not bool(st[j]["pun_act"]):
						st[j]["pun_act"] = true
						M[j]["punished"] += 1)
			var t := 0.0
			while t < 90000.0 and x.hp > 0.0 and y.hp > 0.0:
				st[0]["prev"] = x.state
				st[1]["prev"] = y.state
				ai_a.tick(DnfConst.TICK_MS)
				ai_b.tick(DnfConst.TICK_MS)
				w.step(DnfConst.TICK_MS)
				t += DnfConst.TICK_MS
				clock[0] = t
				for j in 2:
					var c: DnfCharacter = side[j]
					var acting: bool = c.state in ACT
					if acting and not bool(st[j]["acting"]):
						_settle(st[j], M[j])   # 上一次出手到这次出手之间命中过（含飞行物晚到）就不算落空
						st[j]["hit"] = false
						st[j]["pun_act"] = false
						st[j]["atk"] = false
					if acting and c.cur_atk != null:
						st[j]["atk"] = true   # 只统计真的出了攻击框的出手（后跳 / 增益 / 被打断前没出框的不算）
					if not acting and bool(st[j]["acting"]):
						st[j]["act_end"] = t
					st[j]["acting"] = acting
			for j in 2:
				M[j]["ms"] += t
				_settle(st[j], M[j])
				if float(st[j]["cur"]) > 0.0:
					M[j]["combos"] += 1
					M[j]["combo_dmg"] += float(st[j]["cur"])
			if ai_a.expert != null:
				for k in ai_a.expert.def_stats:
					DS[k] = int(DS.get(k, 0)) + int(ai_a.expert.def_stats[k])
			if x.hp / x.hp_max > y.hp / y.hp_max + 0.001:
				wins += 1
			w.free()
		tw += wins; tt += n
		print("WR %-22s %s 对 %s：%d/%d 胜" % [cid, a[0], a[1], wins, n])
	if not DS.is_empty():
		print("DEFSTAT %s：看到出手 %d  躲 %d  原地安全 %d  无解 %d  霸体换招 %d  自己忙 %d  无表 %d  在背后 %d" % [a[0], DS.get("seen", 0), DS.get("acted", 0), DS.get("safe", 0), DS.get("none", 0), DS.get("counter", 0), DS.get("busy", 0), DS.get("nodata", 0), DS.get("behind", 0)])
	var nd := []
	for k in DS:
		if String(k).begins_with("nd_"):
			nd.append("%s×%d" % [String(k).substr(3), DS[k]])
	if not FH.is_empty():
		print("FIRSTHIT %s：%s" % [a[0], str(FH)])
	if not nd.is_empty():
		print("NODATA ", " ".join(nd))
	print("WR 合计 %s 对 %s：%.0f%%（%d/%d）" % [a[0], a[1], 100.0 * tw / maxf(1, tt), tw, tt])
	for j in 2:
		var m: Dictionary = M[j]
		print("DEF %s：每分钟被命中 %.1f 次  每局受伤 %.0f" % [a[j], 60000.0 * m["hits"] / maxf(1.0, m["ms"]), m["dmg"] / maxf(1, tt)])
		print("MET %s：落空率 %.0f%%（%d/%d 次出手）  单次吃连段平均伤害 %.0f（%d 套）  被确反 %d 次（每局 %.1f）" % [a[j], 100.0 * m["whiff"] / maxf(1, m["acts"]), m["whiff"], m["acts"],
			m["combo_dmg"] / maxf(1, m["combos"]), m["combos"], m["punished"], float(m["punished"]) / maxf(1, tt)])
	quit()


static func _settle(st: Dictionary, m: Dictionary) -> void:
	if bool(st["atk"]):
		m["acts"] += 1
		if not bool(st["hit"]):
			m["whiff"] += 1
	st["atk"] = false
