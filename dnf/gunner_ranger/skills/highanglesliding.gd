extends DnfSkill
## 37 浮空铲 High Angle Sliding  指令：↓↓ + Space   Lv10  CD 25s（[pvp]）  施放时间 300ms
## 数值（level row [50000, 516]，[pvp] 段没有 level info → 用通用段）：
##   prop(0)=lv(0)×0.001=50  持续时间（秒）
##   prop(1)=lv(1)×0.2857=147.4  浮空力比率 %
## 效果：mods.sliding_lift_pct —— 持续期间滑铲（前冲攻击）命中的敌人被挑起（gunner_ranger.gd start_dash_attack）。
## 动作：buff.ani。不造成伤害（冒烟 hits=0 正常）。


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.play_motion("buff", 0, "cast")
	owner.set_buff(key, {"sliding_lift_pct": prop(1, 147.0)}, prop(0, 50.0) * 1000.0)
