extends "res://dnf/mage_witch/witch_skill.gd"
## 101 熔岩药瓶  ↓↓ + Z   决斗场 Lv20，CD 30s，读条 600ms（杰克爆弹系列）
## 原版：在前方生成熔岩地带，给予敌人无属性魔法伤害，并降低移动速度、跳跃力和火属性抗性；失败 / 大成功效果不同。
## 数值（level property）：持续 lv(0)ms（6 秒）；熔岩地带 lv(1)（72，固定）每 sd(7)ms（1 秒）；失败时爆炸 lv(2)（395，固定）；
##   灼伤几率 lv(4)×0.1%、Lv lv(5)、持续 lv(6)ms、灼伤攻击力 lv(7)；移速 −lv(11)×0.1%、跳跃力 −lv(12)×0.1%、火抗 −lv(13)；
##   失败 / 成功 / 大成功率 sd(0~2)×0.1%（30 / 52.5 / 17.5）。
## obj：po/lavapotionthrow（抛出的药瓶，lava_potion_throw_n_down，叠加 _d_up）→ 落地
##   成功 / 大成功：po/lavapotion（start_n_down → loop_n_down 循环带攻击框 → end_n_down，各段叠加 *_d_up 发光层）；
##   失败：po/lavapotionfireexplosion（火焰爆炸，带 .ptl 粒子）。结果光效 effect/lavapotion/<fail|success|great>_n。
## 实现：地带内的敌人每 sd(7)ms 受一次伤害，命中时按几率灼伤，移速 / 跳跃力 / 火抗降低（离开地带 1 秒后恢复，估）。
## 估：抛出距离（落点 sd(0) 无关，取 220）、药瓶飞行时间、大成功时地带放大 1.3 倍（原版大成功另有 great_n+ 光效，范围数值未给出）。

const THROW_DX := 220.0   # 估
const FLY_MS := 300.0     # 估
const LAVA := "passiveobject/character/mage/animation/lavapotion/"


func setup() -> void:
	cast_motion = "throw_1"
	release_frame = 1
	element = "fire"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var res := roll_result()
	var bottle := spawn("po/lavapotionthrow", Vector3(30, 0, 70), {"vel": Vector3((THROW_DX - 30.0) / FLY_MS * 1000.0, 0, 0),
		"life_ms": FLY_MS})
	bottle.info = null
	bottle.set_buff_fx("glow", {"loop": [{"ani": LAVA + "lava_potion_throw_d_up.ani"}]})
	bottle.on_update_cb = func(o, _dt) -> void:
		o.pos.z = maxf(0.0, 70.0 * (1.0 - o.t_ms / FLY_MS) + 60.0 * sin(PI * o.t_ms / FLY_MS))
	bottle.on_end_cb = func(o) -> void: _land(Vector3(o.pos.x, o.pos.y, 0.0), res)


func _land(at: Vector3, res: String) -> void:
	owner.world.play_fx(FX + "lavapotion/%s_n.ani" % res, at, owner.facing)
	owner.world.play_fx(FX + "lavapotion/%s_d.ani" % res, at, owner.facing)   # 同帧同位置的加色发光层
	if res == FAIL:
		var e := spawn("po/lavapotionfireexplosion", Vector3.ZERO, {"pct": 0.0, "fixed": lv(2, 395.0), "max_hits": 1})
		e.pos = at
		return
	if res == GREAT:
		owner.world.play_fx(FX + "lavapotion/great_n+.ani", at, owner.facing)
	var dur := lv(0, 6000.0)
	var lava := spawn("po/lavapotion", Vector3.ZERO, {"pct": 0.0, "fixed": lv(1, 72.0), "life_ms": dur,
		"hit_interval_ms": maxf(200.0, sd(7, 1000.0)), "motion": "po/animation/lavapotion/start_n_down"})
	lava.pos = at
	if res == GREAT:
		lava.scale_boxes(1.3)
	var info_src := lava.info
	lava.info = null   # 开场动画（start）没有攻击框；进入循环段再挂上攻击信息
	lava.set_buff_fx("lava", {"loop": [{"ani": LAVA + "start_d_up.ani"}]})
	lava.on_update_cb = func(o, _dt) -> void:
		var stage := int(o.vars.get("stage", 0))
		if stage == 0 and o.ani.finished:
			o.vars["stage"] = 1
			o.set_motion("po/animation/lavapotion/loop_n_down")
			o.info = info_src
			o.set_buff_fx("lava", {"loop": [{"ani": LAVA + "loop_d_up.ani"}]})
		elif stage == 1 and o.t_ms >= dur - 880.0:
			o.vars["stage"] = 2
			o.set_motion("po/animation/lavapotion/end_n_down")
			o.info = null
			o.set_buff_fx("lava", {"loop": [{"ani": LAVA + "end_d_up.ani"}]})
	lava.on_hit_cb = func(_o, t, d) -> void:
		if d <= 0:
			return
		try_status(t, lv(4, 731.0) * 0.1, "burn", lv(6, 2000.0), {"level": lv(5, 69.0), "dmg": lv(7, 27.0)})
		t.status.add_buff("debuff_lavapotion", 2000.0, {"move_rate": 1.0 - lv(11, 231.0) * 0.001,
			"jump_power_pct": -lv(12, 92.0) * 0.1}, true)
		stat_debuff(t, "fire resistance", -lv(13, 20.0), 2000.0, "lavapotion")
