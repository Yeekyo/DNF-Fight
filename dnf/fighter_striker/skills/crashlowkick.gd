extends DnfSkill
## 4 碎骨  指令：→↓ + Z  决斗场 Lv28，CD 7s
## 数值（skl [level property]）：
##   prop(0)=lv(0)   增加下段踢速度%（28%）→ 动作播放速度 ×1.28
##   prop(1)=lv(1)   攻击力%（418%，说明写“武器物攻”，按物理百分比处理）
##   prop(2)=lv(2)×0.1 缓速几率%（67.6%）    prop(3)=lv(4)×0.001 缓速持续时间（5 秒）
##   prop(4)=lv(5)×0.1 减少移动速度%（19.3%） prop(5)=lv(6)×0.1 减少攻击速度%（5.8%）   prop(6)=lv(3) 缓速 Lv
## ani：animation/crashlowkick（攻击框第 2~3 帧）  atk：attackinfo/crashlowkick（站立硬直，down 方向）
## 缓速：内核异常状态 slow（移速、攻速按百分比降低）。


func on_start() -> void:
	play("crashlowkick")
	owner.ani.speed *= 1.0 + prop(0, 28.0) / 100.0
	set_attack("crashlowkick", prop(1, 418.0))


func on_hit(target, _info, _dmg) -> void:
	try_status(target, prop(2, 67.6), "slow", prop(3, 5.0) * 1000.0, {"move": prop(4, 19.3), "attack": prop(5, 5.8)})
