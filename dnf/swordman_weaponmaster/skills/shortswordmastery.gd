extends DnfSkill
## 12 短剑精通（被动，装备短剑 sswd 时生效）  决斗场 Lv1（[pvp] 段）
## 数值（prop 下标 = level_property 占位符顺序）：
##   0 物攻 +1.4%   1 魔攻 +1.2%   2 物理命中 +0.3%（内核无命中判定，未用）
##   3 [上挑]追加物理攻击力 60%（upperslash 读取）   4 [上挑]浮空力比率 99.99%（≈不变，未用）
##   5 [里·鬼剑术]、[上挑]、普攻的剑气攻击力 +10%（本实现没有短剑剑气投射物，未用）
##   6 [破军升龙击]、[流心：刺]、[三段斩]攻击力 +5%（chargecrash / flowmindone / tripleslash 读取）
##   7 [格挡]冲击波物理攻击力 42%   8 冲击波眩晕几率 8%   9 眩晕 Lv17   10 眩晕 1.2 秒（guard 读取）
##   11 [拔刀斩]剑气攻击力 +10%（momentaryslash 读取）
const WEAPON := "sswd"


func apply_passive() -> void:
	if owner.weapon_type != WEAPON:
		return
	owner.mods["phys_atk_pct"] = float(owner.mods.get("phys_atk_pct", 0.0)) + prop(0)
	owner.mods["mag_atk_pct"] = float(owner.mods.get("mag_atk_pct", 0.0)) + prop(1)
