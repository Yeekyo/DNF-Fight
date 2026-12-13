extends DnfSkill
## 19 魔法记忆（被动）
## prop(0) 施放速度增加率 %（lv0×0.1 = 25%），prop(1) 蓄气时间（上限）减少率 %（lv1×0.1 = 20%）。数据来自 skl 通用段（无 [pvp] 段）。
## 实现：mods.cast_rate ×(1+25%)（DnfCharacter.rate("cast") 使用，读条时间、施法动作都按它缩短）；
##       mods.charge_rate ×(1-20%)（mage_skill.gd 的蓄气上限使用）。


func apply_passive() -> void:
	owner.mods["cast_rate"] = float(owner.mods.get("cast_rate", 1.0)) * (1.0 + prop(0) / 100.0)
	owner.mods["charge_rate"] = float(owner.mods.get("charge_rate", 1.0)) * (1.0 - prop(1) / 100.0)
