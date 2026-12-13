extends DnfSkill
## 4 光剑精通（被动，装备光剑 beamswd 时生效）  决斗场 Lv1（[pvp] 段）
## 数值：0 物攻 +2.4%   1 魔攻 +2.4%   2 物理命中 +0.6%（未用）
##   3 [里·鬼剑术]感电几率 5%   6 持续 0.5 秒（weaponcombo 读取）
##   4 [连突刺]光剑气感电几率 50%   7 持续 1.0 秒   9 光剑气物理攻击力 27（dashattackmultihit 读取：没有光剑气投射物，
##     改为连突刺命中时按几率感电，估）
##   5 / 12 / 17 感电 Lv23   8 / 14 / 19 感电伤害 6
##   10 [三段斩]浮空力 102（tripleslash 读取：最后一段加浮空）
##   11 [猛龙断空斩]感电 10.5%、13 持续 5 秒（决斗场技能树没有猛龙断空斩，未用）
##   15 [拔刀斩]追击物理攻击力 55%   16 追击时感电几率 33.3%   18 持续 5 秒（momentaryslash 读取）
## 33 光剑掌握只是“允许装备光剑”，本实现不限制。
const WEAPON := "beamswd"


func apply_passive() -> void:
	if owner.weapon_type != WEAPON:
		return
	owner.mods["phys_atk_pct"] = float(owner.mods.get("phys_atk_pct", 0.0)) + prop(0)
	owner.mods["mag_atk_pct"] = float(owner.mods.get("mag_atk_pct", 0.0)) + prop(1)


## 按几率给目标感电（光剑各技能共用）：chance% / ms / 伤害。
func shock(target, chance: float, ms: float) -> void:
	try_status(target, chance, "lightning", ms, {"dmg": prop(8, 6.0)})
