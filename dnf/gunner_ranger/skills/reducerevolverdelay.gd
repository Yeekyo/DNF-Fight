extends DnfSkill
## 22 左轮精通 Revolver Panning（被动）  Lv10（skl 只有通用段，决斗场也按此生效）
## 数值（level row [30, 20]）：prop(0)=30 发射后的延迟时间减少率 %   prop(1)=20 穿刺力增加率 %
## 效果：mods.revolver_delay_reduce → gunner_ranger.gd 的 shot_delay_ms()（普攻连射间隔 ×0.7）。
## 穿刺力（对霸体/护甲的穿透）内核没有对应概念，只记录在 mods.revolver_pierce_pct，不生效。


func apply_passive() -> void:
	owner.mods["revolver_delay_reduce"] = prop(0, 30.0)
	owner.mods["revolver_pierce_pct"] = prop(1, 20.0)
