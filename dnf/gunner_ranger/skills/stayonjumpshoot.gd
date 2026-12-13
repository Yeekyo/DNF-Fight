extends DnfSkill
## 33 空中射击 Air Shooting  指令：↑↑ + Space   决斗场 Lv10  CD 30s  施放时间 400ms
## 数值（level row [10000, 10, 4, 6, 3, 2, 7]）：
##   prop(0)=lv(0)×0.001=10  持续时间（秒）
##   prop(1)=lv(1)=10        跳射攻击力增加比率 %
##   prop(2)=lv(2)=4         左轮枪增加发射子弹数上限（prop(3..6) 是其它武器，未使用）
## 效果：mods.jump_shot_extra / jump_shot_pct，且跳射时重力更小（滞空更久，gunner_ranger.gd）。
## 动作：buff.ani。不造成伤害（冒烟 hits=0 正常）。


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.play_motion("buff", 0, "cast")
	if owner.world != null:   # 原版空中射击 buff 光效（以脚底为锚点）
		owner.world.play_fx(owner.FX + "stayonjumpshoot.ani", owner.pos, owner.facing)
	owner.set_buff(key, {"jump_shot_extra": int(prop(2, 4.0)), "jump_shot_pct": prop(1, 10.0)}, prop(0, 10.0) * 1000.0)
