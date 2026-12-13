extends DnfMobBehavior
## 鼠头人西乌（50506）：第 3 招 PoisonSpit（射程 500）原版吐出毒液飞行物（程序生成），动作攻击框只在嘴边，
## 这里改成远程结算（出手帧命中射程内目标，攻击信息 MouseHeadPoisonAttack）+ 中毒（几率 / 时长 / 等级为估值）。

func setup(s: DnfSummon) -> void:
	enable(s, 3, {"kind": "ranged", "range_x": 360.0, "hit_frame": 2,
		"status": {"kind": "poison", "pct": 60.0, "ms": 5000.0, "params": {"lv": 50}}})
