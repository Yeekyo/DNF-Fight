extends "res://dnf/gunner_mechanic/robot_skill.gd"
## 50 机械引爆
## 原版：引爆范围 prop(0)=580px 内自己的所有机器人（RX-78 / Ez-8 / Ex-S / 风暴），各自按本身的爆炸物件与伤害自爆。
## 动作：command1 → command2（原版下指令动作）。


func setup() -> void:
	cast_motions = ["throw_2-1", "throw_2-2"]


func on_release() -> void:
	var r := prop(0, 580)
	for s in owner.world.summons_of(owner):
		if s.tags.has("robot") and absf(s.pos.x - owner.pos.x) <= r and absf(s.pos.y - owner.pos.y) <= r * 0.5:
			_explode_or_expire(s)
