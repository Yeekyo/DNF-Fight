extends DnfSkill
## 13 太刀精通（被动，装备太刀 katana 时生效）  决斗场 Lv1（[pvp] 段）
## 数值：prop(0) = lv(0)×0.1 物攻增加比率 1.3%   prop(1) = lv(9)×0.1 魔攻增加比率 1.2%
##       prop(2) = lv(1)×0.1 物理命中 0.3%（内核无命中判定，未用）
##       prop(3) = lv(3) [空中连斩]附加物理攻击力 30%（jumpattackmulti 读取）
##       prop(4) = lv(4) [拔刀斩]追击时物理攻击力 75%（momentaryslash 读取）
## 另外：三段斩在太刀精通生效时变为 5 连斩（tripleslash 用 owner.mastery("blademastery") 判断）。
const WEAPON := "katana"


func apply_passive() -> void:
	if owner.weapon_type != WEAPON:
		return
	owner.mods["phys_atk_pct"] = float(owner.mods.get("phys_atk_pct", 0.0)) + prop(0)
	owner.mods["mag_atk_pct"] = float(owner.mods.get("mag_atk_pct", 0.0)) + prop(1)
