extends "res://dnf/mage_witch/witch_skill.gd"
## 89 冰冻粉末  ←→ + Space   决斗场 Lv20，CD 40s，读条 500ms
## 原版：给扫把洒上寒冰药粉，一定时间内 [普通攻击] [前冲攻击] [跳跃攻击] [天击] [龙牙] 变成魔法攻击并增加攻击力，命中会冰冻。
## 数值（level property）：持续 lv(0)ms（32 秒）；普攻 1~3 击 +lv(1~3)、跳攻 1 / 2 击 +lv(4) / lv(5)、前冲 +lv(6)、
##   天击 +lv(7)、龙牙 +lv(8)（固定伤害，走固定伤害通道）；僵直时间 +lv(9)%（未做：内核僵直由攻击信息决定）；
##   冰冻几率 lv(10)×0.1%、Lv lv(11)、持续 lv(12)ms。与死亡粉末互相顶替。攻击加成在职业脚本 mage_witch.gd。
## 施放：buff 动作 + 光效 effect/chillingpowder/cast。

func setup() -> void:
	cast_motion = "throw_1"


func on_start() -> void:
	begin_buff("buff")
	owner.fx_once({"ani": FX + "chillingpowder/cast.ani"})


func on_buff() -> void:
	owner.mods["witch_powder"] = {"key": key, "until": owner.now_ms() + lv(0, 32000.0)}


func on_powder_hit(target) -> void:
	try_status(target, lv(10, 31.0) * 0.1, "freeze", lv(12, 2100.0), {"level": lv(11, 79.0)})
