extends "res://dnf/fighter_striker/fighter_striker.gd"
## 街霸（女格斗家 growtype 3，觉醒：毒王 / 死亡毒雾）职业脚本。
## 继承散打脚本：格斗家通用普攻 / 跑攻 / 跳攻、属性加成与计时器封装。
## 同基础职业的通用技能复用兄弟职业脚本（DnfCharacter.JOB_SIBLINGS），专属技能见 skills/。


## 涂毒（enchantpoison.gd）持续期间：自己的攻击命中时按几率使目标中毒。
func on_attack_hit(target, info: DnfAttackInfo, dmg: int, from_object = null) -> void:
	super.on_attack_hit(target, info, dmg, from_object)
	var ep = skill("enchantpoison")
	if ep != null and ep.has_method("is_on") and ep.is_on() and target is DnfCharacter:
		ep.poison(target)
