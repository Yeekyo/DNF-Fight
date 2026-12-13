extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 1 空斩打  指令：Z   决斗场 Lv10，CD 2s，MP 12
## 数值：prop(0)=lv(1)×0.2857 浮空力比率 147%；prop(1)=lv(0) 物理攻击力 158%；prop(2)=lv(2) 固定 +40。
## ani：animation/antiairupper（9 帧 780ms，第 2~5 帧攻击框）；atk attackinfo/antiairupper（击倒，方向上挑）。
## obj：po/antiairupperquake（贴地冲击，6 帧前 4 帧攻击框）、po/antiairupperblade（向上的刃气，前 3 帧攻击框），
##      第 2 帧（出手）生成。原版三者伤害数值共用一套，这里让两个物件共用命中记录（同一目标最多再吃 1 次），估。
## 估：上挑浮空基准 LIFT、物件前移。

const LIFT := 220.0      # 估：浮空力比率 100% 时的上挑力
const OBJ_DX := 45.0     # 估


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("antiairupper")
	var a := set_attack("antiairupper", prop(1, 158.0), prop(2, 40.0))
	a.lift_up = LIFT * prop(0, 147.0) / 100.0


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 2:
		var q := spawn("po/antiairupperquake", Vector3(OBJ_DX, 0, 0), {"pct": prop(1, 158.0), "fixed": prop(2, 40.0)})
		var b := spawn("po/antiairupperblade", Vector3(OBJ_DX, 0, 0), {"pct": prop(1, 158.0), "fixed": prop(2, 40.0)})
		if b.info != null:
			b.info.lift_up = LIFT * prop(0, 147.0) / 100.0
		share_hits([q, b], 1)
