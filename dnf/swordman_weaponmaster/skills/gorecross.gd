extends DnfSkill
## 64 十字斩  指令：←→ + Z    决斗场 Lv25  CD 3s
## 数值：prop(0) = lv(0) 斩击物理攻击力 141%（两刀各一次）
##       prop(1)+prop(2) = lv(1)%+lv(7) 血之十字 175% + 27
##       prop(3) = lv(2)×0.1 出血几率 43.1%、prop(4) 出血 Lv、prop(5) 持续 2s、prop(6) 出血攻击力 148（血之十字命中时按几率出血）
##       “击退追击”（lv(10)/lv(11)）只属于狂战士/狱血魔神，剑魂没有。
## ani：gorecross（29 帧：第 2~5 帧第一刀，第 7 帧 [SET FLAG] 1 第二刀，第 15 帧 [SET FLAG] 2 召唤血之十字）
## atk：gorecross1（第一刀）、gorecross2（第二刀，挑起）
## obj：po/gorecross（血之十字：po/animation/gorecross1 第 1~2 帧攻击框）
## 估：血之十字出现位置 CROSS_OFFSET（原版在前方十字交叉处）。

const CROSS_OFFSET := Vector3(90, 0, 55)  # 估


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("gorecross")
	set_attack("gorecross1", prop(0, 141.0))


func on_frame(_i: int, f: Dictionary) -> void:
	match int(f.get("flag", -1)):
		1:
			set_attack("gorecross2", prop(0, 141.0))
		2:
			owner.cur_atk = null
			spawn("po/gorecross", CROSS_OFFSET, {"pct": prop(1, 175.0), "fixed": prop(2, 27.0),
				"on_hit": func(_o, t, _d): try_status(t, prop(3, 43.1), "bleeding", prop(5, 2.0) * 1000.0, {"dmg": prop(6, 148.0)})})
