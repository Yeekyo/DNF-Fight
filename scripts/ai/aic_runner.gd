class_name AicRunner
extends RefCounted
## 练习场 APC 原版 AI 脚本解释器（熟练档）。读 aicharacter/<…>.aic 及同目录 ai/*.ai、key/*.key（PVF JSON）。
##
## .aic：[think term] 思考间隔、[keep distance with target] 保持距离、[vision] 视野、[quick skill] 快捷栏（技能编号, 等级）×6、
##       [key stream] (名字, .key 文件) 列表、[ai pattern] Event / DestinationSelect / Action / MoveMethod 四个脚本。
## .ai：决策树。[think] 条件 [true] … [false] … [/think]；结果 [return str] 按键流名、[return] n（按键流序号 / 移动类型）、
##      [import ai] 子脚本。条件：[void] is target in attack area()(前, 后, 上, 下) / is the skill in cooltime()(编号) /
##      check random()(a, b)、[check use skill]、[check skill on]、[hp] / [mp] (比较, %)、[target distance]、
##      [target state]（4 = 倒地，估）、[state]、[my attack]、[attack success]、[hit]。
## .key：[input] (键, 按住 ms, "time", 之后等待 ms | "pass")；键：x z c space、a s d f g h / 1~6 = [quick skill] 第 n 格、
##       up down left right（left/right 相对朝向，估）、target current direction / current direction、combo attack n。
## DestinationSelect（估）：0 贴近目标（约 40，满血冲脸 / 目标倒地追打；原先按“原地”处理会让塔 APC 站着不动），
##   10 靠近到保持距离，1 保持距离，2 后退，3 / 11 贴近到保持距离一半，6 同 10；MoveMethod：0 跑，1 走（对照克鲁斯 / 巴迪斯坦脚本推断）。
## 死亡之塔 APC 脚本的写法（2026-12-13 补）：[void] 函数() 把返回值存进 last result（布尔记 1 / 0），后面用
##   [last result] (比较, 值) 判断；[think] 可带内联条件 [think] ('[void]', 函数, 参数…)，也可以不带 [true] / [false]，
##   直接顺序执行块内语句。函数：get random()(min, max) / enemy number of in attack area()(前, 后, 上, 下) /
##   number of in attack area()(前, 后, 上, 下, 'friend', 'summon', -1)（框内自己的召唤物数，估）。
##   其它：[my hp down] ('%', n) = HP ≤ n%（估）、[my state] n（0 可操作 / 6 攻击中 / 11 空中，估）、[combo] (比较, n) 本方连击、
##   [my level] ('is in range()', a, b)、[target active status] n = 目标有异常状态（编号未对应，估）、[cube item number] 恒满足、
##   [set target monster] 忽略（按不满足）。
## 未知的条件按 false 处理并记录一次警告。
## 脚本返回“无动作”时，按熟练档参数用 AiController 的通用进攻选择补上（原版引擎的默认攻击不在脚本里）。

const K := DnfInput.Key
const S := DnfCharacter.State

var ai: AiController
var me: DnfCharacter
var root := ""
var dir := ""
var think_term := 300.0
var keep_distance := 100.0
var vision := 800.0
var quick: Array = []         # 快捷栏技能编号
var streams := {}             # 名字 → key 文件
var stream_list: Array = []   # 序号 → key 文件
var patterns := {}            # "event" / "dest" / "action" / "move" → ai 文件名
var _trees := {}
var _keys := {}
var _flags := {}              # 事件：success / hit
var _warned := {}
var last_skill_id := -1
const CLOSE_IN := 40.0       # 估：DestinationSelect 0 的贴近距离
var last_result := 0.0        # [void] 函数的返回值，[last result] 比较用
var trace := false            # 调试：打印每次思考的结果
var _last_act = null
var _want := -1.0             # 本次思考定下的目标横向距离（steer 每帧刹车用）
var _combo_n := 0             # 本方连击（success 事件计数，1.2 秒无新命中清零，估）
var _combo_ms := -100000.0
const _BLOCK := ["[think]", "[true]", "[false]", "[/think]", "[return]", "[return str]", "[import ai]", "[/ai pattern]", "[ai pattern]"]


## aic_path：直接指定 aic 脚本（pvf 路径，死亡之塔各层 APC 用）；空 = 按职业查 data/ai/apc.json（练习场 APC）。
static func create(controller: AiController, pvf_root: String, aic_path := "") -> AicRunner:
	var aic := aic_path.to_lower()
	if aic == "":
		var f := FileAccess.get_file_as_string("res://data/ai/apc.json")
		var m = JSON.parse_string(f) if f != "" else null
		if not m is Dictionary or not m.has(controller.me.cid):
			return null
		aic = String(m[controller.me.cid]["aic"]).to_lower()
	var r := AicRunner.new()
	r.ai = controller
	r.me = controller.me
	r.root = pvf_root
	r.dir = aic.get_base_dir()
	var d = r._json(aic)
	if not d is Dictionary:
		return null
	r._parse_aic(d["sections"])
	controller.me.skill_started.connect(func(s): r.last_skill_id = s.id)
	return r


func _json(rel: String):
	var p := root.path_join(rel.to_lower() + ".json")
	return JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null


func _parse_aic(secs: Array) -> void:
	for e in secs:
		var t: String = e[0]
		var v: Array = e[1] if e.size() > 1 else []
		match t:
			"[think term]":
				think_term = float(v[0])
			"[keep distance with target]":
				keep_distance = float(v[0])
			"[vision]":
				vision = float(v[0])
			"[quick skill]":
				for i in range(0, v.size() - 1, 2):
					quick.append(int(v[i]))
			"[key stream]":
				for i in range(0, v.size() - 1, 2):
					stream_list.append(String(v[i + 1]))
					if String(v[i]) != "":
						streams[String(v[i])] = String(v[i + 1])
			"[ai pattern]":
				for n in v:
					var low := String(n).to_lower()
					for k in [["event", "event"], ["destination", "dest"], ["action", "action"], ["movemethod", "move"]]:
						if low.begins_with(k[0]):
							patterns[k[1]] = low


# ------------------------------------------------------------------ 决策树
func _tree(file: String) -> Array:
	if _trees.has(file):
		return _trees[file]
	var d = _json(dir.path_join("ai").path_join(file))
	var secs: Array = d["sections"] if d is Dictionary else []
	var pos := [0]
	var body := _parse_body(secs, pos)
	_trees[file] = body
	return body


## 语句序列，直到 [/think]、[true]、[false]、[/ai pattern] 或结尾。
func _parse_body(secs: Array, pos: Array) -> Array:
	var out: Array = []
	while pos[0] < secs.size():
		var e: Array = secs[pos[0]]
		var t: String = e[0]
		var v: Array = e[1] if e.size() > 1 else []
		if t in ["[/think]", "[true]", "[false]", "[/ai pattern]"]:
			return out
		pos[0] += 1
		match t:
			"[ai pattern]":
				continue
			"[think]":
				# 条件：内联 [think] ('[void]', 函数, 参数…) / 紧跟的一条条件语句 / 没有条件（块内顺序执行）
				var cond: Array = []
				if not v.is_empty():
					cond = [String(v[0]), v.slice(1)]
				elif pos[0] < secs.size() and not String(secs[pos[0]][0]) in _BLOCK:
					var c: Array = secs[pos[0]]
					pos[0] += 1
					cond = [String(c[0]), c[1] if c.size() > 1 else []]
				var node := {"op": "think", "cond": cond, "t": [], "f": [], "body": []}
				while pos[0] < secs.size():
					var tt: String = secs[pos[0]][0]
					if tt == "[true]":
						pos[0] += 1
						node["t"] = _parse_body(secs, pos)
					elif tt == "[false]":
						pos[0] += 1
						node["f"] = _parse_body(secs, pos)
					elif tt == "[/think]":
						pos[0] += 1
						break
					else:
						# 没有分支的语句（嵌套 [think]、[return] …）：条件只用来设置 last result，之后顺序执行
						var p0: int = pos[0]
						node["body"].append_array(_parse_body(secs, pos))
						if pos[0] == p0:
							pos[0] += 1  # 结构异常时跳过
				out.append(node)
			"[void]":
				out.append({"op": "void", "v": v})
			"[return str]":
				out.append({"op": "ret", "v": String(v[0]) if not v.is_empty() else ""})
			"[return]":
				out.append({"op": "ret", "v": int(v[0]) if not v.is_empty() else -1})
			"[import ai]":
				out.append({"op": "import", "file": String(v[0]).to_lower()})
	return out


## 执行语句序列，返回第一个结果（字符串 / 整数），没有结果返回 null。
func _exec(body: Array, depth := 0):
	if depth > 16:
		return null
	for n in body:
		match n["op"]:
			"ret":
				return n["v"]
			"import":
				var r = _exec(_tree(n["file"]), depth + 1)
				if r != null:
					return r
			"think":
				var ok := true
				if not n["cond"].is_empty():
					ok = _cond(n["cond"][0], n["cond"][1])
				var r = null
				if not n["t"].is_empty() or not n["f"].is_empty():
					r = _exec(n["t"] if ok else n["f"], depth + 1)
				if r == null and not n["body"].is_empty():
					r = _exec(n["body"], depth + 1)
				if r != null:
					return r
			"void":
				_cond("[void]", n["v"])
	return null


func _run(kind: String):
	if not patterns.has(kind):
		return null
	return _exec(_tree(patterns[kind]))


func _cmp(a: float, op: String, b: float) -> bool:
	match op:
		">=":
			return a >= b
		"<=":
			return a <= b
		">":
			return a > b
		"<":
			return a < b
		"==":
			return is_equal_approx(a, b)
	return false


func _cond(tag: String, v: Array) -> bool:
	var s: Dictionary = ai.seen()
	var foe := ai.foe
	match tag:
		"[void]":
			var r = _void(v, s)
			if r != null:
				last_result = float(r)
				return last_result != 0.0
		"[last result]":
			return _cmp(last_result, String(v[0]).trim_prefix("%"), float(v[1]))
		"[my hp down]":   # ('%', n)：HP 降到 n% 及以下（估）
			return me.hp / maxf(1.0, me.hp_max) * 100.0 <= float(v[-1])
		"[my state]":   # 原版状态编号与本作对应（估）：0 可操作，6 攻击 / 技能中，11 空中
			match int(v[0]):
				0:
					return me.is_controllable()
				6:
					return me.state in [S.ATTACK, S.SKILL, S.DASH_ATTACK, S.JUMP_ATTACK]
				11:
					return me.state in [S.JUMP, S.JUMP_ATTACK]
			return false
		"[combo]":
			var n := _combo_n if ai.now - _combo_ms < 1200.0 else 0
			return _cmp(float(n), String(v[0]), float(v[1]))
		"[my level]":   # ('is in range()', a, b)
			return me.level >= int(v[1]) and me.level <= int(v[2])
		"[target active status]":   # 编号未与 activestatus 表对应：按“目标身上有异常状态”处理（估）
			return foe != null and foe.status != null and foe.status.abnormal()
		"[cube item number]":   # 本作没有道具 / 无色小晶块：恒满足
			return true
		"[set target monster]":   # 切换目标到指定怪物（袄索女孩找自己的袄索）：不支持，按不满足
			return false
		"[check use skill]":
			var sk: DnfSkill = me.skills.get(int(v[0]))
			return sk != null and sk.cooldown_ms <= 0.0 and me.mp >= sk.mp_cost()
		"[check skill on]":
			var sk: DnfSkill = me.skills.get(int(v[0]))
			return sk != null and (sk.active or (sk.key == "aurashield" and me.mods.has("aura_shield_pct")))
		"[hp]":
			return _cmp(me.hp / maxf(1.0, me.hp_max) * 100.0, String(v[0]).trim_prefix("%"), float(v[1]))
		"[mp]":
			return _cmp(me.mp / maxf(1.0, me.mp_max) * 100.0, String(v[0]).trim_prefix("%"), float(v[1]))
		"[target distance]":
			return _cmp(absf(float(s["x"]) - me.pos.x), String(v[0]), float(v[1]))
		"[target state]":   # 原版编号对应（估）：4 倒地，0 可操作，8 / 11 空中（浮空 / 跳跃），9 受击硬直，14 / 'hold' 被抓
			if foe == null:
				return false
			match String(v[0]) if v[0] is String else str(int(v[0])):
				"4":
					return bool(s["down"])
				"0":
					return foe.is_controllable()
				"8", "11":
					return foe.state in [S.AIR, S.JUMP, S.JUMP_ATTACK]
				"9":
					return foe.state == S.HIT
				"14", "hold":
					return foe.state == S.GRABBED
			return false
		"[state]":
			var want := String(v[1]) if v.size() > 1 else ""
			var cur := {"jump": me.state == S.JUMP, "jump attack": me.state == S.JUMP_ATTACK}
			return bool(cur.get(want, false)) == (String(v[0]) == "==")
		"[my attack]":
			return last_skill_id == int(v[0])
		"[attack success]":
			return bool(_flags.get("success", false))
		"[hit]":
			return bool(_flags.get("hit", false))
	if not _warned.has(tag):
		_warned[tag] = true
		push_warning("AicRunner: 未支持的条件 %s %s" % [tag, str(v)])
	return false


## [void] 函数：返回数值（布尔记 1 / 0）；未知函数返回 null。
func _void(v: Array, s: Dictionary):
	match String(v[0]) if not v.is_empty() else "":
		"is target in attack area()":
			var fx := (float(s["x"]) - me.pos.x) * me.facing
			var dy := float(s["y"]) - me.pos.y
			return 1.0 if fx <= float(v[1]) and fx >= -float(v[2]) and dy >= -float(v[3]) and dy <= float(v[4]) else 0.0
		"is the skill in cooltime()":
			var sk: DnfSkill = me.skills.get(int(v[1]))
			return 1.0 if sk == null or sk.cooldown_ms > 0.0 else 0.0
		"check random()":
			return 1.0 if ai.rng.randf() * float(v[2]) < float(v[1]) else 0.0
		"get random()":   # (min, max) 整数随机
			return float(ai.rng.randi_range(int(v[1]), int(v[2])))
		"enemy number of in attack area()":   # (前, 后, 上, 下)：以朝向为前方，框内的敌人数
			return float(_count_in_area(v, me.world.enemies_of(me) if me.world != null else []))
		"number of in attack area()":   # (前, 后, 上, 下, 'friend', 'summon', -1)：框内自己的召唤物数（估）
			var mine: Array = []
			if me.world != null:
				for c in me.world.chars:
					if c != me and c.team == me.team and (not v.has("summon") or (c is DnfSummon and c.owner_char == me)):
						mine.append(c)
			return float(_count_in_area(v, mine))
	return null


func _count_in_area(v: Array, list: Array) -> int:
	var n := 0
	for c in list:
		if c == null or not is_instance_valid(c) or c.hp <= 0.0:
			continue
		var fx: float = (c.pos.x - me.pos.x) * me.facing
		var dy: float = c.pos.y - me.pos.y
		if fx <= float(v[1]) and fx >= -float(v[2]) and dy >= -float(v[3]) and dy <= float(v[4]):
			n += 1
	return n


# ------------------------------------------------------------------ 每次思考 / 事件
func think() -> void:
	if ai.busy() or not (me.is_controllable() or me.state == S.ATTACK):
		return
	var s: Dictionary = ai.seen()
	var dx := float(s["x"]) - me.pos.x
	var ady := absf(float(s["y"]) - me.pos.y)
	_last_act = null
	_want = -1.0   # 只有本次按 DestinationSelect 移动时才刹车；脚本出招 / 通用进攻兜底时不干预
	if absf(dx) <= vision:
		var act = _run("action")
		_last_act = act
		if _play(act):
			return
		# 脚本没给动作（多是技能冷却中）：原版引擎此时仍会普攻 / 用其它技能，这部分不在脚本里，按本档参数交给通用进攻选择
		if ai.roll(ai.param("aggression")) and not bool(s["inv"]) and ai._attack(absf(dx), ady, "normal"):
			return
	var dest = _run("dest")
	var move = _run("move")
	if trace:
		print("  aic t=%d dx=%d ady=%d act=%s dest=%s move=%s st=%s face=%d" % [int(ai.now), int(dx), int(ady), str(_last_act), str(dest), str(move), me.state_name(), me.facing])
	var dash := 1 if move is int and int(move) == 0 else -1
	var dest_type: int = int(dest) if dest is int else 10
	_want = {0: CLOSE_IN, 2: keep_distance + 250.0, 3: maxf(keep_distance * 0.5, 30.0), 11: maxf(keep_distance * 0.5, 30.0)}.get(dest_type, maxf(keep_distance, 30.0))
	match dest_type:
		0:
			ai.walk_to(dx, ady, CLOSE_IN, dash)
		2:
			ai.walk_to(dx, ady, keep_distance + 250.0, dash)
		3, 11:   # 估：贴近到保持距离一半（并对齐纵深，walk_to 自带）
			ai.walk_to(dx, ady, maxf(keep_distance * 0.5, 30.0), dash)
		_:
			ai.walk_to(dx, ady, maxf(keep_distance, 30.0), dash)


## 每帧刹车（AiController.tick 调用）：站定时转向目标；思考间隔长（原版 0.5~1 秒）时，方向键会一直按到下次思考，
## 纵向会走过头、横向会冲过目标。纵向差 8 以内松开上下；横向到达本次目标距离后松开左右。
func steer() -> void:
	if ai.busy() or ai.foe == null:
		return
	var dx: float = ai.foe.pos.x - me.pos.x
	var dy: float = ai.foe.pos.y - me.pos.y
	# 原版 APC 始终面向目标：站定（不按左右）时转身，否则停下后会背对目标出招
	if ai._move.x == 0 and me.state in [S.STAY, S.MOVE] and absf(dx) > 5.0:
		me.facing = signi(int(dx))
	if _want < 0.0:
		return
	if absf(dy) <= 8.0:
		ai._move.y = 0
	elif ai._move.y != 0 and signi(int(dy)) != ai._move.y:
		ai._move.y = 0
	if ai._move.x != 0:
		var toward: bool = signi(int(dx)) == ai._move.x
		if (toward and absf(dx) <= _want + 10.0) or (not toward and absf(dx) >= _want - 10.0):
			ai._move.x = 0


## 我方命中（success）/ 被打（hit）时执行 Event 脚本，有结果立即执行该按键流。
func on_event(kind: String) -> void:
	if kind == "success":
		_combo_n = _combo_n + 1 if ai.now - _combo_ms < 1200.0 else 1
		_combo_ms = ai.now
	_flags = {kind: true}
	var r = _run("event")
	_flags = {}
	if r != null and not ai.busy():
		_play(r)


## 执行按键流（名字或序号）；返回是否真的执行了。
func _play(result) -> bool:
	if result == null:
		return false
	var file := ""
	if result is String:
		file = streams.get(result, "")
	elif result is int and int(result) >= 0 and int(result) < stream_list.size():
		file = stream_list[int(result)]
	if file == "":
		return false
	var d = _json(dir.path_join("key").path_join(file.to_lower()))
	if not d is Dictionary:
		return false
	var t := 0.0
	var any := false
	for e in d["sections"]:
		var tag: String = e[0]
		var v: Array = e[1] if e.size() > 1 else []
		if not tag in ["[input]", "[state check]"] or v.is_empty():
			continue
		var key := String(v[0])
		var hold := float(v[1]) if v.size() > 1 else 30.0
		var wait := float(v[3]) if v.size() > 3 and String(v[2]) == "time" else 0.0
		if _emit(key, hold, t):
			any = true
		t += wait
	return any


func _emit(key: String, hold: float, t: float) -> bool:
	var face := me.facing
	var toward := signi(int(ai.foe.pos.x - me.pos.x))
	match key:
		"":
			return false
		"x":
			return _press(K.ATTACK, hold, t)
		"z":
			return _press(K.SKILL, hold, t)
		"c":
			return _press(K.JUMP, hold, t)
		"space":
			return _press(K.BUFF, hold, t)
		"up":
			return _press(K.UP, hold, t)
		"down":
			return _press(K.DOWN, hold, t)
		"left":
			return _press(K.LEFT if face > 0 else K.RIGHT, hold, t)
		"right":
			return _press(K.RIGHT if face > 0 else K.LEFT, hold, t)
		"current direction":
			return _press(K.RIGHT if face > 0 else K.LEFT, hold, t)
		"target current direction":
			if toward == 0:
				return false
			return _press(K.RIGHT if toward > 0 else K.LEFT, minf(hold, 60.0), t)
		"combo attack":
			for i in maxi(1, int(hold)):
				ai.plan(t + i * 110.0, "tap", K.ATTACK)
			return true
	var idx := "asdfgh".find(key) if key.length() == 1 else -1
	if idx < 0 and key.is_valid_int():
		idx = int(key) - 1
	if idx >= 0 and idx < quick.size():
		var sk: DnfSkill = me.skills.get(quick[idx])
		if sk != null and sk.can_use():
			ai.plan(t, "slot", sk.id)
			return true
	return false


func _press(k: int, hold: float, t: float) -> bool:
	ai.plan(t, "press", k)
	ai.plan(t + maxf(hold, DnfConst.TICK_MS * 2.0), "release", k)
	return true
