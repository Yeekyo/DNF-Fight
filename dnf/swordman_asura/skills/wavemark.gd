extends DnfSkill
## 47 波动刻印  指令：↑↑ + Space    决斗场 Lv12  CD 10s  施放时间 200ms
## 数值：prop(0) = lv(0) 每个波动印增加智力 20   prop(1) = lv(1)×0.1 每个波动印增加施放速度 7.8%（估：按“数量越多幅度越大”理解为每印）
##       prop(2) = lv(2)×0.001 生成间隔 10 秒   prop(3) = sd(1)×0.001 波动印持续 30 秒   prop(4) = sd(2) 最多 5 个
## 效果动画：character/swordman/effect/animation/wavemark（cast 施放、add / addmark1~5 生成并显示数量、remove / removemark1~5 消耗）
## 行为：施放后进入刻印状态（本局有效），立即生成 1 个波动印，之后每 prop(2) 秒再生成 1 个，最多 prop(4) 个；每个印 prop(3) 秒后消失。
##       每个印增加智力（10 点 ≈ 1% 魔攻，估）和施放速度。鬼印珠（reflectguard.gd）把全部波动印转化为鬼印珠（consume()）。
##       再次施放只补 1 个印并重置生成计时。
## 估：智力换算 INT_TO_MAG、刻印状态无时限。

const U := preload("res://dnf/swordman_asura/asura_util.gd")
const INT_TO_MAG := 0.1      # 估：10 点智力 ≈ 1% 魔法攻击力

var marks: Array = []        # 每个印的剩余时间（ms）
var _on := false
var _gen_ms := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play(owner.motion("buff") if owner.motion("buff") != "" else "animation/summon2", "cast")
	owner.fx_once({"ani": U.FX + "wavemark/cast.ani"})
	_on = true
	_gen_ms = 0.0
	_add_mark()


func on_ani_end() -> void:
	finish()


## 每逻辑帧（DnfCharacter 对所有技能调用 tick_cooldown）：推进波动印寿命与生成计时。
func tick_cooldown(dt_ms: float) -> void:
	super.tick_cooldown(dt_ms)
	if not _on:
		return
	var before := marks.size()
	for k in marks.size():
		marks[k] -= dt_ms
	marks = marks.filter(func(m): return m > 0.0)
	if marks.size() != before:
		owner.fx_once({"ani": U.FX + "wavemark/remove.ani"})
		_apply()
	_gen_ms += dt_ms
	if _gen_ms >= prop(2, 10.0) * 1000.0:
		_gen_ms = 0.0
		_add_mark()


func _add_mark() -> void:
	if marks.size() >= int(prop(4, 5.0)):
		return
	marks.append(prop(3, 30.0) * 1000.0)
	owner.fx_once({"ani": U.FX + "wavemark/add.ani"})
	owner.fx_once({"ani": U.FX + "wavemark/addmark%d.ani" % clampi(marks.size(), 1, 5), "dy": 110.0})
	_apply()


func count() -> int:
	return marks.size()


## 鬼印珠：消耗全部波动印，返回数量。
func consume() -> int:
	var n := marks.size()
	if n > 0:
		owner.fx_once({"ani": U.FX + "wavemark/removemark%d.ani" % clampi(n, 1, 5), "dy": 110.0})
	marks.clear()
	_apply()
	return n


func _apply() -> void:
	var n := marks.size()
	if n == 0:
		owner.status.remove_buff("wavemark")
		return
	owner.status.add_buff("wavemark", 1.0e9, {"mag_atk_pct": prop(0, 20.0) * n * INT_TO_MAG,
		"cast_rate": 1.0 + prop(1, 7.8) * n / 100.0})
	owner.status.set_buff_stacks("wavemark", n)   # HUD 角标：波动印数
