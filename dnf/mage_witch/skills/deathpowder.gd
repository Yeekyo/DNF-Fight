extends "res://dnf/mage_witch/witch_skill.gd"
## 90 死亡粉末  →→ + Space   决斗场 Lv20，CD 40s，读条 500ms
## 原版：给扫把洒上猛毒药粉，一定时间内 [普通攻击] [前冲攻击] [跳跃攻击] [天击] [龙牙] 变成魔法攻击并增加攻击力，命中会中毒。
## 数值（level property）：持续 lv(0)ms（32 秒）；各攻击 +lv(1~8)（同冰冻粉末）；僵直 +lv(9)%（未做）；
##   中毒几率 lv(10)×0.1%、等级 lv(11)、时间 lv(12)ms、中毒攻击力 lv(13)（固定伤害，dnf_status 按施加者攻击力放大）。
##   与冰冻粉末互相顶替。攻击加成在职业脚本 mage_witch.gd。施放：buff 动作 + 光效 effect/deathpowder/cast1、cast2。

func setup() -> void:
	cast_motion = "throw_1"


func on_start() -> void:
	begin_buff("buff")
	owner.fx_once({"ani": FX + "deathpowder/cast1.ani"})
	owner.fx_once({"ani": FX + "deathpowder/cast2.ani"})


func on_buff() -> void:
	owner.mods["witch_powder"] = {"key": key, "until": owner.now_ms() + lv(0, 32000.0)}


func on_powder_hit(target) -> void:
	try_status(target, lv(10, 75.0) * 0.1, "poison", lv(12, 2000.0), {"level": lv(11, 79.0), "dmg": lv(13, 14.0)})
