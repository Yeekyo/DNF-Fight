extends DnfSkill
## 174 基础精通（被动）  prop(0) 基本攻击力增加% / prop(1) 前冲攻击% / prop(2) 跳跃攻击%
## 决斗场技能树等级 80，但 [pvp] 等级数值全为 0 —— 决斗场里不生效（与原版一致）。


func apply_passive() -> void:
	var v := prop(0)
	if v != 0.0:
		owner.mods["basic_attack_pct"] = float(owner.mods.get("basic_attack_pct", 0.0)) + v
