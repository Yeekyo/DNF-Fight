extends "res://dnf/priest_avenger/avenger_skill.gd"
## 114 镰刀精通（复仇者被动）  决斗场 Lv10
## skl：使用镰刀系列武器攻击敌人时，基本攻击类型变成魔法攻击，同时增加武器的魔法攻击力、攻击速度和暗属性抗性，并减少光属性抗性。
## 数值：prop(0)=lv0 魔攻 +10%；prop(1)=lv0 攻速 +10%（说明里两项同列，取 lv1=15 当攻速？按说明显示值 10%）；
##       prop(2)=lv1 暗抗 +15；prop(3)=lv2 光抗 -15（说明显示值）。决斗场 level row [10, 15, 15, 10]。
## 实现：本作复仇者固定使用镰刀；普攻变为魔法攻击在职业脚本 _set_basic_attack 里处理。
## 估：“武器的魔法攻击力”按整体魔攻 % 处理（内核没有武器魔攻单项）。

func apply_passive() -> void:
	var o = owner
	o.mods["mag_atk_pct"] = float(o.mods.get("mag_atk_pct", 0.0)) + prop(0, 10.0)
	o.mods["attack_rate"] = float(o.mods.get("attack_rate", 1.0)) * (1.0 + prop(1, 10.0) / 100.0)
	if o.has_method("add_stat"):
		o.add_stat("dark resistance", prop(2, 15.0))
		o.add_stat("light resistance", -prop(3, 15.0))
