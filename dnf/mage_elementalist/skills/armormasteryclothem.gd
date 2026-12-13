extends DnfSkill
## 107 元素师布甲专精（被动，1 级）
## 原版：装备布甲时增加 HP/MP 最大值、MP 恢复、魔法暴击率、施放速度、智力、精神（[static data] 为各项数值）。
## 不生效：公平决斗场使用 etc/fairpvpstat.etc 的统一属性（已包含职业差异），本参考实现没有装备系统，
## 也没有暴击/智力精神等二级属性，所以这里不改 owner.mods。


func apply_passive() -> void:
	pass
