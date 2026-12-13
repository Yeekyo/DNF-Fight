extends "res://dnf/common/mobs/family_lightning.gd"
## 雷鸣之玩具士兵（50504）：第 2 招 Casting 改为目标处连续落雷（与落雷凯诺同一套参数）。

func setup(s: DnfSummon) -> void:
	lightning(s, 2, 320.0)
