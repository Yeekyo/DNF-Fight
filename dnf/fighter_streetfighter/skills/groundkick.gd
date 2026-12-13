extends DnfSkill
## 106 裂地飞沙  （无指令，快捷栏释放）    决斗场 Lv22  CD 20s
## 数值：prop(0) = lv(0) 物理独立攻击力 750（固定伤害）   prop(1) = lv(1)×0.1 失明几率 93%   prop(2) = lv(2) 失明 Lv82
##       prop(3) = lv(3)×0.001 失明 5 秒   prop(4) = lv(4)×0.1 晕眩几率 93%   prop(5) = lv(5) 晕眩 Lv82
##       prop(6) = lv(6)×0.001 晕眩 3.235 秒   prop(7) = sd(3)×0.1 对无法抓取的敌人附加伤害 30%（未做：内核在命中前没有按目标改伤害的钩子）
## ani：animation/groundkickcharge（2 帧 280ms 蓄气）→ animation/groundkickkick（5 帧，第 0~1 帧攻击框 前方 10~124px）
## atk：attackinfo/groundkick；效果 groundkick/charge_normal、kick_normal、floor、stone_0~3
## 行为：蓄气后对准地面一踢，激起沙石打前方敌人：命中按几率失明、晕眩。

const U := preload("res://dnf/fighter_streetfighter/sf_util.gd")


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	play("groundkickcharge", "cast")
	owner.fx_once({"ani": U.FX + "groundkick/charge_normal.ani"})


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("groundkickkick")
		set_attack("attackinfo/groundkick", 0.0, prop(0, 750.0))
		owner.fx_once({"ani": U.FX + "groundkick/kick_normal.ani"})
		owner.fx_once({"ani": U.FX + "groundkick/floor.ani", "ground": true})
		for k in 4:
			owner.fx_once({"ani": U.FX + "groundkick/stone_%d.ani" % k})
		return
	finish()


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	try_status(target, prop(1, 93.0), "blind", prop(3, 5.0) * 1000.0, {"level": prop(2, 82.0)})
	try_status(target, prop(4, 93.0), "stun", prop(6, 3.235) * 1000.0, {"level": prop(5, 82.0)})
