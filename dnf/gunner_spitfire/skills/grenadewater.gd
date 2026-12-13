extends "res://dnf/gunner_spitfire/skills/grenade_base.gd"
## 58 G-18C 冰冻手雷  指令：↑→→ + Z  决斗场 Lv22，CD 8s，MP 352.17，施放 500ms
## 数值（level row [192, 320, 684, 74, 4606]）：prop(0)=lv1 爆炸范围 320px；prop(1)=lv0 魔法攻击力 192（固定，冰属性）；
##   prop(2)=lv2×0.1 冰冻几率 68.4%；prop(3)=lv4×0.001 冰冻 4.606 秒；prop(4)=lv3 冰冻 Lv74。
## obj：grenadewater.obj（飞行 grenadewater.ani，爆炸 grenadeicebombfloordodge / normal，[etc attack info] GrenadeWater.atk）。
##   流程见 grenade_base.gd。


func setup() -> void:
	obj_rel = "po/grenadewater"
	bomb_ani = "po/animation/grenadeicebombfloordodge"
	bomb_normal = "po/animation/grenadeicebombfloornormal"
	bomb_atk = "po/attackinfo/grenadewater"


func on_bomb_hit(t) -> void:
	try_status(t, prop(2, 68.4), "freeze", prop(3, 4.606) * 1000.0)
