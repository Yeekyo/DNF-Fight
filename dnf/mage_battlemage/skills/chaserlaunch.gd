extends DnfSkill
## 39 炫纹发射  无指令（快捷栏）  决斗场 Lv1，CD 1s，MP 0
## skl：“向直接攻击的最后 1 名敌人发射当前炫纹中的 1 个，只能在直接攻击敌人后的一定时间内使用。”
## 数值：prop(0)=sd(0)×0.001 = 0.35 秒（炫纹发射持续时间：这里作为炫纹飞到目标的时间）。
## 实现：职业脚本 mage_battlemage.gd 的炫纹系统——发射最旧的一个炫纹，飞向最后一次直接攻击命中的敌人
##       （命中后 LAUNCH_WINDOW_MS 内，估），命中造成属性魔法固定伤害并给自己属性 buff。可在普攻 / 跑攻 / 跳跃中使用。
## 估：可用时间窗口（原版写在程序里）。


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH,
		DnfCharacter.State.ATTACK, DnfCharacter.State.DASH_ATTACK, DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]


func extra_condition() -> bool:
	return not owner.bellatrix_on and not owner.chasers.is_empty() and owner.recent_direct_target() != null


func on_start() -> void:
	owner.launch_chaser(owner.recent_direct_target(), prop(0, 0.35) * 1000.0)
	finish()
