extends DnfSkill
## 7 逆转反击  指令：(被背击时) Z    决斗场 Lv13  CD 25s
## 数值：prop(0) = lv(1) 物理攻击力 172%（lv(0)=300 未在说明中出现）
## ani：animation/hitback（全程 [DAMAGE TYPE] 霸体）  atk：attackinfo/hitback（击倒，推 600 浮空 220，挑起）
## 条件：处于站立受击硬直（HIT）且最近 BACK_WINDOW_MS 内被从背后攻击（内核 DnfCharacter.last_back_hit_ms，按攻击来源位置判定）。
##       内核受击时已转身面向攻击者，所以直接向前反击。
## 估：BACK_WINDOW_MS。

const BACK_WINDOW_MS := 600.0  # 估：被背击后可反击的时间窗


func setup() -> void:
	usable_states = [DnfCharacter.State.HIT]


func trigger_priority() -> int:
	return 120


func extra_condition() -> bool:
	if owner.state != DnfCharacter.State.HIT:
		return true  # 强制释放（测试/AI）时不检查
	return owner.now_ms() - float(owner.last_back_hit_ms) <= BACK_WINDOW_MS


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.hitstun_ms = 0.0
	play("hitback")
	set_attack("hitback", prop(0, 172.0))
