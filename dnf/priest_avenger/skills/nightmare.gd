extends "res://dnf/priest_avenger/avenger_skill.gd"
## 122 恶魔唤醒（复仇者觉醒被动）  Lv1
## skl：增加恶魔能量以及在魔化状态下的攻击力。数值：prop(0)=lv0 恶魔能量增加值 +1；prop(1)=lv1 魔化状态下攻击力 +1%。
## 实现：能量增加值在职业脚本 add_devil() 里每次积攒时加上；魔化攻击力在 awakening.gd 变身时加到 damage_pct。
