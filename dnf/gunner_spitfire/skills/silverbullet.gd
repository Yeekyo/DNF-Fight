extends "res://dnf/gunner_ranger/skills/silverbullet.gd"
## 30 银弹（弹药专家）：沿用漫游枪手的银弹（数值、动作相同），装填时清掉爆炎弹 / 冰冻弹（估：同一时间只能装填一种弹药）。


func on_start() -> void:
	super.on_start()
	owner.load_ammo("silver", int(prop(0, 10.0)), {"pct": prop(1, 44.0)})
