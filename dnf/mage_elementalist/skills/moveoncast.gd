extends DnfSkill
## 38 移动施法（被动）
## prop(0) 移动速度比率 %（lv0×0.1 = 80%），prop(1) 受伤增加比率 %（lv1×0.1 = 25%）。数据来自 skl 通用段。
## 原版：蓄气型技能在蓄气时间内可以移动和前冲，移动时受到的伤害增加。
## 实现：mods.move_on_cast = 0.8（mage_skill.gd 蓄气阶段按此比例移动）；
##       mods.move_cast_dmg_pct = 25（受击前钩子：蓄气中移动时伤害 ×1.25）。前冲（蓄气中跑动）未单独实现，按走路处理。


func apply_passive() -> void:
	owner.mods["move_on_cast"] = prop(0) / 100.0
	owner.mods["move_cast_dmg_pct"] = prop(1)


func setup() -> void:
	pre_hit_always = true


func on_owner_pre_hit(hit: Dictionary) -> void:
	if owner.mods.get("cast_moving", false):
		hit["dmg"] = int(hit["dmg"] * (1.0 + float(owner.mods.get("move_cast_dmg_pct", 0.0)) / 100.0))
