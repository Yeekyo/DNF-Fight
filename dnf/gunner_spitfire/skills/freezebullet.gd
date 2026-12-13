extends DnfSkill
## 2 冰冻弹  指令：↑→ + Space  决斗场 Lv25，CD 12s，MP 273.91，施放 400ms
## skl：“使一定数量子弹的属性变成冰属性，且命中敌人时附加冰属性攻击并有一定几率使敌人进入冰冻状态。”
## 数值（level row [10, 71, 113, 75, 2263, 18]）：prop(0)=lv0 装弹数 10；prop(1)=lv3 附加魔法攻击力 75%；
##   prop(2)=lv2×0.1 冰冻几率 11.3%；prop(3)=lv4×0.001 冰冻 2.263 秒；prop(4)=lv1 冰冻 Lv71；prop(5)=lv5 对人形 / 野兽附加（未用）。
## 实现：buff 动作施放；装填后普攻 / 跳射子弹命中时追加一次冰属性魔法（[none] 反应）并按几率冰冻。装填会清掉其它弹药（估）。


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	owner.load_ammo("freeze", int(prop(0, 10.0)), {"pct": prop(1, 75.0), "chance": prop(2, 11.3),
		"ms": prop(3, 2.263) * 1000.0})


func on_ani_end() -> void:
	finish()
