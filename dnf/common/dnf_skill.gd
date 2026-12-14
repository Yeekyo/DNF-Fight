class_name DnfSkill
extends RefCounted
## 技能基类。每个技能一个脚本：res://dnf/<职业>/skills/<skl 文件名>.gd（extends DnfSkill）。
## 没有脚本的技能用本类按数据运行（被动只读数值；主动技能没有行为）。
##
## 生命周期（由 DnfCharacter 调用）：
##   setup()                     载入后一次：预载 ani/atk、读等级数值
##   apply_passive()             被动/常驻效果（改属性），载入后一次
##   want_trigger(inp) -> bool   本帧是否触发（默认：skl [command] 搓招匹配；技能可覆写条件指令）
##   can_use() -> bool           状态/冷却/MP 检查
##   on_start()                  开始：播放动作、设置攻击信息
##   on_update(dt_ms)            每逻辑帧
##   on_frame(i, frame)          ani 进入第 i 帧（读 [SET FLAG] 等做帧事件）
##   on_ani_end()                当前 ani 播放结束（默认结束技能）
##   on_hit(target, info, dmg)   本技能的攻击命中
##   on_landed()                 技能中落地
##   on_end(interrupted)         结束/被打断
##   on_owner_state(state)       非技能状态下也会调用（给“特定动作中按键”的派生技能用，如连突刺）
##
## 数值：lv(i) = 决斗场 [level info] 当前等级第 i 列；sd(i) = [static data] 第 i 项。

var owner  # DnfCharacter
var id := 0
var key := ""
var level := 1
var data := {}
var steps: Array = []          # 解析后的指令
var cooldown_ms := 0.0
## 原版 skl [shake screen]：本次施放首次命中时由内核震屏（DnfCharacter.on_attack_hit）。技能自己控制震屏时机时设为 false。
var auto_shake := true
var active := false
var t_ms := 0.0
var phase := 0
var vars := {}
## 可从哪些状态释放（默认地面可控状态与普攻中，即原版的“普攻取消”）
var usable_states: Array = []
## 技能中能否被其它技能取消（原版 60 版大多不可）
var cancelable_by_skill := false
## 技能中可被取消时，只允许取消进入这些技能（skl 文件名）；空 = 不限（派生技：后跳→后跳斩、龙牙→天击）
var cancel_into: Array = []
## 不是当前技能时也接收受击前钩子（被动 / 持续 buff：魔法护盾、移动施法、逆转反击记录背击）
var pre_hit_always := false
## 释放时是否转向当前按住的横向方向（原版指令技能按当前朝向释放，默认不转）
var turn_on_start := false


func _init_skill(o, skill_data: Dictionary) -> void:
	owner = o
	data = skill_data
	id = int(skill_data.get("id", 0))
	key = str(skill_data.get("key", ""))
	level = int(skill_data.get("level", 1))
	steps = DnfInput.parse_command(skill_data.get("command", []))
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH,
		DnfCharacter.State.ATTACK, DnfCharacter.State.DASH_ATTACK]


# ------------------------------------------------------------------ 覆写点
func setup() -> void:
	pass


func apply_passive() -> void:
	pass


func want_trigger(inp: DnfInput) -> bool:
	return not steps.is_empty() and inp.match_command(steps, owner.facing)


func extra_condition() -> bool:
	return true


## 默认（没有脚本的主动技能）立即结束。子类必须覆写。
func on_start() -> void:
	finish()


func on_update(_dt_ms: float) -> void:
	pass


func on_frame(_i: int, _frame: Dictionary) -> void:
	pass


func on_ani_end() -> void:
	finish()


func on_hit(_target, _info: DnfAttackInfo, _dmg: int) -> void:
	pass


func on_landed() -> void:
	pass


func on_end(_interrupted: bool) -> void:
	pass


func on_owner_state(_state: int, _dt_ms: float) -> void:
	pass


## 受击前钩子（DnfWorld.apply_hit 结算伤害前调用；当前技能，或 pre_hit_always 的技能）。
## hit 字段：attacker、target、info、object（投射物，近战为 null）、source（判方向用的位置来源）、
##   dmg、back（来自背后）、counter（破招）、crit、blocked。
## 可改 hit.dmg、把 hit.info 换成副本（如 reaction="none" 不进硬直）、设 hit.blocked=true 完全挡下。
func on_owner_pre_hit(_hit: Dictionary) -> void:
	pass


## 当前技能能否被 other 取消（技能中检测其它技能时调用）。
func can_be_canceled_by(other) -> bool:
	return cancelable_by_skill and (cancel_into.is_empty() or other.key in cancel_into)


# ------------------------------------------------------------------ 通用逻辑
func is_passive() -> bool:
	return str(data.get("type", "")) == "[passive]"


## 触发检测优先级：默认 = 指令长度（长指令优先）；条件派生技（“xx 中按 X”）应覆写为更高值。
func trigger_priority() -> int:
	return command_length()


func command_length() -> int:
	var n := 0
	for s in steps:
		n += s.size()
	return n


func mp_cost() -> float:
	var v = data.get("mp")
	return 0.0 if v == null else float(v)


func cool_ms() -> float:
	var v = data.get("cool_time_ms")
	return 0.0 if v == null else float(v)


func can_use() -> bool:
	if is_passive() or cooldown_ms > 0.0 or owner.mp < mp_cost():
		return false
	if owner.state == DnfCharacter.State.SKILL:
		if owner.cur_skill == null or owner.cur_skill == self or not owner.cur_skill.can_be_canceled_by(self):
			return false
	elif not owner.state in usable_states:
		return false
	return extra_condition()


## 决斗场等级数值第 i 列（skl [pvp] [level info]）。
func lv(i: int, default := 0.0) -> float:
	var row: Array = data.get("level_row", [])
	return float(row[i]) if i < row.size() else default


## skl [level property] 第 i 个占位符的显示值。每个占位符是 (类型, 列, 缩放) 三元组：
##   类型 -1：等级列（一般是攻击力%）；-2：等级列（固定伤害）；其它负数也按等级列；
##   类型 ≥0：[static data] 的列（多段次数、范围比率等）。
## 例：三段斩 prop(0)=88(%) prop(1)=9(固定)；受身蹲伏 prop(0)=1.5(秒)。
func prop(i: int, default := 0.0) -> float:
	var lp = data.get("level_property")
	if not lp is Array or lp.size() < 6 + i * 3:
		return default
	var kind := int(lp[3 + i * 3])
	var col := int(lp[4 + i * 3])
	var scale := float(lp[5 + i * 3])
	return (sd(col, default) if kind >= 0 else lv(col, default)) * scale


## [static data] 第 i 项。
func sd(i: int, default := 0.0) -> float:
	var row: Array = data.get("static_data", [])
	return float(row[i]) if i < row.size() else default


func tick_cooldown(dt_ms: float) -> void:
	cooldown_ms = maxf(0.0, cooldown_ms - dt_ms)


func start_cooldown(ms := -1.0) -> void:
	cooldown_ms = cool_ms() if ms < 0.0 else ms


# ------------------------------------------------------------------ 给子类用的快捷方法
func play(rel: String, speed_kind := "attack") -> DnfAni:
	return owner.play_ani(rel, speed_kind)


func set_attack(rel: String, pct := -1.0, fixed := 0.0) -> DnfAttackInfo:
	var a: DnfAttackInfo = owner.set_attack(rel)
	if pct >= 0.0:
		a.power(pct, fixed)
	a.source = key
	return a


## 逻辑随机统一用世界的 RNG（联机锁步要求双方同种子得到同结果；全局 randf / randi 不可用）。
## 只有画面表现（粒子、震屏）可以用全局随机。
func rng() -> RandomNumberGenerator:
	if owner != null and owner.world != null:
		return owner.world.rng
	if _rng_fallback == null:
		_rng_fallback = RandomNumberGenerator.new()
	return _rng_fallback


var _rng_fallback: RandomNumberGenerator = null


func spawn(obj_rel: String, offset := Vector3.ZERO, params := {}) -> DnfPassiveObject:
	var p: DnfPassiveObject = owner.spawn_object(obj_rel, offset, params)
	if p.info != null:
		p.info.source = key
	return p


## 结束技能并回到可控状态（空中则转为下落）。
func finish() -> void:
	owner.end_skill(self, false)


## 横向位移速度（相对朝向，px/s）。
func move_forward(px_per_s: float) -> void:
	owner.vel.x = px_per_s * owner.facing


func elapsed() -> float:
	return t_ms


## 按几率（%）给目标施加异常状态（DnfStatus：stun/freeze/slow/lightning/blind/bleeding…）。
func try_status(target, chance_pct: float, kind: String, ms: float, params := {}) -> bool:
	if target == null or not target.has_method("apply_status") or owner.world == null:
		return false
	if not owner.world.roll(chance_pct):
		return false
	return target.apply_status(kind, ms, params, owner)
