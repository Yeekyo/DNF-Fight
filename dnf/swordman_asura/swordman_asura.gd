extends "res://dnf/swordman_weaponmaster/swordman_weaponmaster.gd"
## 阿修罗（鬼剑士 growtype 4，觉醒：大暗黑天 / 暗天波动眼）职业脚本。
## 继承剑魂脚本：鬼剑士通用动作、默认太刀与武器攻击框处理一致。
## 武器（2026-12-13）：与剑魂相同，可选短剑 / 太刀 / 巨剑 / 钝器 / 光剑（攻速、攻击框、外观同剑魂）；短剑 / 太刀 / 巨剑 / 钝器精通是鬼剑士通用技能，
## 原版决斗场技能树里本职业为 10 级（剑魂 1 级 + 武器奥义），装备对应武器时生效；没有光剑精通。
## 同基础职业的通用技能复用兄弟职业脚本（DnfCharacter.JOB_SIBLINGS），专属技能见 skills/（波动剑系共用 wave_cast.gd，波动眼变异见 skills/waveeye.gd）。


## 暗天波动眼开启中：普攻第 1~3 击换成 waveeyeattack1~3（无属性魔法，攻击力取觉醒 prop(8~10)）。
func start_attack(i: int) -> void:
	super.start_attack(i)
	var eye = skill("waveeye")
	if eye == null or not eye.is_on() or i > 2:
		return
	play_ani("animation/waveeyeattack%d" % (i + 1), "attack")
	set_attack("attackinfo/waveeyeattack%d" % (i + 1))
	cur_atk.source = "attack%d" % (i + 1)
	cur_atk.attack_type = "magic"
	cur_atk.power_pct = eye.prop(8 + i, [72.0, 79.0, 86.0][i])
