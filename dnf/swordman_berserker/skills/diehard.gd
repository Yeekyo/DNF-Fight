extends DnfSkill
## 34 死亡抗拒  指令：↑↑ + Space    决斗场 Lv18  CD 20s  MP 182
## 数值：prop(0) = lv(1)×0.001 HP 恢复持续 5 秒   prop(1) = lv(0) HP 恢复量 1988   prop(2) = lv(2) 增加物防 5526
##       prop(3) = lv(3) 增加硬直 145   prop(4) = lv(4)×0.001 增加效果持续 20.263 秒   prop(5) = sd(0) 可发动的 HP 比率 25%
## 原版说明：缓慢恢复自身 HP 并增加物防和硬直，效果持续一定时间，但只能在自身 HP 极低时施放。
## 特效：character/swordman/effect/animation/pinchhpregen（濒死回血光，加色）
## 实现：HP ≤ prop(5)% 才能施放（extra_condition）；施放动作 summon2 第 9 帧生效：prop(1) 的 HP 在 prop(0) 秒内分 TICKS 次恢复，
##       物防 +prop(2) 持续 prop(4) 秒（复制 stats 修改，到时还原）。
## 未实现：硬直（内核没有对应数值）。  估：TICKS。smoke hits=0 正常（满血时 smoke 强制施放）。

const TICKS := 10
const FX := "character/swordman/effect/animation/pinchhpregen.ani"

var _def_on := false
var _cast_n := 0


func extra_condition() -> bool:
	return owner.hp <= owner.hp_max * prop(5, 25.0) / 100.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["done"] = false
	play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("done", false):
		vars["done"] = true
		_begin()


func _begin() -> void:
	owner.fx_once({"ani": FX})
	var me = self
	var step := prop(0, 5.0) * 1000.0 / TICKS
	var amount := prop(1, 1988.0) / TICKS
	_cast_n += 1
	for k in TICKS:
		owner.status.add_timer(step * (k + 1), func(): me._heal(amount), "diehard_heal_%d_%d" % [_cast_n, k])
	if not _def_on:
		_def_on = true
		owner.stats = owner.stats.duplicate()
		owner.stats["physical defense"] = float(owner.stats.get("physical defense", 0.0)) + prop(2, 5526.0)
		owner.status.add_timer(prop(4, 20.263) * 1000.0, func(): me._def_off(), "diehard_def")


func _heal(amount: float) -> void:
	if owner.state != DnfCharacter.State.DEAD:
		owner.hp = minf(owner.hp_max, owner.hp + amount)


func _def_off() -> void:
	if _def_on:
		_def_on = false
		owner.stats["physical defense"] = float(owner.stats.get("physical defense", 0.0)) - prop(2, 5526.0)


func on_ani_end() -> void:
	finish()
