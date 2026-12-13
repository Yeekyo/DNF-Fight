extends DnfSkill
## 14 巨剑精通（被动，装备巨剑 lswd 时生效）  决斗场 Lv1（[pvp] 段）
## 数值：0 物攻 +1.2%   1 魔攻 +1.2%   2 物理命中 +0.3%（未用）
##   3 [格挡]冲击波物理攻击力 22%   4 冲击波眩晕几率 6.4%   5 眩晕 Lv17   6 眩晕 1.08 秒（guard 读取）
##   7 [银光落刃]多段物理攻击力 16%（ashenfork 读取：落地冲击波后追加一次 16% 的判定，估：次数）
##   8~9 [破军升龙击]捶击物理攻击力 14~27%（本实现的破军升龙击没有捶击段，未用）
##   10 [里·鬼剑术]、11 [拔刀斩] 达蓄气上限时攻击力 +100%（本实现没有蓄气，未用）
const WEAPON := "lswd"


func apply_passive() -> void:
	if owner.weapon_type != WEAPON:
		return
	owner.mods["phys_atk_pct"] = float(owner.mods.get("phys_atk_pct", 0.0)) + prop(0)
	owner.mods["mag_atk_pct"] = float(owner.mods.get("mag_atk_pct", 0.0)) + prop(1)
