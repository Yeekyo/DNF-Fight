extends DnfSkill
## 7 瞬踢 Mach Kick  指令：↓→ + Z   决斗场 Lv33  CD 5s
## 数值（level row [186, 33, 128, 80, 2655, 123, 217]）：
##   prop(0)=lv(6)=217  物理攻击力 %       prop(1)=lv(0)=186 固定伤害
##   prop(2)=lv(1)=33   发动速度增加率 %（播放速度 ×1.33）
##   prop(3)=lv(5)×1.1111=136.7  击退时间比率 %（作用于强制硬直时间）
##   prop(4)=lv(2)×0.1=12.8  眩晕几率 %    prop(5)=lv(4)×0.001=2.655 眩晕持续秒    prop(6)=lv(3)=80 眩晕 Lv
## 动作：fastknee.ani（565ms，第 1~2 帧攻击框）；攻击：fastknee.atk（[damage] 推 50 浮 50，[knuck back]）
## 原版瞬踢是把目标水平踢退（不浮空），这里把方向改为水平、浮空力清零。
## 估：KNOCK_PUSH（击退推力）、BASE_STUN_MS（硬直基准）；眩晕用延长硬直模拟（内核没有异常状态）。

const KNOCK_PUSH := 260.0     # 估
const BASE_STUN_MS := 400.0   # 估


func on_start() -> void:
	var a: DnfAni = play("fastknee")
	a.speed *= 1.0 + prop(2) / 100.0
	var info := set_attack("fastknee", prop(0), prop(1))
	info.direction = "horizon"
	info.lift_up = 0.0
	info.push_aside = KNOCK_PUSH
	info.force_hit_stun_ms = BASE_STUN_MS * prop(3, 100.0) / 100.0


func on_hit(t, _info: DnfAttackInfo, _dmg: int) -> void:
	try_status(t, prop(4), "stun", prop(5) * 1000.0)
