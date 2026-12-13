extends DnfSkill
## 105 流心  无指令（快捷栏释放）  Lv1  决斗场 CD 2s（结束后计算，[auto cooltime apply] 0）  MP 20  施放时间 500ms
## [maintain MP] 10/秒：保持流心姿势时持续消耗（第一列，估）
## ani：flowmindstart（第 0 帧 10000ms 保持帧 = 施放时间，之后 80ms×3 摆架势）→ flowmindstay（单帧循环）
## 行为：进入“流心”架势，架势中按 X → 流心:刺、C → 流心:跃、Z → 流心:升（各派生技能自己检测按键，
##       本技能 cancelable_by_skill=true 让派生技能可以接上）。架势最长保持 STANCE_MS，超时或 MP 不足收招。
## 不造成伤害（smoke hits=0 属正常）。
## 估：STANCE_MS、派生可输入时刻（从起手第 1 帧开始）。

const STANCE_MS := 1500.0   # 估：架势最长保持时间
const MAINTAIN_MP := 10.0   # [maintain MP] 第一列（每秒，估）


func setup() -> void:
	cancelable_by_skill = true


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	vars["ready"] = false
	play("flowmindstart", "cast")


func on_update(dt: float) -> void:
	var a: DnfAni = owner.ani
	if phase == 0:
		if a.index == 0 and t_ms >= float(data.get("casting_time_ms", 500.0)):
			a.set_frame(1)
			vars["ready"] = true
	else:
		owner.mp = maxf(0.0, owner.mp - MAINTAIN_MP * dt / 1000.0)
		if t_ms - float(vars.get("stay_t", 0.0)) >= STANCE_MS or owner.mp <= 0.0:
			finish()


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		vars["ready"] = true
		vars["stay_t"] = t_ms
		play("flowmindstay", "none")
		owner.ani.loop = true


func on_end(_interrupted: bool) -> void:
	start_cooldown()


## 派生技能用：当前是否处于可派生的流心架势。
func in_stance() -> bool:
	return active and bool(vars.get("ready", false))
