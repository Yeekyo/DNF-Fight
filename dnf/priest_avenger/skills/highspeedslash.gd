extends "res://dnf/priest_avenger/avenger_skill.gd"
## 124 死亡切割  指令：↓→↑← + Space  决斗场 Lv30，CD 6s
## skl：将恶魔的气息注入到镰刀之中，并快速挥动镰刀给予敌人多段暗属性魔法伤害。
## 数值：prop(0)=lv1 连续攻击魔法攻击力 86%；lv0=5（估：连续攻击段数，说明里没有显示）。sd：[200, 200]。
## ani：highspeedslashready（410ms 起手）→ highspeedslashattack1~4（各 210ms，第 1 帧攻击框）依次循环 → highspeedslashlast（收尾，atk highspeedslashlast 击倒）。
## atk：highspeedslash（暗属性魔法，小推小浮）。
## 原通用实现把 lv0=5 当成攻击力 5%，木桩只打出 435；这里按 86% × 段数 + 收尾一击 86%（估）结算。

var _n := 0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_n = 0
	play("highspeedslashready")


func on_ani_end() -> void:
	var total := int(lv(0, 5.0))
	if phase == 0:
		phase = 1
		_next()
	elif phase == 1:
		if _n < total:
			_next()
		else:
			phase = 2
			play("highspeedslashlast")
			set_attack("highspeedslashlast", prop(0, 86.0))
	else:
		finish()


func _next() -> void:
	_n += 1
	play("highspeedslashattack%d" % ((_n - 1) % 4 + 1))
	set_attack("highspeedslash", prop(0, 86.0))
	move_forward(0.0)
