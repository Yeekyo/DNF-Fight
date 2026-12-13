extends DnfSkill
## 42 空中施放：杰克爆弹（被动，1 级）
## [static data] = [200, 130, 100, -35]（含义未标注，估：爆弹速度/后坐力横向/后坐力竖直/发射角度°）。
## 原版：跳跃中可以施放杰克爆弹，爆弹斜向下飞行，施放者因后坐力略微向后上浮，不能蓄气。
## 实现：本脚本只做标记；行为在 launchjol.gd（检测 owner.has_skill("launchjolonjump") 后把 JUMP 加入可用状态）。


func apply_passive() -> void:
	owner.mods["launchjol_on_jump"] = true
