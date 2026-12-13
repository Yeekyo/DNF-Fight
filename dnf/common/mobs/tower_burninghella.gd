extends "res://dnf/common/mobs/family_bite.gd"
## 燃烧者赫拉（50501）：咬住族；每口按 [int data] 2 的几率（10%，估）灼伤 3 秒。

func setup(s: DnfSummon) -> void:
	super.setup(s)
	for m in s.modules["hold"]:
		if int(m["attack_index"][0]) == BITE_IDX:
			m["on_tick"] = [1]


func on_hold_tick(s: DnfSummon, t) -> void:
	if s.world.roll(int_data(s, 2, 10.0)):
		t.apply_status("burn", 3000.0, {"lv": 50}, s)
