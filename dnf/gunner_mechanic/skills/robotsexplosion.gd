extends "res://dnf/gunner_mechanic/robot_skill.gd"
## 50 机械引爆
## 原版：引爆范围 prop(0)=580px 内自己的所有机器人（RX-78 / Ez-8 / Ex-S / 风暴），各自按本身的爆炸物件与伤害自爆。
## 动作：command1 → command2（原版下指令动作）。
## 特效：下指令第二段第 0 帧在自己脚下同时播 effect/robotsexplosion1/2/3（地面信号波，ani 内已各自延后 0/70/140ms），贴地留在原处。


func setup() -> void:
	cast_motions = ["throw_2-1", "throw_2-2"]


func on_release() -> void:
	for n in [1, 2, 3]:
		owner.world.play_fx("character/gunner/effect/animation/robotsexplosion%d.ani" % n, owner.pos, owner.facing, {"ground": true})
	var r := prop(0, 580)
	for s in owner.world.summons_of(owner):
		if s.tags.has("robot") and absf(s.pos.x - owner.pos.x) <= r and absf(s.pos.y - owner.pos.y) <= r * 0.5:
			_explode_or_expire(s)
