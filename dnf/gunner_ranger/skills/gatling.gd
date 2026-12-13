extends DnfSkill
## 12 M-137 格林机枪 M-137 Gatling  指令：↓→ + X（X 连按）   决斗场 Lv15  CD 5s
## 数值（level row [16, 200, 2000, 20]，static data [10, 700, 3, 30]）：
##   prop(0)=lv(3)=20   每发物理攻击力 %     prop(1)=lv(0)=16 固定伤害
##   prop(2)=lv(2)×0.001=2.0  发射时间上限（秒）
##   prop(3)=lv(1)×0.001=0.2  取出机枪所用时间（秒）
##   prop(4)=sd(0)×2=20  发射子弹数量上限
##   估：基础发数 = sd(0)=10，每按一次 X +1（到 prop(4) 为止）；射速 = prop(2)/prop(4) = 100ms/发
## 动作：按住 ↑ 释放时为对空：subweaponuprapid1/2，否则 subweaponfrontrapid1（取枪，播放速度调到 prop(3) 秒）
##       → subweaponfrontrapid2（循环，射击中）→ subweaponfrontonce2（收枪）
## 子弹：subweaponbulletgatlingfront.obj（[damage]，穿刺力 50 → 不穿透）/ 对空 subweaponbulletgatlingup.obj
##       （[hit lift up] 推 300 浮 300），速度 1100、射程 450（估）。

const SPEED := 1100.0     # 估
const RANGE := 450.0      # 估
const MUZZLE_FRONT := Vector3(50, 0, 55)  # 估
const MUZZLE_UP := Vector3(40, 0, 80)     # 估


func on_start() -> void:
	vars["up"] = owner.inp.is_held(DnfInput.Key.UP)
	vars["allowed"] = int(sd(0, 10.0))
	vars["fired"] = 0
	var a: DnfAni = play("subweapon%srapid1" % ("up" if vars["up"] else "front"))
	a.speed = a.total_ms() / maxf(50.0, prop(3, 0.2) * 1000.0)


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			vars["fire_start"] = t_ms
			vars["next_ms"] = t_ms
			owner.play_ani("animation/subweapon%srapid2" % ("up" if vars["up"] else "front"), "none")
		1:
			pass  # 循环动画不会结束
		_:
			finish()


func on_update(_dt: float) -> void:
	if phase != 1:
		return
	if owner.inp.pressed(DnfInput.Key.ATTACK):
		owner.inp.consume(DnfInput.Key.ATTACK)
		vars["allowed"] = mini(int(vars["allowed"]) + 1, int(sd(0, 10.0) * 2.0))
	var interval := prop(2, 2.0) * 1000.0 / maxf(1.0, sd(0, 10.0) * 2.0)
	if t_ms >= float(vars["next_ms"]) and int(vars["fired"]) < int(vars["allowed"]):
		vars["next_ms"] = float(vars["next_ms"]) + interval
		vars["fired"] = int(vars["fired"]) + 1
		if vars["up"]:
			owner.fire_bullet("po/subweaponbulletgatlingup", MUZZLE_UP, Vector3(1, 0, 1),
				{"pct": prop(0), "fixed": prop(1), "speed": SPEED, "range": RANGE, "source": key})
		else:
			owner.fire_bullet("po/subweaponbulletgatlingfront", MUZZLE_FRONT, Vector3(1, 0, 0),
				{"pct": prop(0), "fixed": prop(1), "speed": SPEED, "range": RANGE, "source": key})
	if int(vars["fired"]) >= int(vars["allowed"]) or t_ms - float(vars["fire_start"]) >= prop(2, 2.0) * 1000.0:
		phase = 2
		play("subweaponfrontonce2")
