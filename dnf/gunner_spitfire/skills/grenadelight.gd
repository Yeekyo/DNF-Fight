extends "res://dnf/gunner_spitfire/skills/grenade_base.gd"
## 57 G35L 感电手雷  指令：←→→ + Z  决斗场 Lv27，CD 7s，MP 338.55，施放 500ms
## 数值（level row [236, 318, 790, 78, 5000, 186]）：prop(0)=lv1 爆炸范围 318；prop(1)=lv0 光属性魔攻 236（固定）；
##   prop(2)=lv2×0.1 感电几率 79%；prop(3)=lv4×0.001 感电 5 秒；prop(4)=lv5 感电附加攻击力 186；prop(5)=lv3 感电 Lv78。
## obj：grenadelight.obj（飞行 grenadelight.ani，爆炸 grenadelightbombfloordodge / normal，[etc attack info] GrenadeLight.atk：
##   光属性魔法、[down]、浮空 300）。流程见 grenade_base.gd。


func setup() -> void:
	obj_rel = "po/grenadelight"
	bomb_ani = "po/animation/grenadelightbombfloordodge"
	bomb_normal = "po/animation/grenadelightbombfloornormal"
	bomb_atk = "po/attackinfo/grenadelight"


func on_bomb_hit(t) -> void:
	try_status(t, prop(2, 79.0), "lightning", prop(3, 5.0) * 1000.0, {"dmg": prop(4, 186.0)})
