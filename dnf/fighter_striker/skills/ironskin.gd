extends DnfSkill
## 7 钢筋铁骨（被动）  决斗场 Lv23
## 数值：prop(0)=lv(0) 增加物防（1467）  prop(1)=lv(1) 增加体力（38）
## 该技能有专门的 [pvp] 等级数值，说明决斗场里生效：物防加到职业脚本的 stat_add（DnfCharacter.stat 叠加）。
## 体力（基础属性）在公平决斗场里由 fairpvpstat 固定，这里不再换算成 HP/防御。


func apply_passive() -> void:
	if owner.has_method("add_stat"):
		owner.add_stat("physical defense", prop(0, 1467.0))
