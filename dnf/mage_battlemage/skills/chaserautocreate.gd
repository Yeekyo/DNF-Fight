extends DnfSkill
## 40 自动炫纹  指令：←→ + Space  决斗场 Lv4，CD 60s，MP 33.84，施放 800ms
## 数值（level row [30000, 40, 40, 80, 80, 10500]）：prop(0)=lv0×0.001 持续 30 秒；prop(1)=lv5×0.001 生成间隔 10.5 秒；
##   多生成一个炫纹的几率：prop(2)=lv2×0.1 普通攻击时 4%，prop(3)=lv3×0.1 直接攻击型技能时 8%，prop(4)=lv4×0.1 获得操作 / 技巧分数时 8%（本作无评分，未用）；
##   prop(5)=lv1×0.1 超大炫纹生成几率 4%。
## skl：“自动生成的炫纹与技能使用前最后生成的炫纹属性相同；若之前未生成过炫纹，则自动生成的炫纹无属性。”
## 实现：buff 动作施放后持续 prop(0)：每 prop(1) 生成一个炫纹（按 prop(5) 几率为超大）；期间 mods.chaser_auto 存在，
##       职业脚本在普攻 / 直接攻击命中时按 prop(2) / prop(3) 几率多生成一个。重复施放刷新持续时间。


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")


func on_ani_end() -> void:
	_begin()
	finish()


func _begin() -> void:
	var o = owner
	var dur := prop(0, 30.0) * 1000.0
	var iv := maxf(500.0, prop(1, 10.5) * 1000.0)
	o.status.add_buff("buff_chaser_auto", dur, {"chaser_auto": 1.0})
	var gen := int(o.mods.get("_chaser_auto_gen", 0)) + 1
	o.mods["_chaser_auto_gen"] = gen
	var until: float = o.now_ms() + dur
	_tick(o, iv, until, gen)


func _tick(o, iv: float, until: float, gen: int) -> void:
	o.status.add_timer(iv, func():
		if int(o.mods.get("_chaser_auto_gen", 0)) != gen or o.now_ms() > until + 1.0 or o.state == DnfCharacter.State.DEAD:
			return
		var big := 2 if o.world != null and o.world.roll(prop(5, 4.0)) else 0
		o.add_chaser(o.last_chaser_elem if o.last_chaser_elem != "" else "default", big)
		_tick(o, iv, until, gen))
