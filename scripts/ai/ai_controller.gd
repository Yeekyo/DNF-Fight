class_name AiController
extends RefCounted
## AI：只通过 DnfInput（方向键、X/C/Z/Space、快捷栏）操作自己的角色，和玩家同一入口。
## 感知：每帧记录对手的公开状态，AI 只能看到 reaction_ms 之前的快照（模拟人的反应时间，不读对手按键）。
## 决策（每 think_ms 一次，按优先级）：受身 / 受击反击 → 躲避 → 确反 → 对空 → 追打浮空 → 进攻 → 走位。
## 技能知识来自 data/ai/skills/<职业>.json（tests/dnf/ai_profile.gd 实测的命中范围、起手时间、挑空、打空中）。
## brain = "apc" 时决策交给 AicRunner（练习场 APC 原版脚本），反射动作（受身等）仍在这里。
## 不依赖 autoload，可在 headless 测试里直接使用。

const K := DnfInput.Key
const S := DnfCharacter.State
const HIST_MS := 1200.0

var me: DnfCharacter
var foe: DnfCharacter
var world: DnfWorld
var p: Dictionary            # 难度参数（data/ai/difficulty.json 的一档）
var prof: Dictionary         # 技能画像
var rng := RandomNumberGenerator.new()
var apc = null               # AicRunner
var now := 0.0
var enabled := true

var _hist: Array = []        # [{t, snap}]
var _think_left := 0.0
var _plan: Array = []        # [{t, op, key / id}]
var _move := Vector2i.ZERO   # 当前要按住的方向（绝对）
var _held := {}              # 按键流计划按住的键（走位逻辑不去松开它们）
var _down_decided := false
var _hit_decided := false
var _combo_until := 0.0      # 普攻连打截止时间
var _last_hit_ms := -1e9     # 我方最近一次命中对手
var _preferred := 120.0      # 理想横向距离
var _stuck_ms := 0.0         # 想横向移动却没动的累计时间（被地图物件挡住）
var _last_x := 0.0
var _detour_until := -1.0    # 绕行（纵向）截止时间
var _detour_y := 0
var _last_act_ms := 0.0
var _combo_from := 0.0       # 普攻连打起点（需要先转身时推迟两帧，免得第一下打向背后）
var expert: AiExpert = null  # 高手能力（params.expert）
var _fav := ""               # 模拟真人：偏爱的技能（params.habit_fav）
var rec_ms := {}             # 技能收招破绽（估）
var risk := {}               # 技能风险：key → "safe"（打空也不会被确反）/ "punish"（只在对手破绽中用）
var _retreat_until := -1.0   # 打空后拉开距离的截止时间（patience）
var _was_acting := false

## 技能风险评估（估）：收招破绽 = dur − t_hit − 80ms（画像没有攻击框结束时刻，按首次命中后再 80ms 估）；
## 对手要确反需要“反应 200ms + 其最快能够到该距离的招的 t_hit”。破绽不超过这个时间 = 安全招，否则 = 确反招。
## 挑空 / 打空中的招在连段里照常用（追打分支不看风险）。普攻按安全招。
const PUNISH_REACT_MS := 200.0
const ACTIVE_AFTER_HIT_MS := 80.0


func _calc_risk() -> void:
	var fp = JSON.parse_string(FileAccess.get_file_as_string("res://data/ai/skills/%s.json" % foe.cid))
	var foe_prof: Dictionary = fp if fp is Dictionary else {}
	for key: String in prof:
		var e = prof[key]
		if not e is Dictionary or e.get("buff", true) or not e.has("dx_max"):
			continue
		if key == "_attack":
			risk[key] = "safe"
			continue
		var rec := maxf(0.0, float(e.get("dur", 600.0)) - float(e.get("t_hit", 300.0)) - ACTIVE_AFTER_HIT_MS)
		var fastest := 400.0
		for k2 in foe_prof:
			var f2 = foe_prof[k2]
			if f2 is Dictionary and not f2.get("buff", true) and not f2.get("awakening", false) and f2.has("dx_max") \
					and float(f2["dx_max"]) >= float(e["dx_max"]) * 0.8:
				fastest = minf(fastest, float(f2.get("t_hit", 400.0)))
		rec_ms[key] = rec
		# 对手确反所需 = 反应 + 其够得到该距离的最快招起手；收招破绽不超过它 = 安全招。下限 risk_floor_ms（参数，默认 450 兼容旧行为）
		risk[key] = "safe" if rec <= maxf(param("risk_floor_ms", 450.0), PUNISH_REACT_MS + fastest) else "punish"


## 收益表查询：[样本数, 平均收益]；没有数据 = []。
const EV_BUCKETS := [80, 160, 260, 400, 99999]


static func ev_of(e: Dictionary, adx: float, open: bool) -> Array:
	var ev = e.get("ev")
	if not ev is Dictionary:
		return []
	var b := EV_BUCKETS.size() - 1
	for i in EV_BUCKETS.size():
		if adx < EV_BUCKETS[i]:
			b = i
			break
	var cell = ev.get("open" if open else "neutral", {}).get(str(b))
	return cell if cell is Array else []


## 对手此刻是否处于破绽（倒地 / 浮空 / 硬直，或技能后段没有攻击框）。
func foe_open(s: Dictionary) -> bool:
	if bool(s["inv"]):
		return false
	if bool(s["hitstun"]) or (bool(s["air"]) and int(s["state"]) == S.AIR):
		return true
	return (bool(s["skill"]) or int(s["state"]) in [S.ATTACK, S.DASH_ATTACK, S.JUMP_ATTACK]) and not bool(s["attacking"]) and float(s["progress"]) > 0.45      # 最近一次处于出招状态的时刻（原版 APC 脚本长时间不出手时交给通用策略）
const STUCK_MS := 400.0      # 估：判定卡住的时间
const DETOUR_MS := 600.0     # 估：纵向绕行时长


## pvf_root：PVF JSON 根目录（练习场 APC 脚本用）；空 = 编辑器下的 res://assets_gen/pvf。
static func create(owner: DnfCharacter, target: DnfCharacter, params: Dictionary, seed_value := 0, pvf_root := "") -> AiController:
	var a := AiController.new()
	a.me = owner
	a.foe = target
	a.world = owner.world
	a.p = params
	a.rng.seed = seed_value if seed_value != 0 else randi()
	var f := FileAccess.get_file_as_string("res://data/ai/skills/%s.json" % owner.cid)
	var d = JSON.parse_string(f) if f != "" else null
	a.prof = d if d is Dictionary else {}
	a._preferred = a._calc_preferred()
	a._calc_risk()
	if bool(params.get("expert", false)):
		a.expert = AiExpert.new(a)
	if float(params.get("habit_fav", 0.0)) > 0.0:
		var keys := a.prof.keys().filter(func(k): return not a.prof[k].get("buff", true) and not String(k).begins_with("_") and not a.prof[k].get("awakening", false))
		if not keys.is_empty():
			a._fav = keys[a.rng.randi() % keys.size()]
	owner.hit_landed.connect(func(_t, _i, _d):
		a._last_hit_ms = a.now
		if a.apc != null:
			a.apc.on_event("success"))
	owner.damaged.connect(func(_att, info, _d):
		if a.apc != null and info != null and info.reaction != "none":
			a.apc.on_event("hit"))
	if String(params.get("brain", "generic")) == "apc":   # params.aic：指定 aic 脚本路径（死亡之塔 APC），否则按职业查练习场 APC
		a.apc = AicRunner.create(a, pvf_root if pvf_root != "" else ProjectSettings.globalize_path("res://assets_gen/pvf"), String(params.get("aic", "")))
		if a.apc == null:
			push_warning("AI：%s 没有练习场 APC 脚本，改用通用策略" % owner.cid)
	return a


# ================================================================== 难度（连续值）
const PROB_KEYS := ["mistake", "combo", "quick_stand", "punish", "evade", "anti_air", "aggression", "footsie", "pressure", "patience", "discipline", "guard"]
const MIN_MS := {"reaction_ms": 80.0, "think_ms": 40.0}


## 难度可以是档位名（beginner / skilled / master），也可以是 0~2.5 的连续值（字符串或数字）：
## 0 = 入门、1 = 熟练、2 = 高手，>2 按“熟练 → 高手”的斜率外推（至尊段、守关战）。闯关按段位给连续值（Records.next_opponent）。
static func level_of(diff: Dictionary, key) -> float:
	var order: Array = diff.get("order", ["beginner", "skilled", "master"])
	var s := str(key)
	if order.has(s):
		return float(order.find(s))
	if s.is_valid_float():
		return clampf(float(s), 0.0, float(order.size() - 1) + 0.5)
	return 1.0


## 插值后的参数：数值按相邻两档线性插值（概率夹在 0~1，时间不低于下限）；brain 取最近一档（熟练档附近用练习场 APC）；
## awakening 从 0.5 起开启；name 为界面显示用的难度名（熟练+ 等）。
static func params_for(diff: Dictionary, key) -> Dictionary:
	var order: Array = diff.get("order", ["beginner", "skilled", "master"])
	var s := str(key)
	if diff.get(s) is Dictionary:
		return (diff[s] as Dictionary).duplicate()
	var d := level_of(diff, key)
	var i := clampi(int(floor(d)), 0, order.size() - 2)
	var u := d - float(i)
	var a: Dictionary = diff[order[i]]
	var b: Dictionary = diff[order[i + 1]]
	var out: Dictionary = (b if u >= 0.5 else a).duplicate()
	for k in a:
		if (a[k] is float or a[k] is int) and b.has(k) and (b[k] is float or b[k] is int):
			var v := lerpf(float(a[k]), float(b[k]), u)
			if k in PROB_KEYS:
				v = clampf(v, 0.0, 1.0)
			elif MIN_MS.has(k):
				v = maxf(v, float(MIN_MS[k]))
			out[k] = v
	out["brain"] = String((diff[order[clampi(roundi(d), 0, order.size() - 1)]] as Dictionary).get("brain", "generic"))
	out["awakening"] = d >= 0.5
	out["name"] = label_for(diff, key)
	return out


static func label_for(diff: Dictionary, key) -> String:
	var order: Array = diff.get("order", ["beginner", "skilled", "master"])
	var s := str(key)
	if diff.get(s) is Dictionary:
		return String(diff[s].get("name", s))
	var d := level_of(diff, key)
	var base := clampi(int(floor(d + 0.001)), 0, order.size() - 1)
	var frac := d - float(base)
	var name := String(diff[order[base]].get("name", ""))
	if frac >= 0.6:
		return name + "++"
	if frac >= 0.25:
		return name + "+"
	return name


func param(k: String, default := 0.0) -> float:
	return float(p.get(k, default))


func roll(prob: float) -> bool:
	return rng.randf() < prob


# ================================================================== 每逻辑帧（在 world.step 之前调用）
func tick(dt: float) -> void:
	now += dt
	_hist.append({"t": now, "s": _snapshot()})
	while _hist.size() > 2 and now - float(_hist[1]["t"]) > HIST_MS:
		_hist.pop_front()
	if not enabled or me.state == S.DEAD or me.hp <= 0.0:
		release_all()
		return
	_run_plan()
	if expert != null:
		expert.observe(dt)
		if param("def_table") > 0.0:
			expert.defense_reflex()   # 每帧：看到对手起手（def_react_ms 后）就按防守表躲（tests/dnf/ai_defense.gd）
	if expert != null and expert.defending():
		_run_plan()
		_apply_move()   # 防守动作进行中：不思考、不改走位
		return
	var acting := me.state in [S.ATTACK, S.SKILL, S.DASH_ATTACK, S.JUMP_ATTACK]
	if _was_acting and not acting and now - _last_hit_ms > 500.0 and absf(foe.pos.x - me.pos.x) < 140.0 \
			and roll(param("discipline", param("patience"))):
		_retreat_until = now + 450.0   # 打空了：不原地停留，退开
	_was_acting = acting
	_reflexes()
	_think_left -= dt
	if _think_left <= 0.0:
		var term: float = apc.think_term if apc != null else param("think_ms", 200.0)
		_think_left = maxf(term, 50.0) * rng.randf_range(0.7, 1.3)
		if me.state in [S.ATTACK, S.SKILL, S.DASH_ATTACK, S.JUMP_ATTACK]:
			_last_act_ms = now
		if apc != null and now - _last_act_ms < param("apc_idle_ms", 2500.0):
			if not _expert_turn():   # 熟练档：原版 APC 脚本出招，外面叠一层防守 / 等时机（力度按参数）
				apc.think()
		else:
			_think()   # 通用策略；原版 APC 脚本超过 apc_idle_ms 没出手（脚本条件不满足 / 技能都在冷却）时也走这里
	if apc != null:
		apc.steer()
	_unstick(dt)
	_apply_move()
	# 停下且没有按键计划时背对对手（后撤试探会转身）：点一下方向键转回来（原版按方向键即转向）
	if _move == Vector2i.ZERO and _plan.is_empty() and me.state == S.STAY and int(now / DnfConst.TICK_MS) % 6 == 0:
		var fdir := signi(int(foe.pos.x - me.pos.x))
		if fdir != 0 and fdir != me.facing:
			me.inp.tap(K.RIGHT if fdir > 0 else K.LEFT)
	if now < _combo_until and now >= _combo_from and me.state in [S.ATTACK, S.STAY, S.MOVE] and int(now / 70.0) % 2 == 0:
		me.inp.tap(K.ATTACK)


## 被地图物件挡住时：可破坏的就打掉，打不坏的纵向绕过去（AI 不会主动利用陷阱）。
func _unstick(dt: float) -> void:
	if now < _detour_until:
		_move.y = _detour_y
		return
	var trying := _move.x != 0 and me.state in [S.STAY, S.MOVE, S.DASH]
	if trying and absf(me.pos.x - _last_x) < 0.5:
		_stuck_ms += dt
	else:
		_stuck_ms = 0.0
	_last_x = me.pos.x
	if _stuck_ms < STUCK_MS or world == null:
		return
	_stuck_ms = 0.0
	var dir := signi(_move.x)
	for m in world.map_objs:
		if not m.blocks():
			continue
		var bb: AABB = m.block_box()
		var ahead: float = (bb.position.x - me.pos.x) if dir > 0 else (me.pos.x - bb.end.x)
		if ahead > 80.0 or ahead < -20.0 or me.pos.y < bb.position.y - 10.0 or me.pos.y > bb.end.y + 10.0:
			continue
		if m.hittable and not m.broken:
			_move = Vector2i.ZERO
			me.facing = dir
			me.inp.tap(K.ATTACK)
		else:   # 往离障碍边缘近的一侧绕
			var cy := bb.position.y + bb.size.y / 2.0
			_detour_y = -1 if me.pos.y < cy else 1
			_detour_until = now + DETOUR_MS
			_move.y = _detour_y
		return


## 对手的公开状态（反应延迟之后才“看得到”）。
func _snapshot() -> Dictionary:
	var f := foe
	return {"x": f.pos.x, "y": f.pos.y, "z": f.pos.z, "state": f.state, "air": f.is_airborne() or f.state == S.AIR,
		"down": f.state in [S.DOWN, S.GETUP], "sa": f.is_super_armor(), "inv": f.is_invincible(),
		"attacking": f.state in [S.ATTACK, S.DASH_ATTACK, S.JUMP_ATTACK, S.SKILL] and f.cur_atk != null,
		"skill": f.state == S.SKILL, "progress": f.ani.progress() if f.ani != null else 0.0,
		"hitstun": f.state == S.HIT, "hp": f.hp / maxf(1.0, f.hp_max),
		"skill_key": f.cur_skill.key if f.state == S.SKILL and f.cur_skill != null else "",
		# 防守反射（AiExpert.defense_reflex）：对手出手动作、朝向、动作已进行时长、快照时刻
		"act": f.state in [S.ATTACK, S.DASH_ATTACK, S.SKILL], "act_key": _act_key(f), "fx": f.facing,
		"act_ms": f.ani.elapsed_ms() if f.ani != null else 0.0, "t": now}


static func _act_key(f: DnfCharacter) -> String:
	match f.state:
		S.SKILL:
			return f.cur_skill.key if f.cur_skill != null else ""
		S.ATTACK:
			return "_attack"
		S.DASH_ATTACK:
			return "_dashattack"
	return ""


func seen() -> Dictionary:
	return seen_at(param("reaction_ms", 300.0))


## delay_ms 之前看到的对手（反应延迟）。高手防守反射用更短的 def_react_ms。
func seen_at(delay_ms: float) -> Dictionary:
	if _hist.is_empty():
		return _snapshot()
	var want := now - delay_ms
	for i in range(_hist.size() - 1, -1, -1):
		if float(_hist[i]["t"]) <= want:
			return _hist[i]["s"]
	return _hist[0]["s"]


# ================================================================== 执行层
func release_all() -> void:
	_move = Vector2i.ZERO
	_plan.clear()
	_held.clear()
	_combo_until = 0.0
	for k in [K.LEFT, K.RIGHT, K.UP, K.DOWN, K.ATTACK, K.JUMP, K.SKILL, K.BUFF]:
		me.inp.set_key(k, false)


func _apply_move() -> void:
	for kv in [[K.LEFT, _move.x < 0], [K.RIGHT, _move.x > 0], [K.UP, _move.y < 0], [K.DOWN, _move.y > 0]]:
		if not _held.has(kv[0]):
			me.inp.set_key(kv[0], kv[1])


func _run_plan() -> void:
	while not _plan.is_empty() and float(_plan[0]["t"]) <= now:
		var a: Dictionary = _plan.pop_front()
		match a["op"]:
			"tap":
				me.inp.tap(int(a["key"]))
			"press":
				me.inp.set_key(int(a["key"]), true)
				_held[int(a["key"])] = true
			"release":
				me.inp.set_key(int(a["key"]), false)
				_held.erase(int(a["key"]))
			"slot":
				me.inp.cast_slot(int(a["id"]))
			"move":
				_move = a["dir"]


func plan(delay_ms: float, op: String, arg = null) -> void:
	var e := {"t": now + delay_ms, "op": op}
	match op:
		"tap", "press", "release":
			e["key"] = arg
		"slot":
			e["id"] = arg
		"move":
			e["dir"] = arg
	_plan.append(e)
	_plan.sort_custom(func(a, b): return a["t"] < b["t"])


func busy() -> bool:
	return not _plan.is_empty()


## 面向对手后用快捷栏放技能（先点一下方向键转身，原版按方向键即转向）。
func use_skill(key: String) -> bool:
	var s: DnfSkill = me.skill(key)
	if s == null or not s.can_use():
		return false
	_move = Vector2i.ZERO
	var dir := signi(int(foe.pos.x - me.pos.x))
	if dir != 0 and dir != me.facing and me.is_controllable():
		plan(0.0, "tap", K.RIGHT if dir > 0 else K.LEFT)
		plan(DnfConst.TICK_MS * 2.0, "slot", s.id)
	else:
		plan(0.0, "slot", s.id)
	return true


func basic_combo(ms: float) -> void:
	_move = Vector2i.ZERO
	var dir := signi(int(foe.pos.x - me.pos.x))
	_combo_from = now
	if dir != 0 and dir != me.facing and me.is_controllable():
		plan(0.0, "tap", K.RIGHT if dir > 0 else K.LEFT)
		_combo_from = now + DnfConst.TICK_MS * 2.0
	_combo_until = _combo_from + ms


# ================================================================== 反射（不受 think 间隔限制）
func _reflexes() -> void:
	# 倒地：受身
	if me.state == S.DOWN:
		if not _down_decided:
			_down_decided = true
			if roll(param("quick_stand")) and me.skill("quickstanding") != null and me.skill("quickstanding").can_use():
				# 受身时机随机（stand_mix 越高范围越宽，起身时机更难被预判）
				plan(rng.randf_range(80.0, 250.0 + 250.0 * param("stand_mix")), "tap", K.JUMP)
		return
	_down_decided = false
	# 站立受击：受击反击技（复仇反击 / 逆转反击 / 替身草人）
	if me.state == S.HIT:
		if not _hit_decided:
			_hit_decided = true
			if roll(param("punish") * 0.5):
				for key in ["countershoot", "hitback", "warpondamage"]:
					var s: DnfSkill = me.skill(key)
					if s != null and s.can_use():
						plan(rng.randf_range(60.0, 200.0), "tap", K.SKILL)
						break
		return
	_hit_decided = false


## 原版 APC 大脑时先给防守 / 等时机逻辑一次机会（expert 返回 false 才让 APC 脚本出招）。
func _expert_turn() -> bool:
	if expert == null or busy():
		return false
	var s := seen()
	if roll(param("mistake")):
		return false
	return expert.think(s, float(s["x"]) - me.pos.x, absf(float(s["y"]) - me.pos.y))


# ================================================================== 通用策略
func _think() -> void:
	if busy():
		return
	var s := seen()
	var dx: float = s["x"] - me.pos.x
	var ady := absf(float(s["y"]) - me.pos.y)
	var adx := absf(dx)
	var can_act := me.is_controllable() or me.state == S.ATTACK or (me.state in [S.JUMP] and roll(0.3))
	if not can_act:
		_move = Vector2i.ZERO
		return
	# 模拟真人（测试对手）：乱按 / 爱跳
	if param("mash") > 0.0 and roll(param("mash")):
		me.inp.tap([K.ATTACK, K.JUMP, K.SKILL][rng.randi() % 3])
		_move = Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		return
	if param("habit_jump") > 0.0 and me.is_controllable() and adx < 260.0 and roll(param("habit_jump")):
		_move = Vector2i(signi(int(dx)), 0)
		plan(0.0, "tap", K.JUMP)
		plan(rng.randf_range(150.0, 300.0), "tap", K.ATTACK)
		plan(500.0, "move", Vector2i.ZERO)
		return
	if roll(param("mistake")):
		_mistake()
		return
	if expert != null and expert.think(s, dx, ady):
		return
	if now < _retreat_until and not foe_open(s):
		_walk_to(dx, ady, maxf(_preferred, 160.0) + 80.0, -1)
		return
	# 躲避：对手霸体技能 / 近身出招
	if (s["attacking"] and adx < 170.0 and (s["sa"] or roll(0.5))) and roll(param("evade")):
		if _evade(dx):
			return
	# 对手倒地无敌：退到起身点附近等待
	if s["down"] and foe.is_invincible():
		_walk_to(dx, ady, _preferred + 40.0)
		return
	# 确反：对手技能收招（动作后段、没有攻击框）
	if s["skill"] and not s["attacking"] and float(s["progress"]) > 0.55 and roll(param("punish")):
		if _attack(adx, ady, "fast"):
			return
	# 对空
	if s["air"] and not s["hitstun"] and foe.state != S.AIR and adx < 220.0 and roll(param("anti_air") + (expert.anti_air_bonus() if expert != null else 0.0)):
		if _attack(adx, ady, "anti_air"):
			return
	# 追打：对手被打浮空 / 硬直中
	if (foe.state == S.AIR or s["hitstun"]) and now - _last_hit_ms < 1500.0 and roll(param("combo")):
		if _attack(adx, ady, "air" if foe.state == S.AIR else "follow"):
			return
	# 进攻
	if roll(param("aggression")) and not s["inv"]:
		if _attack(adx, ady, "normal"):
			return
	if expert != null and param("tempo_neutral") > 0.0 and not s["down"] and roll(param("tempo")):
		expert.neutral(dx)   # 没有能安全开始的招：站在对手威胁区外周旋，不硬往里走
		return
	_walk_to(dx, ady, _preferred)


## 选一个在当前距离能打中的技能（或普攻）。mode：normal / fast（确反）/ anti_air / air（追打空中）/ follow（硬直追击）
func _attack(adx: float, ady: float, mode: String) -> bool:
	var best := ""
	var best_score := 0.0
	var foe_hp := foe.hp / maxf(1.0, foe.hp_max)
	var sv := seen()
	var strict := expert != null and mode in ["normal", "anti_air"] and param("tempo") > 0.0 and roll(param("tempo"))
	for key: String in prof:
		var e: Dictionary = prof[key]
		if e.get("buff", true) or not e.has("dx_max"):
			continue
		if adx < float(e["dx_min"]) - 15.0 or adx > float(e["dx_max"]) + 10.0 or ady > float(e["dy_max"]) + 6.0:
			continue
		if mode in ["air", "anti_air"] and not e.get("air", false):
			continue
		if e.get("awakening", false) and (not p.get("awakening", true) or (foe_hp > 0.45 and not roll(0.15))):
			continue
		var usable := key.begins_with("_")
		if not usable:
			var sk: DnfSkill = me.skill(key)
			usable = sk != null and sk.can_use()
		elif key == "_dashattack":
			usable = me.state == S.DASH
		if not usable:
			continue
		var t_hit := float(e.get("t_hit", 300.0))
		var score := float(e.get("dmg", 1000.0)) / (t_hit + 250.0)
		match mode:
			"fast", "follow":
				score /= maxf(1.0, t_hit / 150.0)
			"anti_air":
				score *= 2.0 if e.get("launch", false) else 1.0
		if mode == "normal" and e.get("launch", false):
			score *= 1.4
		if key.begins_with("_"):
			score *= 0.8
		if key == _fav:
			score *= param("habit_fav", 1.0)
		# 出招自律：容易打空（射程边缘 / 起手慢）的确反招，对手没破绽时少用
		if mode == "normal" and risk.get(key, "safe") == "punish" and not foe_open(seen()) \
				and (param("discipline_strict") > 0.0 or adx > float(e["dx_max"]) * 0.6 or t_hit > 300.0):
			score *= 1.0 - param("discipline", param("patience"))
			if score <= 0.0:
				continue
		if expert != null:
			if param("no_trade") > 0.0 and mode != "air" and expert.trade_risk(key, e):
				continue   # 对手正在出、会先打到我的招：不送（第三轮）
			score *= expert.score_mul(key, e, mode)
			if mode == "normal":
				score *= expert.offense_mul(key, e, adx, foe_open(sv) or bool(sv["down"]))
			if score <= 0.0:
				continue
			if strict and not expert.can_start(key, e, sv, adx, ady):   # 出招规则：不往对手威胁区里出没有霸体的招
				continue
			if strict and mode == "normal" and not foe_open(sv) and risk.get(key, "safe") != "safe":
				continue   # 对手没破绽时不用收招慢的招（打空会被确反）
		# 对战收益表（tests/dnf/ai_ev.gd 自对战统计）：这招在这个距离段、对手是否破绽时，出手后 1.2 秒“打出 − 吃到”的平均伤害
		var ev := ev_of(e, adx, foe_open(sv) or bool(sv["down"]))
		if param("ev_weight") > 0.0 and ev.size() == 2 and int(ev[0]) >= int(param("ev_min_n", 8.0)):
			var m := float(ev[1])
			if mode in ["normal", "anti_air"] and m < param("ev_cut", -1500.0):
				continue   # 长期亏的出手不用
			score *= clampf(1.0 + param("ev_weight") * m / 4000.0, 0.05, 3.0)
		score *= rng.randf_range(0.7, 1.3)
		if score > best_score:
			best_score = score
			best = key
	if best == "":
		return false
	if param("ev_hold") > 0.0 and mode == "normal":   # 当前距离最好的招长期也是亏的：先不出手（交给走位）
		var evb := ev_of(prof[best], adx, foe_open(sv) or bool(sv["down"]))
		if evb.size() == 2 and int(evb[0]) >= int(param("ev_min_n", 8.0)) and float(evb[1]) < param("ev_hold_below", 0.0) \
				and roll(param("ev_hold")):
			return false
	if best == "_attack":
		basic_combo(600.0 if roll(param("combo")) else 200.0)
		return true
	return use_skill(best)


func _evade(dx: float) -> bool:
	for key in ["backstep", "guard", "crouch", "bulletguard"]:
		var s: DnfSkill = me.skill(key)
		if s == null or not s.can_use():
			continue
		if key == "guard":
			use_skill(key)
			plan(DnfConst.TICK_MS * 3.0, "press", K.ATTACK)   # 格挡要按住 X
			plan(700.0, "release", K.ATTACK)
			return true
		if key == "backstep":
			# 后跳向背后跳：先面向对手
			var dir := signi(int(dx))
			if dir != 0 and dir != me.facing:
				plan(0.0, "tap", K.RIGHT if dir > 0 else K.LEFT)
		use_skill(key)
		return true
	# 没有躲避技能：向远离方向走
	_move = Vector2i(-signi(int(dx)), 0)
	return true


## 走到与对手横向距离 want、纵深对齐；远了就跑。dash：0 自动，1 尽量跑，-1 只走。
func walk_to(dx: float, ady: float, want: float, dash := 0) -> void:
	_walk_to(dx, ady, want, dash)


func _walk_to(dx: float, ady: float, want: float, dash := 0) -> void:
	var dir := signi(int(dx))
	var adx := absf(dx)
	var mx := 0
	if adx > want + 30.0:
		mx = dir
	elif adx < want - 40.0 and roll(0.6):
		mx = -dir
	var my := 0
	if ady > 10.0:
		my = signi(int(foe.pos.y - me.pos.y))
	# 纵深纪律（depth_disc）：还没进入自己的攻击距离时，和对手错开纵深线；进入攻击距离才对齐出手
	if expert != null and param("depth_disc") > 0.0 and adx > expert.reach_cached() + 20.0:
		my = expert.depth_dir()
	# 已在理想距离且对齐：不原地站着，小幅前后试探 / 上下错位（footsie），偶尔冲刺压上（pressure）
	if mx == 0 and my == 0 and dash == 0 and me.is_controllable():
		if roll(param("pressure")) and adx > 90.0:
			mx = dir
			dash = 1
		elif roll(param("footsie")):
			mx = dir if roll(0.5 + param("aggression") * 0.3) else -dir
			if roll(0.3):
				my = rng.randi_range(-1, 1)
			plan(rng.randf_range(120.0, 320.0), "move", Vector2i.ZERO)
	var run := dash > 0 or (dash == 0 and adx > want + 220.0 and roll(0.5))
	if mx != 0 and run and me.state == S.STAY:
		# 双击方向键跑动
		plan(0.0, "tap", K.RIGHT if mx > 0 else K.LEFT)
		plan(DnfConst.TICK_MS * 4.0, "move", Vector2i(mx, my))
		_move = Vector2i.ZERO
		return
	_move = Vector2i(mx, my)


## 失误 = 积极但不准（不再原地发呆）：距离判断错的出招、跳错时机、冲过头、连招中途断。
func _mistake() -> void:
	var dir := signi(int(foe.pos.x - me.pos.x))
	if dir == 0:
		dir = me.facing
	match rng.randi() % 4:
		0:   # 距离判断错：够不着也出手
			var keys := prof.keys().filter(func(k): return not prof[k].get("buff", true) and not String(k).begins_with("_") and not prof[k].get("awakening", false))
			if not keys.is_empty() and roll(0.5):
				if use_skill(keys[rng.randi() % keys.size()]):
					return
			basic_combo(200.0)
		1:   # 跳错时机：朝对手跳攻
			if me.is_controllable():
				_move = Vector2i(dir, 0)
				plan(0.0, "tap", K.JUMP)
				plan(rng.randf_range(120.0, 320.0), "tap", K.ATTACK)
				plan(450.0, "move", Vector2i.ZERO)
		2:   # 冲过头：朝对手压上，停得晚
			_move = Vector2i(dir, rng.randi_range(-1, 1))
			plan(rng.randf_range(250.0, 500.0), "move", Vector2i.ZERO)
		3:   # 连招中途断：打两下就后撤
			basic_combo(150.0)
			plan(300.0, "move", Vector2i(-dir, 0))
			plan(rng.randf_range(450.0, 650.0), "move", Vector2i.ZERO)


## 理想距离：伤害最高的几个非觉醒技能命中范围中点的平均值。
func _calc_preferred() -> float:
	var list: Array = []
	for key: String in prof:
		var e: Dictionary = prof[key]
		if e.get("buff", true) or not e.has("dx_max") or e.get("awakening", false):
			continue
		list.append([float(e.get("dmg", 0)), (float(e["dx_min"]) + float(e["dx_max"])) / 2.0])
	if list.is_empty():
		return 120.0
	list.sort_custom(func(a, b): return a[0] > b[0])
	var n := mini(5, list.size())
	var sum := 0.0
	for i in n:
		sum += list[i][1]
	return clampf(sum / n, 60.0, 350.0)
