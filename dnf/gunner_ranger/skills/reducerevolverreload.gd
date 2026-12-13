extends DnfSkill
## 23 快速填装 Revolver Loading（被动）  Lv1
## 数值：没有 [level property]，level row [20] —— 估：换弹速度 +20%。
## 效果：mods.revolver_reload_pct → gunner_ranger.gd 的 _start_reload()（reload.ani 播放速度 ×1.2）。


func apply_passive() -> void:
	owner.mods["revolver_reload_pct"] = lv(0, 20.0)
