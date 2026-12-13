extends "res://dnf/priest_exorcist/skills/chakraofpassion.gd"
## 48 脉轮：曜日  指令：↓→ + Space   决斗场 Lv19，CD 40s，MP 173
## 数值：prop(0)=lv(0)×0.001 持续 20 秒；prop(1)=lv(1) 智力 +200；prop(2)=lv(2)×0.1 施放速度 +14.3%。
## 与烈焰互斥（同一 buff key）。光效目录 chakraofcalmness。换算（估）：智力 → 魔攻 %（10 点 ≈ 1%）。


func fx_dir() -> String:
	return "chakraofcalmness"


func deltas() -> Dictionary:
	return {"mag_atk_pct": stat_to_pct(prop(1, 200.0)), "cast_rate": 1.0 + prop(2, 14.3) / 100.0}
