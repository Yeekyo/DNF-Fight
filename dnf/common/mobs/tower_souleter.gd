extends DnfMobBehavior
## 吞噬者（50507）：第 2 招 DisEnchant（驱散，射程 400）、第 3 招 DestroyGhost（灭魂，射程 800）原版由程序触发（use = 0），
## 这里按 [attack kind] 权重由 AI 主动使用、远程结算（暗属性魔法）；驱散会清掉目标的增益（dnf_status buffs，估）。

func setup(s: DnfSummon) -> void:
	enable(s, 2, {"kind": "ranged", "magic": true, "element": "dark", "pct": 60.0, "on_use": _disenchant})
	enable(s, 3, {"kind": "ranged", "magic": true, "element": "dark", "pct": 120.0})


func _disenchant(_s, _e, t) -> void:
	if t == null or not is_instance_valid(t) or t.get("status") == null:
		return
	for k in t.status.buffs.keys():
		if not String(k).begins_with("_") and not bool(t.status.buffs[k].get("debuff", false)):
			t.status.remove_buff(k)
