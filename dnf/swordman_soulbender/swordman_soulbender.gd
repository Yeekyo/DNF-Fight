extends "res://dnf/swordman_weaponmaster/swordman_weaponmaster.gd"
## 鬼泣（鬼剑士 growtype 2，觉醒：灵魂收割者 / 第七鬼神之怖拉修）职业脚本。
## 继承剑魂脚本：鬼剑士通用动作、武器类型（默认太刀）与武器攻击框处理一致。
## 武器（2026-12-13）：与剑魂相同，可选短剑 / 太刀 / 巨剑 / 钝器 / 光剑（攻速、攻击框、外观同剑魂）；短剑 / 太刀 / 巨剑 / 钝器精通是鬼剑士通用技能，
## 原版决斗场技能树里本职业为 10 级（剑魂 1 级 + 武器奥义），装备对应武器时生效；没有光剑精通。
## 鬼剑士通用技能复用剑魂的技能脚本（DnfCharacter.JOB_SIBLINGS），鬼神系等专属技能暂用通用实现（DnfGenericSkill），待细化。


## 鬼影步（凭依）期间：普通攻击 / 前冲攻击转换成暗属性魔法攻击，攻击力取鬼影步的第 1~4 击 / 前冲数值（ghoststep.gd attack_pct）。
func _set_basic_attack(rel: String, source: String) -> void:
	super._set_basic_attack(rel, source)
	var gs = skill("ghoststep")
	if cur_atk == null or gs == null or not gs.possessed():
		return
	var i := -1
	if source.begins_with("attack"):
		i = int(source.substr(6)) - 1
	elif source != "dashattack":
		return
	cur_atk.attack_type = "magic"
	cur_atk.element = "dark"
	cur_atk.power_pct = gs.attack_pct(i)
