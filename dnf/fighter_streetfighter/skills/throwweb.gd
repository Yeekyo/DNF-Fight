extends DnfSkill
## 52 罗网投掷  指令：←↑→ + Z    决斗场 Lv22  CD 30s
## 数值：prop(0) = lv(2) 投网魔法攻击力 257（固定伤害）   prop(1) = lv(0) 束缚几率 80%   prop(2) = lv(1) 束缚 Lv80
##       prop(3) = lv(4)×0.001 束缚 4.303 秒   prop(4) = lv(5) 束缚时附加伤害 13%（当前攻击力，未做）
## [static data] sd(0) = 1000：投网射程（估）
## ani：animation/throwweb（12 帧 1750ms：第 3~5 帧近身攻击框（甩出的网），第 6 帧 [SET FLAG] 1 = 网飞出）
## obj：po/throwweb（天罗地网：13 帧 800ms 带攻击框；atk throwweb）；效果 throwwebnormal + throwweblineardodge（身体）、throwwebshoot（发射）
## 行为：甩网，近身攻击框命中的敌人和飞出的网命中的敌人按几率束缚；每个目标只吃一次（网跳过已被近身命中的目标）。
## 估：网的飞行速度 = 射程 / 网动画时长。

const U := preload("res://dnf/fighter_streetfighter/sf_util.gd")


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["shot"] = false
	play("throwweb")
	set_attack("attackinfo/throwweb", 0.0, prop(0, 257.0))
	owner.fx_once({"ani": U.FX + "throwwebnormal.ani"})
	owner.fx_once({"ani": U.FX + "throwweblineardodge.ani"})   # 与 throwwebnormal 成对的发光层（同帧时长，叠加混合）


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 1 or i == 6) and not vars.get("shot", false):
		vars["shot"] = true
		owner.fx_once({"ani": U.FX + "throwwebshoot.ani"})
		var life := 800.0
		var p := spawn("po/throwweb", Vector3(60, 0, 0), {"pct": 0.0, "fixed": prop(0, 257.0),
			"vel": Vector3(sd(0, 1000.0) / life * 1000.0, 0, 0), "life_ms": life, "max_hits": 1})
		for id in owner.hit_targets:
			p.hit_count[id] = 1


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	try_status(target, prop(1, 80.0), "hold", prop(3, 4.303) * 1000.0, {"level": prop(2, 80.0)})


func on_ani_end() -> void:
	finish()
