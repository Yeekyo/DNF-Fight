extends "res://dnf/priest_exorcist/priest_exorcist.gd"
## 圣骑士（圣职者 growtype 1，武器十字架 cross，觉醒：天启者 / 天启之珠）职业脚本。
## 继承驱魔师脚本：圣职者通用普攻 / 跑攻 / 跳攻用内核默认实现（chr 的 attack motion / attack info），武器攻击框取默认武器图层。
## 圣职者通用技能（空斩打、虎袭、落凤锤、直拳冲击、勾拳追击、恶魔之手、武器祝福等）复用驱魔师脚本（DnfCharacter.JOB_SIBLINGS）。
## 圣骑士专属技能在 skills/*.gd（共用 crusader_skill.gd）；增益 / 回复原版作用于“1 名队员”，1v1 只作用于自己。
## 光之复仇“直接攻击时落雷”：自己的攻击命中时转发给 revengeoflight.gd。


func on_attack_hit(target, info: DnfAttackInfo, dmg: int, from_object = null) -> void:
	super.on_attack_hit(target, info, dmg, from_object)
	var r = skill("revengeoflight")
	if r != null and r.has_method("on_owner_hit"):
		r.on_owner_hit(target, info)
