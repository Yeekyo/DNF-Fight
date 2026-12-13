extends "res://dnf/priest_crusader/crusader_skill.gd"
## 86 信念光环（觉醒被动）  原版：生成使队员增加力量、体力、智力和精神的光环（范围 sd(0)=400px）。
## 数值：prop(0)/prop(1)=lv(0)/lv(1) 力量最少 / 最多 +1/+12；prop(2)/prop(3) 智力 +1/+12；prop(4)/prop(5) 体力 +1/+6；prop(6)/prop(7) 精神 +1/+11。
## 1v1 只对自己。“最少 / 最多”原版按范围内人数或距离变化，取最多值（估）；力量 / 智力按 10 点 ≈ 1% 物攻 / 魔攻换算（估）。
## 光效：character/priest/effect/animation/auraoffaith/aura（脚下光环，循环）。

func apply_passive() -> void:
	owner.mods["phys_atk_pct"] = float(owner.mods.get("phys_atk_pct", 0.0)) + stat_to_pct(prop(1, 12.0))
	owner.mods["mag_atk_pct"] = float(owner.mods.get("mag_atk_pct", 0.0)) + stat_to_pct(prop(3, 12.0))
	owner.set_buff_fx("auraoffaith", {"loop": [{"ani": fx_path("auraoffaith/aura"), "ground": true}]})
