extends DnfSkill
## 6 下段踢  指令：↓(按住) + Z  决斗场 Lv33，CD 2s
## 数值：prop(0)=lv(1) 物理攻击力%（253%）  prop(1)=lv(2) 固定值（+32）  prop(2)=lv(0) 发动速度增加率%（33%）
## [static data] sd(0)=500：推测为强制硬直时间 ms（说明“使被击中的敌人出现较长时间的僵直”，估）。
## ani：animation/damagelowkick（攻击框第 2~3 帧）  atk：attackinfo/damagelowkick（站立硬直，down 方向）
## 可以攻击倒地的敌人（内核 can_hit_down 默认 true）。


func on_start() -> void:
	play("damagelowkick")
	owner.ani.speed *= 1.0 + prop(2, 33.0) / 100.0
	var a := set_attack("damagelowkick", prop(0, 253.0), prop(1, 32.0))
	a.force_hit_stun_ms = sd(0, 500.0)
	a.can_hit_down = true
