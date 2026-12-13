extends DnfSkill
## 75 毒影针  指令：→→ + Z    决斗场 Lv25  CD 7s
## 数值：prop(0) = lv(0) 物理攻击力 209（固定伤害）   prop(1) = lv(1)×0.001 减少硬直持续 4.483 秒   prop(2) = lv(2)×0.1 出血几率 100%
##       prop(3) = lv(5) 出血 Lv70   prop(4) = lv(4) 出血伤害 209（每秒）   prop(5) = lv(3)×0.001 出血 3 秒   prop(6) = sd(0) 减少硬直 −250
## ani：animation/hiddensting（7 帧 490ms，第 3~4 帧攻击框 前方 8~130px：针由身体动作直接判定；女格斗没有针的投射物）
## atk：attackinfo/hiddensting；效果 hiddenstingpin（出手）、hiddenstingdrop（命中处）
## 行为：发射毒影针，命中按几率出血。
## 未做：“减少硬直”（目标受击硬直缩短 prop(1) 秒）——内核没有按目标的硬直倍率。

const U := preload("res://dnf/fighter_streetfighter/sf_util.gd")


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("hiddensting")
	set_attack("attackinfo/hiddensting", 0.0, prop(0, 209.0))
	owner.fx_once({"ani": U.FX + "hiddenstingpin.ani"})


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	owner.world.play_fx(U.FX + "hiddenstingdrop.ani", Vector3(target.pos.x, target.pos.y, 0), owner.facing, {})
	try_status(target, prop(2, 100.0), "bleeding", prop(5, 3.0) * 1000.0, {"dmg": prop(4, 209.0), "level": prop(3, 70.0)})


func on_ani_end() -> void:
	finish()
