class_name DnfMobBehavior
extends RefCounted
## 怪物行为脚本基类（死亡之塔二期，开发文档“召唤体系 · 怪物”）。
## DNF-Fight/dnf/common/mobs/<mob_key>.gd 存在时，DnfSummon.spawn_monster 生成该怪物时实例化并调用 setup。
## 通用部分（[attack kind] 攻击表、引擎模块 throw / counter / hold / dash / warp / ready / 跳攻）由 DnfSummon 完成，
## 这里只写原版程序里的特殊招式；族脚本（family_*.gd）被同族怪物的脚本 extends。
## s.modules 可在 setup 里改写 / 追加（例如把咬住类招式登记成 hold 模块），s.attacks 可改 auto / 射程 / kind。


func setup(_s: DnfSummon) -> void:
	pass


## 每次决策（THINK_MS）先调用；返回 true = 本次已处理（不走默认的选招 / 走位）。
func think(_s: DnfSummon) -> bool:
	return false


## 出招前调用；返回 true = 自行处理（默认出招流程不执行）。
func on_attack(_s: DnfSummon, _e: Dictionary, _t) -> bool:
	return false


func on_frame(_s: DnfSummon, _i: int) -> void:
	pass


func step(s: DnfSummon, dt: float) -> void:
	seq_step(s, dt)


func on_hit_taken(_s: DnfSummon, _attacker, _info: DnfAttackInfo, _dmg: int) -> void:
	pass


## 动作播完时调用；返回 true = 已接管（不回待机）。
func on_ani_end(s: DnfSummon) -> bool:
	return seq_ani_end(s)


## hold 模块每结算一次（模块带 on_tick 时）。
func on_hold_tick(_s: DnfSummon, _target) -> void:
	pass


# ---------------------------------------------------------------- 工具
## 动作序列：按顺序播放 steps（{"m": "etc"/"attack", "i": 下标, "atk" / "etc_atk": [attack info] / [etc attack info] 下标（可选）,
## "pct": %, "loop_ms": 循环播放这么久,
## "vx": 横向速度}），播完回待机并进入出招间隔。期间 s.act = {"type": "seq"}，DnfSummon 不再决策。
var _seq: Array = []
var _seq_i := -1
var _seq_t := 0.0


func run_seq(s: DnfSummon, steps: Array, t = null) -> void:
	_seq = steps
	_seq_i = -1
	if t != null and is_instance_valid(t) and t.pos.x != s.pos.x:
		s.facing = int(signf(t.pos.x - s.pos.x))
	s.vel = Vector3.ZERO
	s.state = DnfCharacter.State.ATTACK
	s.act = {"type": "seq", "t": 0.0}
	_seq_next(s)


func seq_running() -> bool:
	return _seq_i >= 0


func _seq_next(s: DnfSummon) -> void:
	_seq_i += 1
	_seq_t = 0.0
	if _seq_i >= _seq.size():
		_seq_i = -1
		s.act = {}
		s.cur_atk = null
		s.vel.x = 0.0
		if s.hp > 0.0 and s.state == DnfCharacter.State.ATTACK:
			s.to_state(DnfCharacter.State.STAY)
			s.gap_left = s.atk_gap_ms
		return
	var st: Dictionary = _seq[_seq_i]
	var rel := s.motion(String(st.get("m", "etc")), int(st.get("i", 0)))
	if rel == "":
		_seq_next(s)
		return
	s.play_ani(rel, "attack")
	s.ani.loop = st.has("loop_ms")
	s.cur_atk = null
	if st.has("atk") or st.has("etc_atk"):
		var lst: Array = s.mob.get("attack_info" if st.has("atk") else "etc_attack_info", [])
		var ai := int(st.get("atk", st.get("etc_atk", 0)))
		var e := {"pct": float(st.get("pct", 100.0))}
		if st.has("magic"):
			e["magic"] = st["magic"]
		s.cur_atk = s.set_attack(String(lst[ai])) if ai < lst.size() and lst[ai] != null else s._make_info(e)
		s._apply_entry(s.cur_atk, e)
	s.vel.x = s.facing * float(st.get("vx", 0.0))


## 在 step 里调用：推进循环段。
func seq_step(s: DnfSummon, dt: float) -> void:
	if _seq_i < 0:
		return
	if s.state != DnfCharacter.State.ATTACK or s.hp <= 0.0:   # 被打断
		_seq_i = -1
		if s.act.get("type", "") == "seq":
			s.act = {}
		return
	_seq_t += dt
	var st: Dictionary = _seq[_seq_i]
	if st.has("loop_ms") and _seq_t >= float(st["loop_ms"]):
		_seq_next(s)


## 在 on_ani_end 里调用：非循环段播完进入下一段。
func seq_ani_end(s: DnfSummon) -> bool:
	if _seq_i < 0:
		return false
	if not _seq[_seq_i].has("loop_ms"):
		_seq_next(s)
	return true


## 把 [attack kind] 里 use = 0 的招改成 AI 可主动使用（原版由程序按条件触发的招，这里按权重 / 射程简化）。
static func enable(s: DnfSummon, idx: int, fields := {}) -> Dictionary:
	var e := s.attack_entry(idx)
	if e.is_empty():
		return e
	e["auto"] = true
	if float(e.get("weight", 0.0)) <= 0.0:
		e["weight"] = 20.0
	for k in fields:
		e[k] = fields[k]
	return e


static func int_data(s: DnfSummon, i: int, default := 0.0) -> float:
	var d = s.mob.get("int_data", [])
	if d is Array and i < d.size():
		return float(d[i])
	if not d is Array and i == 0 and d != null:
		return float(d)
	return default
