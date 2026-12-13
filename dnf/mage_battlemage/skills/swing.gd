extends DnfSkill
## 13 碎霸  指令：←↓→ + Z  决斗场 Lv10，CD 10s，MP 123.39
## skl：“大幅度挥动武器，使大范围内的所有敌人受到伤害。”
## 数值：prop(0)=lv0=203%（物理攻击力）；prop(1)=sd0=100（“[碎霸]发动速度增加率”，其它技能的联动项，本作未用）。
## 动作：swing.ani（7 帧，第 3~4 帧攻击框）+ attackinfo/swing.atk。swingex.ani（18 帧）是强化版（来源技能本作没有，未用）；
##       变身贝亚娜期间的“天地碎霸”见 bellatrix_move.gd。


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("animation/swing")
	set_attack("attackinfo/swing", prop(0, 203.0))


func on_ani_end() -> void:
	finish()
