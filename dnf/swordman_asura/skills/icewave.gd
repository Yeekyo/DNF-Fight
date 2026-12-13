extends "res://dnf/swordman_asura/wave_cast.gd"
## 21 冰刃 · 波动剑  指令：→↓→ + Z    决斗场 Lv27  CD 10s  施放时间 300ms
## 数值：prop(0) = lv(3) 魔法攻击力 81（每根冰柱，固定伤害）   prop(1) = lv(1) 小冰柱数量 14
##       prop(2) = lv(4)×0.1 冰冻几率 29.2%   prop(3) = lv(6)×0.001 冰冻 2.688 秒   prop(4) = lv(5) 冰冻 Lv83
## [static data] 决斗场 [100, 400]：冰柱起点 / 终点距离（估）
## obj：po/icewave1~6（冰柱 4 帧 280ms，第 0~1 帧攻击框 18×41；atk icewave 水属性 小浮空）
## 行为：挥剑砸地后，小冰柱从身前 sd(0) 起沿地面依次冒出到 sd(1)，每根相隔 STEP_MS；命中按几率冰冻。
##       同一目标被同一根冰柱只打一次（相邻冰柱可连续命中）。波动眼开启时变异为“波动眼 · 闪枪”。
## 估：STEP_MS、冰柱的纵深随机抖动 JITTER_Y。

const STEP_MS := 35.0
const JITTER_Y := 6.0
const KINDS := ["po/icewave1", "po/icewave2", "po/icewave3", "po/icewave4", "po/icewave5", "po/icewave6"]


func _eye_kind() -> String:
	return "spear"


func _release() -> void:
	var n := maxi(1, int(prop(1, 14.0)))
	var x0 := sd(0, 100.0)
	var x1 := sd(1, 400.0)
	var origin: Vector3 = owner.pos
	var face: int = owner.facing
	for k in n:
		var x := x0 + (x1 - x0) * (float(k) / maxf(1.0, float(n - 1)))
		var at := Vector3(origin.x + x * face, origin.y + rng().randf_range(-JITTER_Y, JITTER_Y), 0)
		owner.status.add_timer(STEP_MS * k, _pillar.bind(at, KINDS[k % KINDS.size()]))


func _pillar(at: Vector3, rel: String) -> void:
	if owner == null or owner.world == null:
		return
	var me = self
	U.spawn_at(self, rel, at, {"pct": 0.0, "fixed": prop(0, 81.0), "max_hits": 1,
		"on_hit": func(_o, t, _d): me.try_status(t, me.prop(2, 29.2), "freeze", me.prop(3, 2.688) * 1000.0, {"level": me.prop(4, 83.0)})})
