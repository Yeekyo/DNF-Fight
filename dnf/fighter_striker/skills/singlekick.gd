extends DnfSkill
## 46 前踢  指令：↑(按住) + Z  决斗场 Lv15，CD 3s
## 数值：prop(0)=lv(2) 物理攻击力%（158%）  prop(1)=lv(3) 固定值（+45）  prop(2)=lv(0)×0.25 击飞力比率%（124.25%）
## [static data] [600, -10000, 1200, -10000]：推测 sd(0)=600 为基础水平击飞速度、sd(2)=1200 为另一档（如霸体/重量相关），
## -10000 疑似“不限”标记（估）。atk 文件本身没有推力/浮空力，全部由程序给。
## ani：animation/singlekick（攻击框第 2~3 帧）  atk：attackinfo/singlekick（击倒，lift_up 方向）
## 估：push = sd(0)/2 × 比率，lift = 100 × 比率（决斗场里前踢把人踢得很远、但不高）。


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("singlekick")
	var a := set_attack("singlekick", prop(0, 158.0), prop(1, 45.0))
	var r := prop(2, 124.25) / 100.0
	a.push_aside = sd(0, 600.0) * 0.5 * r
	a.lift_up = 100.0 * r
