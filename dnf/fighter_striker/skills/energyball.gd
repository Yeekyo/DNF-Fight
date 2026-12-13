extends DnfSkill
## 12 念气波  指令：↓→ + Z  决斗场 Lv1，CD 1s，施放时间 250ms
## 数值：prop(0)=lv(4) 大小比率%（100）  prop(1)=lv(0)×0.4 射程 px（240）
##       prop(2)=lv(1) 魔法攻击力%（68%）  prop(3)=lv(7) 固定值（+3）
##       prop(4)=lv(2)×0.1 感电几率%  prop(5)=lv(5)×0.001 感电持续（3 秒）  prop(6)=lv(6) 感电攻击力  prop(7)=lv(3) 感电 Lv
## ani：skl 没有专用动作，用 chr 的 throw_2-2 motion（animation/shoot：80/80/80/460ms），第 3 帧（240ms ≈ 施放时间 250ms）发射。
## obj：po/energyball（循环动画带攻击框，命中即消失）  atk：po/attackinfo/energyball（魔法、光属性，[pvp] 推 200 / 浮空 200）。
## 估：飞行速度 SPEED；存活时间 = 射程 / 速度。命中按几率感电（每次受击追加 prop(6) 伤害，持续 prop(5) 秒）。

const SPEED := 480.0  # 估：px/s


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("shoot", "cast")


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 3:
		var life := prop(1, 240.0) / SPEED * 1000.0
		spawn("energyball", Vector3(40, 0, 50), {"vel": Vector3(SPEED, 0, 0), "life_ms": life,
			"pierce": false, "pct": prop(2, 68.0), "fixed": prop(3, 3.0),
			"on_hit": func(_o, t, _d): try_status(t, prop(4), "lightning", prop(5, 3.0) * 1000.0, {"dmg": prop(6)})})
