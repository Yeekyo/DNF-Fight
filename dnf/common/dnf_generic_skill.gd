class_name DnfGenericSkill
extends DnfSkill
## 通用实现，待细化：没有专门行为脚本的主动技能（新职业接入时）按 skills.json 的数据驱动执行。
## 规则（全部是估，逐职业细化时由各自的 skills/<key>.gd 覆盖）：
##   - 主动作：data.anis 里文件名以技能 key 开头的动作（key、key1、key2…、keyready…），按“起手 → 本体 → 收招”排序后依次播放；
##     没有匹配时取第一个动作；一个动作都没有时播放 chr 的施放动作（throw 1-1 / buff）。
##   - 攻击信息：与当前动作同名的 .atk，否则以 key 开头的第一个，否则第一个；伤害 = 决斗场等级数值第 0 列（%），
##     超出合理范围时用 100%；固定伤害取第 1 列（若 level property 第 2 个占位符是固定值）。
##   - 投射物：data.objs 里以 key 开头的第一个（没有时取第一个），在主动作第一个攻击帧（无攻击帧时 40% 处）生成一次，前方 60px。
##   - 技能期间不移动；动作全部播完结束；总时长超过 MAX_MS 强制结束。
##   - 指令、冷却、MP、觉醒标记沿用 DnfSkill / DnfCharacter 的通用流程。

const MAX_MS := 4000.0
const ORDER_HEAD := ["ready", "start", "cast", "charge", "try"]
const ORDER_TAIL := ["finish", "end", "after", "land"]

var _seq: Array = []        # 依次播放的动作 rel
var _seq_i := 0
var _obj := ""
var _obj_done := false
var _spawn_at := -1.0       # 主动作内的生成时刻（ms）


## 指令说明里的前置条件 → 可用状态（原版写在 [command key explain] 里，如“(跳跃状态下) C”“(前冲攻击中) X”）。
const CONDITIONS := [
	[["跳跃状态", "跳跃中", "在空中", "空中"], [DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]],
	[["前冲攻击", "冲刺攻击"], [DnfCharacter.State.DASH_ATTACK]],
	[["前冲中", "冲刺中", "奔跑中", "跑动中"], [DnfCharacter.State.DASH]],
	[["倒地状态"], [DnfCharacter.State.DOWN]],
	[["普通攻击中", "攻击中"], [DnfCharacter.State.ATTACK]],
	[["技能使用中"], [DnfCharacter.State.SKILL]],   # 暗夜“终结追击”等技能中派生：不能在站立时抢走同键指令
]


func setup() -> void:
	_seq = _pick_sequence()
	_obj = _pick(data.get("objs", []))
	var ex := String(data.get("command_explain", ""))
	# “([意念驱动]状态下) Z”“([俯冲]动作中) →+X”：依赖另一个技能的状态 / 动作，通用实现判断不了，只允许快捷栏释放（不抢普攻 / 同键指令）
	if RegEx.create_from_string("\\[[^\\]]+\\]\\s*(状态下|动作中|使用中)").search(ex) != null:
		steps = []
		return
	for c in CONDITIONS:
		for w in c[0]:
			if ex.contains(w):
				usable_states = c[1].duplicate()
				return
	# 没有前置条件、指令只有一个 X 或 C 的：会吞掉普攻 / 跳跃，只允许快捷栏释放
	var keys: Array = data.get("command", []).filter(func(t): return t != "," and t != "&")
	if keys.size() == 1 and keys[0] in ["(ATTACK)", "(JUMP)"]:
		steps = []


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_seq_i = 0
	_obj_done = _obj == ""
	if _seq.is_empty():
		var m: String = owner.motion("throw_1-1") if owner.motion("throw_1-1") != "" else owner.motion("buff")
		_seq = [m] if m != "" else []
	if _seq.is_empty():
		_spawn_obj()
		finish()
		return
	_play_step()


func _play_step() -> void:
	var rel: String = _seq[_seq_i]
	var a := play(rel)
	var atk := _pick_atk(rel)
	if atk != "":
		set_attack(atk, _pct(), _fixed())
	# 投射物在第一个有攻击框的帧生成（没有攻击帧则在 40% 处）
	_spawn_at = a.total_ms() * 0.4 if a != null and a.is_valid() else 0.0
	if a != null and a.is_valid():
		var t := 0.0
		for f in a.frames:
			if not (f.get("atk", []) as Array).is_empty():
				_spawn_at = t
				break
			t += float(f.get("delay", 0))


func on_update(_dt: float) -> void:
	if not _obj_done and owner.ani != null and owner.ani.elapsed_ms() >= _spawn_at:
		_spawn_obj()
	if t_ms > MAX_MS:
		finish()


func on_ani_end() -> void:
	if not _obj_done:
		_spawn_obj()
	_seq_i += 1
	if _seq_i >= _seq.size():
		finish()
		return
	_play_step()


func _spawn_obj() -> void:
	_obj_done = true
	if _obj == "":
		return
	spawn(_obj, Vector3(60, 0, 0), {"pct": _pct(), "fixed": _fixed(), "life_ms": 3000.0})


# ------------------------------------------------------------------ 数据挑选
func _base(rel: String) -> String:
	return rel.get_file().get_basename().to_lower()


func _matches(rel: String) -> bool:
	return _base(rel).begins_with(key.to_lower())


func _pick(list: Array) -> String:
	for r in list:
		if _matches(String(r)):
			return String(r)
	return String(list[0]) if not list.is_empty() else ""


func _pick_sequence() -> Array:
	var anis: Array = data.get("anis", [])
	var own: Array = anis.filter(func(r): return _matches(String(r)))
	if own.is_empty():
		return [String(anis[0])] if not anis.is_empty() else []
	own.sort_custom(func(a, b): return _rank(String(a)) < _rank(String(b)) or (_rank(String(a)) == _rank(String(b)) and String(a) < String(b)))
	return own.slice(0, 4)


func _rank(rel: String) -> int:
	var b := _base(rel)
	for w in ORDER_HEAD:
		if b.contains(w):
			return 0
	for w in ORDER_TAIL:
		if b.contains(w):
			return 2
	return 1


func _pick_atk(ani_rel: String) -> String:
	var atks: Array = data.get("atks", [])
	var b := _base(ani_rel)
	for r in atks:
		if _base(String(r)) == b:
			return String(r)
	return _pick(atks)


func _pct() -> float:
	var v := lv(0, 100.0)
	return v if v > 0.0 and v <= 5000.0 else 100.0


func _fixed() -> float:
	var lp = data.get("level_property")
	if lp is Array and lp.size() >= 9 and int(lp[6]) == -2:
		return lv(int(lp[7]), 0.0)
	return 0.0
