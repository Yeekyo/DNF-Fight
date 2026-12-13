extends DnfSkill
## 15 钝器精通（被动，装备钝器 club 时生效）  决斗场 Lv1（[pvp] 段）
## 数值：0 物攻 +1.2%   1 魔攻 +1.2%   2 物理命中 +0.4%（未用）
##   3 [后跳斩]浮空力 350   4 [后跳斩]冲击波物理攻击力 15（backstepcutter 读取；冲击波按百分比，估）
##   5 对眩晕状态的敌人攻击力增加率 133（原文 <int>%；决斗场按 13.3% 计，估：疑为千分比）→ mods.vs_stun_pct（DnfWorld.compute_damage）
##   6 [银光落刃]冲击波范围 +100%（ashenfork 读取）
##   7 [破军升龙击]冲击波物理攻击力 60（chargecrash 读取，估：按百分比）   8~9 捶击 15~30%（没有捶击段，未用）
##   10 跳跃攻击浮空力 +100   11 跳跃攻击冲击波物理攻击力 18（swordman_weaponmaster.gd 处理）
##   12 [幻影剑舞]冲击波 144%（决斗场技能树没有幻影剑舞，未用）
## 冲击波 = po/bluntmasterysub（原版“钝器精通冲击波”物件）。
const WEAPON := "club"


func apply_passive() -> void:
	if owner.weapon_type != WEAPON:
		return
	owner.mods["phys_atk_pct"] = float(owner.mods.get("phys_atk_pct", 0.0)) + prop(0)
	owner.mods["mag_atk_pct"] = float(owner.mods.get("mag_atk_pct", 0.0)) + prop(1)
	owner.mods["vs_stun_pct"] = float(owner.mods.get("vs_stun_pct", 0.0)) + prop(5, 133.0) / 10.0
