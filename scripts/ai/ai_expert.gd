class_name AiExpert
extends RefCounted
## 防守优先、等待时机（difficulty.json 里 expert = true；熟练、高手都开，力度按参数插值）。由 AiController 在决策时优先调用，
## 返回 true 表示已处理；返回 false 交给原来的进攻逻辑（通用策略或练习场 APC 原版脚本）——熟练档的“偶尔贪刀”就来自这里。
## 只用看得到的信息：对手的位置 / 动作 / 正在放的技能（反应延迟后的快照）、对手职业的技能画像
## （data/ai/skills/<职业>.json，相当于“懂这个职业”）、本局观察到的对手习惯。不读对手按键，不加属性。
##
## 局势状态机（每次决策按优先级；括号里是控制力度的参数）：
##   防守（evade）：对手出招且我在其射程内 → 有格挡 / 反击技能就用，直线招纵深错位，跳攻 / 对空不跳而后退，近身招后跳或拉开；
##     起身被贴脸 → 无敌 / 霸体技能（本局实测学到）或后跳脱身
##   确反（punish）：对手打空或收招 → 最快能打到的招，够不着就冲上去；命中后按路线连段（_combo_step，确认命中即输入）
##   压制（patience）：对手倒地 → 站在其起身快速反打范围外等待，不乱按
##   撤退（patience）：我方血少，或对手觉醒可用 → 拉开到觉醒 / 常规射程外，纵深游走，诱其放空
##   周旋（patience，主要阶段）：保持在对手最远有效攻击距离外一点、纵深错位；偶尔前冲再后撤引诱；只用安全招在射程边缘试探
## 出招自律在 AiController：确反招只在对手破绽中用（patience）、打空立刻拉开（patience）。
## 适应：按对手本局跳跃比例提高对空；对手本局常用的技能起手时更早躲。

const K := DnfInput.Key
const S := DnfCharacter.State
const MARGIN := 30.0          # 估：站在对手攻击距离外的余量
const DASH_REACH := 170.0     # 估：冲刺一下大约能多够到的距离
const FAST_MS := 220.0        # 估：算作“快速反打”的起手时间
const Y_OFFSET := 34.0        # 估：纵深错位距离（多数直线招 dy_max 12~24）
const LINE_DY := 20.0         # 估：dy_max 不超过它、横向射程 ≥ 150 的招算“直线招”
const GUARD_KEYS := ["bulletguard", "guard", "holycounter", "aurashield"]

var ai                        # AiController
var foe_prof := {}
var foe_awk := ""
var used_at := {}             # 对手技能 key → 观察到使用的时刻（按画像冷却推算何时再可用）
var stats := {"jump": 0, "dash": 0, "acts": 0}
var skill_use := {}
var escape := {"backstep": true}   # 我方脱身技：后跳 + 本局实测起手 300ms 内霸体 / 无敌的技能
var _prev := {}
var _cast_key := ""
var _cast_t := 0.0
var _y_side := 1
var _feint_at := 0.0
var _getup_t := -1e9
var _me_prev_state := -1
# ---- 出招规则（tempo，第二轮）：只在对手破绽中 / 起手期内对手打不到我 / 起手有霸体无敌覆盖 时开始没有霸体的招
var _foe_v := 300.0           # 观察到的对手横向移动速度（px/s，取近期最大值，估初值）
var _prev_x := 0.0
var _prev_t := -1.0
var _engage: Array = []       # 对手开始出手时的横向距离（最近 12 次）→ 预判其出手距离
var reversal: Array = []      # 起手被霸体 / 无敌覆盖的攻击技（起身反击用，来自画像时序 armor_ms）
# 第三轮：防守表反射 + 纵深纪律（difficulty.json def_table / def_react_ms / depth_disc）
const DEF_DX_BINS := [30, 70, 110, 150, 200, 260, 340, 440]   # 与 tests/dnf/ai_defense.gd 一致
const DEF_DY_BINS := [0, 25, 50]
var _def_start := -1e9        # 已处理的对手出手（起手时刻）
var _def_until := -1.0        # 防守动作进行中（AiController 不思考、不改走位）
var _gap := -1.0              # 纵深错位距离（按对手招式纵深算）
var _reach := -1.0
var _reach_t := -1e9
var def_stats := {"seen": 0, "acted": 0, "safe": 0, "none": 0, "counter": 0, "busy": 0, "nodata": 0, "behind": 0}


func on(name: String) -> bool:
	return float(ai.p.get("ex_" + name, 0.0 if name == "trade" else 1.0)) > 0.0   # ex_trade 默认关（实测后再定）


func _init(a) -> void:
	ai = a
	var f := FileAccess.get_file_as_string("res://data/ai/skills/%s.json" % a.foe.cid)
	var d = JSON.parse_string(f) if f != "" else null
	foe_prof = d if d is Dictionary else {}
	for k in foe_prof:
		if foe_prof[k] is Dictionary and foe_prof[k].get("awakening", false):
			foe_awk = k
	_y_side = 1 if a.rng.randf() < 0.5 else -1
	_feint_at = a.rng.randf_range(1500.0, 3000.0)
	for k in a.prof:
		var e = a.prof[k]
		if e is Dictionary and not e.get("buff", true) and e.has("dx_max") and not e.get("awakening", false) \
				and float(e.get("armor_ms", 0.0)) >= maxf(float(e.get("t_start", 999.0)), 100.0):
			reversal.append(k)
	for k in reversal:
		escape[k] = true


# ------------------------------------------------------------------ 防守表反射（第三轮）
func defending() -> bool:
	return ai.now < _def_until


static func def_cell(dx: float, dy: float) -> String:
	var bx: int = DEF_DX_BINS[-1]
	for b in DEF_DX_BINS:
		if dx <= float(b) + 20.0:
			bx = b
			break
	var by: int = DEF_DY_BINS[-1]
	for b in DEF_DY_BINS:
		if dy <= float(b) + 12.0:
			by = b
			break
	return "%d_%d" % [bx, by]


## 每帧调用：def_react_ms 前看到对手开始出手，按对手职业防守表（该招 × 相对位置）选成功的防守；
## 表里这个位置原地就打不到 → 不动；都躲不了 → 用起手霸体 / 无敌覆盖其命中时刻的技能换招。只看对手动作，不读按键。
func defense_reflex() -> void:
	var me: DnfCharacter = ai.me
	var s: Dictionary = ai.seen_at(ai.param("def_react_ms", ai.param("reaction_ms", 160.0)))
	if not bool(s.get("act", false)):
		return
	var start := float(s["t"]) - float(s["act_ms"])
	if absf(start - _def_start) < 40.0:
		return   # 同一次出手已处理
	_def_start = start
	def_stats["seen"] += 1
	if not ai.roll(ai.param("def_table")):
		return
	var e = foe_prof.get(String(s["act_key"]))
	if not e is Dictionary or not e.has("def"):
		def_stats["nodata"] += 1
		def_stats["nd_" + String(s["act_key"])] = int(def_stats.get("nd_" + String(s["act_key"]), 0)) + 1
		return
	var rdx := (me.pos.x - float(s["x"])) * float(s["fx"])   # 我在对手前方的距离（以对手朝向为前）
	if rdx < -30.0:
		def_stats["behind"] += 1
		return
	var ady := absf(me.pos.y - float(s["y"]))
	var ok = (e["def"] as Dictionary).get(def_cell(maxf(rdx, 0.0), ady))
	if ok == null or "stay" in ok:
		def_stats["safe"] += 1
		return   # 这个位置本来就打不到
	if not me.is_controllable():
		def_stats["busy"] += 1
		return   # 自己在出手 / 受击中：来不及了
	var away := signi(int(me.pos.x - float(s["x"])))
	if away == 0:
		away = int(s["fx"])
	for opt in ok:
		if _do_def(String(opt), away, float(s["y"])):
			def_stats["acted"] += 1
			return
	# 表里都躲不了：起手霸体 / 无敌能覆盖对手命中时刻的技能换招
	var left: float = float(e.get("t_start", 200.0)) - (ai.now - start)
	for k in reversal:
		if _usable(k) and float(ai.prof[k].get("armor_ms", 0.0)) >= left + 40.0:
			if ai.use_skill(k):
				def_stats["counter"] += 1
				_def_until = ai.now + 200.0
				return
	def_stats["none"] += 1


func _do_def(opt: String, away: int, foe_y: float) -> bool:
	var me: DnfCharacter = ai.me
	ai._plan.clear()
	ai._combo_until = -1.0
	match opt:
		"y_away":
			var yd := signi(int(me.pos.y - foe_y))
			if yd == 0:
				yd = _y_side
			if ai.world != null:
				var r: Rect2 = ai.world.stage_rect
				if r.size.y > 0.0 and (me.pos.y + yd * 40.0 < r.position.y + 6.0 or me.pos.y + yd * 40.0 > r.end.y - 6.0):
					return false   # 那边没地方了：换下一个选项
			ai._move = Vector2i(0, yd)
			ai.plan(320.0, "move", Vector2i.ZERO)
			_def_until = ai.now + 320.0
		"walk_away":
			ai._move = Vector2i(away, 0)
			ai.plan(360.0, "move", Vector2i.ZERO)
			_def_until = ai.now + 360.0
		"backstep":
			var sk: DnfSkill = me.skill("backstep")
			if sk == null or not sk.can_use():
				return false
			ai._move = Vector2i.ZERO
			if me.facing != -away:   # 后跳向背后：先面向对手
				me.inp.tap(K.RIGHT if -away > 0 else K.LEFT)
				ai.plan(DnfConst.TICK_MS, "slot", sk.id)
			else:
				ai.plan(0.0, "slot", sk.id)
			_def_until = ai.now + 380.0
		"jump":
			ai._move = Vector2i(away, 0)
			me.inp.tap(K.JUMP)
			ai.plan(450.0, "move", Vector2i.ZERO)
			_def_until = ai.now + 450.0
		"dash_away":
			ai._move = Vector2i.ZERO
			me.inp.tap(K.RIGHT if away > 0 else K.LEFT)
			ai.plan(DnfConst.TICK_MS * 2.0, "move", Vector2i(away, 0))
			ai.plan(450.0, "move", Vector2i.ZERO)
			_def_until = ai.now + 450.0
		_:
			return false
	return true


## 不往对手正在出的招里送（第三轮 no_trade）：对手已经起手（def_react_ms 前看到）、按其防守表这招能打到我现在的位置、
## 且会比我这招先命中 → 不开始这招（交给 defense_reflex 躲）。例外：我这招起手霸体 / 无敌覆盖对手命中时刻；对手已在收招（确反机会）。
## 另外对手霸体出手中不去硬碰。只用看得到的对手动作，不读按键。
func trade_risk(key: String, e) -> bool:
	if not e is Dictionary:
		return false
	var s: Dictionary = ai.seen_at(ai.param("def_react_ms", ai.param("reaction_ms", 160.0)))
	if not bool(s.get("act", false)):
		return false
	var fe = foe_prof.get(String(s["act_key"]))
	if not fe is Dictionary:
		return bool(s["sa"])
	var elapsed: float = ai.now - (float(s["t"]) - float(s["act_ms"]))
	if elapsed > float(fe.get("body_end", fe.get("t_start", 200.0))) + 30.0:
		return false   # 对手已在收招：这是确反机会
	var my_armor := float(e.get("armor_ms", 0.0))
	if bool(s["sa"]):
		return my_armor < 150.0   # 对手霸体出手中：没霸体的招别碰
	var foe_left: float = float(fe.get("t_start", 200.0)) - elapsed
	if my_armor >= foe_left + 40.0:
		return false
	var me: DnfCharacter = ai.me
	var rdx := (me.pos.x - float(s["x"])) * float(s["fx"])
	if rdx < -30.0 or not fe.has("def"):
		return false
	var okl = (fe["def"] as Dictionary).get(def_cell(maxf(rdx, 0.0), absf(me.pos.y - float(s["y"]))))
	if okl == null or "stay" in okl:
		return false   # 对手这招打不到我现在的位置
	return float(e.get("t_start", 300.0)) + 20.0 >= foe_left   # 我这招不比他先打到


## 出手选择（第三轮）：对手没破绽、我在对手射程内时，起手受霸体 / 无敌保护的招更值得出（换招占优），
## 起手慢又没保护的招降权（armor_pref）；按对手近期横向速度预判命中时的距离，届时够不着的不出（lead_aim）。
func offense_mul(key: String, e: Dictionary, adx: float, open: bool) -> float:
	var m := 1.0
	if ai.param("lead_aim") > 0.0 and not open:
		var t_hit := float(e.get("t_hit", e.get("t_start", 300.0)))
		var pdx := adx + _foe_vx_away() * t_hit / 1000.0
		if pdx > float(e.get("dx_max", 120.0)) + 10.0 or pdx < float(e.get("dx_min", 0.0)) - 25.0:
			return 0.0
	var ap: float = ai.param("armor_pref")
	if ap > 0.0 and not open and adx <= threat() + 20.0:
		var armor := float(e.get("armor_ms", 0.0))
		var ts := float(e.get("t_start", 300.0))
		if armor >= ts and armor >= 80.0:
			m *= 1.0 + ap
		elif ts > 120.0:
			m *= 1.0 / (1.0 + ap)
	return m


## 对手近期“远离我”方向的横向速度（px/s，正 = 远离；只看位置变化）
func _foe_vx_away() -> float:
	var h: Array = ai._hist
	if h.size() < 8:
		return 0.0
	var a: Dictionary = h[-1]["s"]
	var b: Dictionary = h[-7]["s"]
	var dt: float = (float(h[-1]["t"]) - float(h[-7]["t"])) / 1000.0
	if dt <= 0.0:
		return 0.0
	var dir := signf(float(a["x"]) - ai.me.pos.x)
	return (float(a["x"]) - float(b["x"])) / dt * dir


## 纵深纪律：错开的纵深距离（对手多数招 dy_max 不超过 24 → 30，否则 52；估）
func depth_gap() -> float:
	if _gap < 0.0:
		var n := 0
		var wide := 0
		for k in foe_prof:
			var e = foe_prof[k]
			if e is Dictionary and not e.get("buff", true) and e.has("dy_max"):
				n += 1
				if float(e["dy_max"]) > 24.0:
					wide += 1
		_gap = 52.0 if n > 0 and float(wide) / n >= 0.35 else 30.0
	return _gap


## 走位时的纵深方向（-1 / 0 / 1）：保持在对手纵深线 ± depth_gap 的一侧
func depth_dir() -> int:
	var me: DnfCharacter = ai.me
	var ty: float = ai.foe.pos.y + depth_gap() * _y_side
	if ai.world != null:
		var r: Rect2 = ai.world.stage_rect
		if r.size.y > 0.0 and (ty < r.position.y + 8.0 or ty > r.end.y - 8.0):
			_y_side = -_y_side
			ty = ai.foe.pos.y + depth_gap() * _y_side
	return 0 if absf(ty - me.pos.y) <= 8.0 else signi(int(ty - me.pos.y))


func reach_cached() -> float:
	if ai.now - _reach_t > 500.0:
		_reach = _my_reach()
		_reach_t = ai.now
	return _reach


func tempo() -> float:
	return ai.param("tempo")


# ------------------------------------------------------------------ 每帧观察
func observe(_dt: float) -> void:
	var s: Dictionary = ai.seen()
	var st := int(s["state"])
	if st != int(_prev.get("state", -1)):
		if st == S.JUMP:
			stats["jump"] += 1
			stats["acts"] += 1
		elif st == S.DASH:
			stats["dash"] += 1
			stats["acts"] += 1
	var sk := String(s.get("skill_key", ""))
	if sk != "" and sk != String(_prev.get("skill_key", "")):
		used_at[sk] = ai.now
		skill_use[sk] = int(skill_use.get(sk, 0)) + 1
		stats["acts"] += 1
	var started := (sk != "" and sk != String(_prev.get("skill_key", ""))) \
		or (st in [S.ATTACK, S.DASH_ATTACK, S.JUMP_ATTACK] and int(_prev.get("state", -1)) != st)
	if started:
		_engage.append(absf(float(s["x"]) - ai.me.pos.x))
		if _engage.size() > 12:
			_engage.pop_front()
	# 对手移速：只看位置变化（看得到的信息）；行走 / 冲刺中取近期最大值并缓慢回落
	var t_obs: float = ai.now
	if _prev_t >= 0.0 and t_obs > _prev_t and st in [S.MOVE, S.DASH]:
		var v: float = absf(float(s["x"]) - _prev_x) / ((t_obs - _prev_t) / 1000.0)
		if v < 1500.0:
			_foe_v = clampf(maxf(_foe_v * 0.998, v), 150.0, 700.0)
	_prev_x = float(s["x"])
	_prev_t = t_obs
	_prev = s
	var me: DnfCharacter = ai.me
	if me.state == S.SKILL and me.cur_skill != null:
		if _cast_key != me.cur_skill.key:
			_cast_key = me.cur_skill.key
			_cast_t = ai.now
		elif ai.now - _cast_t < 300.0 and (me.is_super_armor() or me.is_invincible()):
			escape[_cast_key] = true
	else:
		_cast_key = ""
	if _me_prev_state == S.GETUP and me.state != S.GETUP:
		_getup_t = ai.now
	_me_prev_state = me.state
	if on("route"):
		_combo_step()


func anti_air_bonus() -> float:
	return clampf(float(stats["jump"]) / maxf(4.0, float(stats["acts"])), 0.0, 0.4)


## AiController._attack 的打分修正：追打时偏向能继续挑空的招、少用会把人打倒的招（倒地后连段就断了）。
func score_mul(_key: String, e: Dictionary, mode: String) -> float:
	# 不换招：对手正在出招、我在其射程内时，只出“比对手先打到”的招（起手 < 对手剩余起手），否则不出（交给防守 / 拉开）
	if mode == "normal" and on("trade"):
		var s: Dictionary = ai.seen()
		if bool(s["attacking"]) and _in_reach(s, absf(float(s["x"]) - ai.me.pos.x), absf(float(s["y"]) - ai.me.pos.y)):
			var fe = foe_prof.get(String(s.get("skill_key", "")), foe_prof.get("_attack"))
			var left := 0.0
			if fe is Dictionary:
				left = float(fe.get("t_hit", 200.0)) - float(s["progress"]) * float(fe.get("dur", 600.0))
			if float(e.get("t_hit", 300.0)) >= left:
				return 0.0 if ai.roll(ai.param("guard", ai.param("evade"))) else 1.0
			return 1.5
	if mode in ["air", "follow"]:
		var m := 1.5 if e.get("launch", false) else 1.0
		if e.get("down", false) and ai.foe.hp / maxf(1.0, ai.foe.hp_max) > 0.15:
			m *= 0.7
		return m
	return 1.0


## 连段：确认命中后按路线连续输入（真人连段靠练熟的按法，不等反应）。命中后 0.6 秒内、对手确实在浮空 / 硬直，每 3 帧接一次；
## 接不接按 combo 参数（熟练“接住主要连段”、高手打满）。
func _combo_step() -> void:
	if ai.now - ai._last_hit_ms > 600.0 or ai.busy() or int(ai.now / DnfConst.TICK_MS) % 3 != 0:
		return
	var me: DnfCharacter = ai.me
	var f: DnfCharacter = ai.foe
	if not f.state in [S.HIT, S.AIR] or f.is_invincible():
		return
	if not (me.is_controllable() or me.state == S.ATTACK) or not ai.roll(ai.param("combo")):
		return
	ai._attack(absf(f.pos.x - me.pos.x), absf(f.pos.y - me.pos.y), "air" if f.state == S.AIR else "follow")


# ------------------------------------------------------------------ 决策
func think(s: Dictionary, dx: float, ady: float) -> bool:
	var me: DnfCharacter = ai.me
	var adx := absf(dx)
	var foe_busy := bool(s["skill"]) or int(s["state"]) in [S.ATTACK, S.DASH_ATTACK, S.JUMP_ATTACK]
	if (bool(s["hitstun"]) or int(s["state"]) == S.AIR) and ai.now - ai._last_hit_ms < 1500.0:
		return false   # 连段进行中：交给 _combo_step / 追打分支
	if not me.is_controllable():
		return false
	# ---- 防守
	if ai.param("def_table") <= 0.0 and bool(s["attacking"]) and _in_reach(s, adx, ady) and _reactable(s) \
			and ai.roll(ai.param("guard", ai.param("evade"))):   # 第三轮防守表开启时由 defense_reflex 每帧处理
		if _defend(s, dx):
			return true
	if ai.now - _getup_t < 400.0 and adx < 130.0 and foe_busy and ai.roll(ai.param("evade")) and _escape(dx):
		return true
	# ---- 确反
	if foe_busy and ai.foe_open(s) and ai.roll(ai.param("punish")):
		var k := _fast_hit(adx, ady, false)
		if k != "":
			return _fire(k)
		if adx < _my_reach() + DASH_REACH:
			ai.walk_to(dx, ady, 50.0, 1)
			return true
	if bool(s["attacking"]) and float(s["progress"]) > 0.3 and adx > _cur_reach(s) + 10.0 and adx < _my_reach() + DASH_REACH \
			and ai.roll(ai.param("punish")):
		ai.walk_to(dx, ady, 60.0, 1)   # 打空招：趁收招冲上去
		return true
	# 出招规则（tempo）：能安全开始的招就打，打不了就在对手威胁区外周旋（不往对手威胁区里出招）
	var strict: bool = tempo() > 0.0 and ai.param("tempo_neutral") > 0.0 and ai.roll(tempo())   # 被动周旋实测挨打更多，默认关（tempo_neutral）
	if strict and not bool(s["down"]) and ai.roll(ai.param("tempo_fire", 0.35)):
		# 非破绽时只用收招安全的招（打空也不会被确反），且按概率出手，不是见缝就打
		var ks := fast_allowed(s, adx, ady, true)
		if ks != "":
			return _fire(ks)
	# 以下是“等时机”的部分：力度 = patience（没轮到就交给原来的进攻逻辑 = 偶尔贪刀）
	if not ai.roll(ai.param("patience")):
		if strict and not bool(s["down"]):
			neutral(dx)
			return true
		return false
	# ---- 压制：对手倒地 → 起身点外等待，不乱按
	if bool(s["down"]):
		_hold(dx, maxf(threat(true), 60.0) + MARGIN, _yoff() if ai.param("depth_disc") > 0.0 else 0.0)
		return true
	# ---- 撤退
	var my_hp := me.hp / maxf(1.0, me.hp_max)
	var awk_ready := foe_awk != "" and _foe_awk_ready() and float(s["hp"]) > 0.12
	if awk_ready or (my_hp < 0.3 and my_hp < float(s["hp"])):
		var far := threat() + MARGIN + 40.0
		if awk_ready:
			far = maxf(far, float(foe_prof[foe_awk].get("dx_max", 0.0)) + MARGIN + 20.0)
		if far < 600.0:
			_hold(dx, far, maxf(Y_OFFSET, _yoff()))
			return true
	# ---- 周旋：当前距离有能打到的招就交给进攻逻辑（不空等），够不着时才周旋 / 引诱
	if not strict and _fast_hit(adx, ady, false) != "":
		return false
	var thr := threat()
	var want := thr + MARGIN if thr < 380.0 else maxf(ai._preferred, 120.0)   # 对手是远程：不追求站在射程外，纵深错位接近
	var k2 := fast_allowed(s, adx, ady, true) if strict else _fast_hit(adx, ady, true)
	if k2 != "" and (adx >= thr - 10.0 or thr >= 380.0) and ai.roll(0.45):
		return _fire(k2)   # 安全招在射程边缘试探
	if ai.now >= _feint_at and adx < want + 120.0:
		_feint_at = ai.now + ai.rng.randf_range(1800.0, 3500.0)   # 引诱：前冲半步再退
		var dir := signi(int(dx))
		ai._move = Vector2i(dir, 0)
		ai.plan(ai.rng.randf_range(150.0, 260.0), "move", Vector2i(-dir, 0))
		ai.plan(ai.rng.randf_range(420.0, 560.0), "move", Vector2i.ZERO)
		return true
	_hold(dx, want, _yoff())
	return true


## 周旋时的纵深偏移：纵深纪律开启时总是错线（depth_gap），否则只在对手有直线招时错开 Y_OFFSET
func _yoff() -> float:
	if ai.param("depth_disc") > 0.0:
		return depth_gap()
	return Y_OFFSET if _foe_has_line() else 0.0


# ------------------------------------------------------------------ 防守
## 对手这招还来得及躲吗：剩余起手时间（画像 t_hit − 已进行时长）超过 REACT_MARGIN 才躲，否则躲也晚了，不浪费动作。
const REACT_MARGIN := 120.0   # 估


func _reactable(s: Dictionary) -> bool:
	var e = foe_prof.get(String(s.get("skill_key", "")), foe_prof.get("_attack"))
	if not e is Dictionary:
		return false
	var elapsed := float(s["progress"]) * float(e.get("dur", 600.0))
	return float(e.get("t_hit", 200.0)) - elapsed > REACT_MARGIN


func _in_reach(s: Dictionary, adx: float, ady: float) -> bool:
	var key := String(s.get("skill_key", ""))
	var e = foe_prof.get(key, foe_prof.get("_attack"))
	if not e is Dictionary:
		return adx < 150.0
	var bonus := 30.0 if int(skill_use.get(key, 0)) >= 3 else 15.0   # 常用技能更早躲
	return adx <= float(e.get("dx_max", 120.0)) + bonus and ady <= float(e.get("dy_max", 12.0)) + 12.0


func _defend(s: Dictionary, dx: float) -> bool:
	var me: DnfCharacter = ai.me
	var dir := signi(int(dx))
	for k in GUARD_KEYS:   # 有格挡 / 反击技能就用
		var g: DnfSkill = me.skill(k)
		if g != null and g.can_use():
			if dir != 0 and dir != me.facing:
				ai.plan(0.0, "tap", K.RIGHT if dir > 0 else K.LEFT)
			ai.use_skill(k)
			if k == "guard":
				ai.plan(DnfConst.TICK_MS * 3.0, "press", K.ATTACK)
				ai.plan(650.0, "release", K.ATTACK)
			return true
	var e = foe_prof.get(String(s.get("skill_key", "")), {})
	var line: bool = e is Dictionary and float(e.get("dy_max", 99.0)) <= LINE_DY and float(e.get("dx_max", 0.0)) >= 150.0
	if line:   # 直线招：纵深错位
		var top: float = ai.world.stage_rect.position.y if ai.world != null else 0.0
		_y_side = -1 if me.pos.y - top > 50.0 and (_y_side < 0 or ai.rng.randf() < 0.5) else 1
		ai._move = Vector2i(0, _y_side)
		ai.plan(280.0, "move", Vector2i.ZERO)
		return true
	if bool(s["air"]):   # 跳攻 / 对空：不跳，往后退
		ai._move = Vector2i(-dir, 0)
		ai.plan(300.0, "move", Vector2i.ZERO)
		return true
	return _escape(dx)


func _escape(dx: float) -> bool:
	var me: DnfCharacter = ai.me
	var dir := signi(int(dx))
	if ai.param("reversal") > 0.0 and ai.roll(ai.param("reversal")):   # 起身 / 被压制：先用起手有霸体无敌、且够得到对手的攻击技反打
		var adx := absf(dx)
		var ady := absf(ai.foe.pos.y - me.pos.y)
		for k in reversal:
			if _usable(k) and t_at(ai.prof[k], adx, ady) >= 0.0:
				return ai.use_skill(k)
	for k in escape:
		var sk: DnfSkill = me.skill(k)
		if sk != null and sk.can_use():
			if k == "backstep" and dir != 0 and dir != me.facing:
				ai.plan(0.0, "tap", K.RIGHT if dir > 0 else K.LEFT)
			ai.use_skill(k)
			return true
	ai._move = Vector2i(-dir, 0)
	ai.plan(320.0, "move", Vector2i.ZERO)
	return true


# ------------------------------------------------------------------ 走位
## 横向保持 want、纵深偏移 yoff（0 = 对齐）；在区间内就停（AiController 会自动转身面向对手）。
func _hold(dx: float, want: float, yoff: float) -> void:
	var me: DnfCharacter = ai.me
	var dir := signi(int(dx))
	var adx := absf(dx)
	var mx := 0
	if adx > want + 25.0:
		mx = dir
	elif adx < want - 25.0:
		mx = -dir
	var ty: float = ai.foe.pos.y + yoff * _y_side
	if ai.world != null:
		var r: Rect2 = ai.world.stage_rect
		if r.size.y > 0.0 and (ty < r.position.y + 8.0 or ty > r.end.y - 8.0):
			_y_side = -_y_side
			ty = ai.foe.pos.y + yoff * _y_side
	var my := 0
	if absf(ty - me.pos.y) > 8.0:
		my = signi(int(ty - me.pos.y))
	ai._move = Vector2i(mx, my)


# ------------------------------------------------------------------ 工具
func _foe_ready(k: String, e: Dictionary) -> bool:
	return not used_at.has(k) or ai.now - float(used_at[k]) >= float(e.get("cd", 0.0))


## 对手此刻（按观察推算冷却）可用的常规最远攻击距离；fast_only 只算起手快的招（起身反打）。
func threat(fast_only := false) -> float:
	var r := 0.0
	for k in foe_prof:
		var e = foe_prof[k]
		if not e is Dictionary or e.get("buff", true) or e.get("awakening", false) or not e.has("dx_max") or k == "_dashattack":
			continue
		if fast_only and float(e.get("t_hit", 999.0)) > FAST_MS:
			continue
		if _foe_ready(k, e):
			r = maxf(r, float(e["dx_max"]))
	return r


func _foe_has_line() -> bool:
	for k in foe_prof:
		var e = foe_prof[k]
		if e is Dictionary and not e.get("buff", true) and e.has("dx_max") and float(e.get("dy_max", 99.0)) <= LINE_DY \
				and float(e["dx_max"]) >= 150.0 and _foe_ready(k, e):
			return true
	return false


func _foe_awk_ready() -> bool:
	var sk: DnfSkill = ai.foe.skill(foe_awk)
	return sk != null and sk.cooldown_ms <= 0.0


func _range_of(k: String) -> float:
	var e = foe_prof.get(k)
	return float(e.get("dx_max", 120.0)) if e is Dictionary else 120.0


func _cur_reach(s: Dictionary) -> float:
	var k := String(s.get("skill_key", ""))
	return _range_of(k) if k != "" else _range_of("_attack")


func _usable(k: String) -> bool:
	if k == "_attack":
		return true
	if k == "_dashattack":
		return ai.me.state == S.DASH
	var sk: DnfSkill = ai.me.skill(k)
	return sk != null and sk.can_use()


func _my_reach() -> float:
	var r := 0.0
	for k in ai.prof:
		var e = ai.prof[k]
		if e is Dictionary and not e.get("buff", true) and not e.get("awakening", false) and e.has("dx_max") and _usable(k):
			r = maxf(r, float(e["dx_max"]))
	return r


## 当前距离能打到、起手最快的招（同速取伤害高的）；safe_only 只挑安全招（周旋试探用）。
func _fast_hit(adx: float, ady: float, safe_only: bool) -> String:
	var best := ""
	var best_t := 1e9
	var best_d := 0.0
	for k in ai.prof:
		var e = ai.prof[k]
		if not e is Dictionary or e.get("buff", true) or not e.has("dx_max"):
			continue
		if e.get("awakening", false) and (safe_only or ai.foe.hp / maxf(1.0, ai.foe.hp_max) > 0.45):
			continue
		if safe_only and ai.risk.get(k, "safe") != "safe":
			continue
		if adx < float(e["dx_min"]) - 15.0 or adx > float(e["dx_max"]) + 10.0 or ady > float(e["dy_max"]) + 6.0:
			continue
		if not _usable(k):
			continue
		var t := float(e.get("t_hit", 300.0))
		var dmg := float(e.get("dmg", 0.0))
		if t < best_t - 30.0 or (absf(t - best_t) <= 30.0 and dmg > best_d):
			best = k
			best_t = t
			best_d = dmg
	return best


func _fire(k: String) -> bool:
	if ai.param("no_trade") > 0.0 and trade_risk(k, ai.prof.get(k, {})):
		return false
	if k == "_attack":
		ai.basic_combo(450.0)
		return true
	if k == "_dashattack":
		ai.me.inp.tap(K.ATTACK)
		return true
	return ai.use_skill(k)


# ------------------------------------------------------------------ 出招规则（tempo）
## 画像命中表里，这个距离 / 纵深上打到的最早时间（含飞行物飞行时间）；够不着 = -1。
static func t_at(e: Dictionary, adx: float, ady: float) -> float:
	var best := -1.0
	for h in e.get("hits", []):
		if absf(float(h[0]) - adx) <= 45.0 and float(h[1]) + 6.0 >= ady:
			if best < 0.0 or float(h[2]) < best:
				best = float(h[2])
	if best < 0.0 and e.has("dx_max") and adx >= float(e["dx_min"]) - 15.0 and adx <= float(e["dx_max"]) + 10.0 \
			and ady <= float(e["dy_max"]) + 6.0:
		best = float(e.get("t_hit", 300.0))
	return best


## 对手从现在起最快多久能打到我（按其当前可用的招：冷却 / MP；够不着就先按观察到的移速走近）。
func foe_fastest(adx: float, ady: float) -> float:
	var best := 1e9
	var f: DnfCharacter = ai.foe
	for k in foe_prof:
		var e = foe_prof[k]
		if not e is Dictionary or e.get("buff", true) or not e.has("dx_max") or k == "_dashattack":
			continue
		if not _foe_ready(k, e) or f.mp < float(e.get("mp", 0.0)):
			continue
		var t := t_at(e, adx, ady)
		if t < 0.0:
			var gap := maxf(0.0, adx - float(e["dx_max"])) + maxf(0.0, ady - float(e["dy_max"])) * 1.5
			t = gap / _foe_v * 1000.0 + float(e.get("t_hit", 300.0))
		best = minf(best, t)
	return best


## 出招规则：能否现在开始这招（mode normal / 试探）。a 对手破绽中；c 起手被霸体 / 无敌覆盖；
## b 起手期内对手打不到我：对手最快打到我的时间（含其反应 tempo_react）晚于我打到他的时间；对手已在出招则必须比它先到。
func can_start(key: String, e: Dictionary, s: Dictionary, adx: float, ady: float) -> bool:
	if tempo() <= 0.0:
		return true
	if ai.foe_open(s) or (bool(s["down"]) and not bool(s["inv"])):
		return true
	var my_t := t_at(e, adx, ady)
	if my_t < 0.0:
		my_t = float(e.get("t_hit", 300.0))
	if float(e.get("armor_ms", 0.0)) >= my_t - 20.0:
		return true
	var st := int(s["state"])
	if bool(s["attacking"]) or bool(s["skill"]) or st in [S.ATTACK, S.DASH_ATTACK, S.JUMP_ATTACK]:
		var fe = foe_prof.get(String(s.get("skill_key", "")), foe_prof.get("_attack"))
		if fe is Dictionary and _in_reach(s, adx, ady):
			var left := float(fe.get("t_hit", 200.0)) - float(s["progress"]) * float(fe.get("dur", 600.0))
			return my_t < left - 30.0
	return foe_fastest(adx, ady) + ai.param("tempo_react", 80.0) > my_t + ai.param("tempo_margin", 20.0)


## 当前距离能打到、且符合出招规则的最快招（tempo 用）。
func fast_allowed(s: Dictionary, adx: float, ady: float, safe_only: bool) -> String:
	var best := ""
	var best_t := 1e9
	var best_d := 0.0
	for k in ai.prof:
		var e = ai.prof[k]
		if not e is Dictionary or e.get("buff", true) or not e.has("dx_max"):
			continue
		if e.get("awakening", false) and ai.foe.hp / maxf(1.0, ai.foe.hp_max) > 0.45:
			continue
		if safe_only and ai.risk.get(k, "safe") != "safe":
			continue
		if not _usable(k):
			continue
		var t := t_at(e, adx, ady)
		if t < 0.0 or not can_start(k, e, s, adx, ady):
			continue
		var dmg := float(e.get("dmg", 0.0))
		if t < best_t - 30.0 or (absf(t - best_t) <= 30.0 and dmg > best_d):
			best = k
			best_t = t
			best_d = dmg
	return best


## 预判：对手本局习惯的出手距离（中位数）；样本不足 = -1。
func engage_dist() -> float:
	if _engage.size() < 3:
		return -1.0
	var a := _engage.duplicate()
	a.sort()
	return float(a[a.size() / 2])


## 不能安全出手时的走位：站在对手威胁距离（含习惯出手距离）外一点，纵深错位。
func neutral(dx: float) -> void:
	var want := threat() + MARGIN
	var ed := engage_dist()
	if ed > 0.0 and ed < 500.0:
		want = maxf(want, ed + 25.0)
	if want >= 400.0:
		want = maxf(ai._preferred, 120.0)
	_hold(dx, want, Y_OFFSET if _foe_has_line() else 0.0)
