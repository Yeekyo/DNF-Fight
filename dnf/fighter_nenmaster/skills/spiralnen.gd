extends DnfSkill
## 40 念气环绕  指令：←↓→ + Space  决斗场 Lv20，CD 5s，MP 151.88，施放 400ms
## 数值：prop(0)=lv1×0.001 持续 21.241 秒  prop(1)=lv2 攻击次数上限 16 次  prop(2)=lv0 魔法攻击力 27%
##   prop(3)=lv3 每个念气珠增加物防 3292  （prop(4..6) 对雷霆背摔 / 螺旋念气场 / 龙虎啸的加成，本作这三招没有念气珠联动，未用）
##   [static data] [900, 500, 2]：sd2=2 推测念气珠数量（估），sd0/sd1 推测环绕半径相关（未用）。
## 原版：身边生成环绕旋转的念气珠（passiveobject/character/fighter/spiralnen.obj：2 帧循环，攻击框 30×30×30，
##   光属性魔法、reaction none），碰到敌人造成伤害；每颗珠子提高物防。
## 实现：buff motion 施放后生成 sd2 颗珠子，绕自身公转（半径 ORBIT_R、纵深压扁 ORBIT_DEPTH、高度 ORBIT_Z、周期 ORBIT_MS），
##   同一目标每 HIT_MS 命中一次，所有珠子合计命中 prop(1) 次或持续时间到后消失；存在期间物防 + prop(3)×珠子数。
## 估：ORBIT_*、HIT_MS、珠子数。

const ORBIT_R := 60.0
const ORBIT_DEPTH := 0.35
const ORBIT_Z := 45.0
const ORBIT_MS := 900.0
const HIT_MS := 400.0
const KEY := "nen_spiralnen"


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")


func on_ani_end() -> void:
	_summon()
	finish()


func _summon() -> void:
	var o = owner
	# 重复施放：清掉旧珠子和旧物防加成（同 key 计时器替换时执行旧回调）
	var life := prop(0, 21.241) * 1000.0
	var n := maxi(1, int(sd(2, 2.0)))
	var defv := prop(3, 3292.0) * n
	var st := {"left": int(prop(1, 16.0)), "balls": [], "defv": defv}
	o.add_timer(life, func(): _clear(o, st), KEY)
	o.add_stat("physical defense", defv)
	for i in n:
		var phase0 := TAU * i / n
		var p := spawn("spiralnen", Vector3(0, 0, ORBIT_Z), {"pct": prop(2, 27.0), "hit_interval_ms": HIT_MS,
			"life_ms": life,
			"on_update": func(obj, _dt):
				var a: float = phase0 + TAU * obj.t_ms / ORBIT_MS
				obj.pos = o.pos + Vector3(cos(a) * ORBIT_R, sin(a) * ORBIT_R * ORBIT_DEPTH, ORBIT_Z),
			"on_hit": func(_obj, _t, _d):
				st["left"] -= 1
				if st["left"] <= 0:
					_clear(o, st)})
		st["balls"].append(p)


## 珠子消失 + 撤物防（计时器到期、次数用完、重复施放时各调一次，只撤一次）。
static func _clear(o, st: Dictionary) -> void:
	for b in st["balls"]:
		if is_instance_valid(b) and not b.dead:
			b.kill()
	st["balls"] = []
	if not st.get("def_done", false):
		st["def_done"] = true
		o.add_stat("physical defense", -float(st["defv"]))
