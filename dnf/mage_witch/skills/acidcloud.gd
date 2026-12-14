extends "res://dnf/mage_witch/witch_skill.gd"
## 99 盐酸云雾  ↑↑ + Z   决斗场 Lv10，CD 30s，读条 600ms（冰霜雪人系列）
## 原版：在空中生成会降酸雨的乌云，酸雨给予敌人冰属性魔法伤害，并减少物攻、物防和冰属性抗性；失败 / 大成功效果不同。
## 数值（level property，伤害为固定值）：持续 lv(0)ms（8 秒）；大成功时闪电 lv(1)（37）；酸雨 失败 lv(2) / 成功 lv(3) / 大成功 lv(4)
##   （28 / 31 / 34），间隔 sd(13)ms（0.65 秒）；减益持续 lv(5)ms（10 秒）：物攻 −lv(6)、物防 −lv(7)、冰抗 −lv(8)；
##   失败 / 成功 / 大成功率 sd(0~2)×0.1%（30 / 52.5 / 17.5）。
## obj：po/acidcloud（start_cloud → cloud 循环，攻击框从云底到地面 480 高）；大成功闪电 po/acidcloudthunder（thunder）。
##   结果光效 effect/acidcloud/<fail|success|great>_n。
## 实现：乌云生成在前方 CLOUD_DX、高 CLOUD_Z；循环段每 sd(13)ms 对云下的敌人结算一次（acidcloud.atk 冰属性、无硬直），
##   命中时挂减益（刷新不叠加）；大成功时每 THUNDER_MS 对云下随机一名敌人落雷。
## 估：云的位置、物攻减少按“攻击力 −lv(6)×0.1%”换算（10 点力量 ≈ 1%）、落雷间隔。

const CLOUD_DX := 200.0   # 估
const CLOUD_Z := 220.0    # 估：云的高度（cloud.ani 攻击框 z = −437、高 480，放在 220 高处时判定仍覆盖地面到云底；437 会出屏幕上沿）
const THUNDER_MS := 1300.0 # 估（sd(12)=1300 推测为落雷间隔）
const CLOUD := "passiveobject/character/mage/animation/acidcloud/"


func setup() -> void:
	cast_motion = "throw_2"
	release_frame = 1
	element = "water"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var res := roll_result()
	var dur := lv(0, 8000.0)
	var c := spawn("po/acidcloud", Vector3(CLOUD_DX, 0, CLOUD_Z), {"pct": 0.0, "fixed": pick(res, lv(2, 28.0), lv(3, 31.0), lv(4, 34.0)),
		"life_ms": dur, "hit_interval_ms": maxf(200.0, sd(13, 650.0))})
	owner.world.play_fx(FX + "acidcloud/%s_n.ani" % res, c.pos, owner.facing)
	owner.world.play_fx(FX + "acidcloud/%s_d.ani" % res, c.pos, owner.facing)   # 同帧同位置的加色发光层
	var info_src := c.info
	c.info = null
	c.vars["thunder_acc"] = 0.0
	var me = self
	c.on_update_cb = func(o, dt) -> void:
		if not o.vars.get("raining", false) and o.ani.finished:
			o.vars["raining"] = true
			o.set_motion("po/animation/acidcloud/cloud")
			o.info = info_src
		if res == GREAT and o.vars.get("raining", false):
			o.vars["thunder_acc"] = float(o.vars["thunder_acc"]) + dt
			if float(o.vars["thunder_acc"]) >= sd(12, THUNDER_MS):
				o.vars["thunder_acc"] = 0.0
				me._thunder(o)
	c.on_hit_cb = func(_o, t, d) -> void:
		if d > 0:
			me._debuff(t)


func _thunder(cloud: DnfPassiveObject) -> void:
	var list := enemies_in(Vector3(cloud.pos.x, cloud.pos.y, 0), 175.0, 60.0)
	if list.is_empty():
		return
	var t = list[rng().randi() % list.size()]
	var th := spawn("po/acidcloudthunder", Vector3.ZERO, {"pct": 0.0, "fixed": lv(1, 37.0), "max_hits": 1})
	th.pos = Vector3(t.pos.x, t.pos.y, 0.0)


func _debuff(t) -> void:
	var ms := lv(5, 10000.0)
	t.status.add_buff("debuff_acidcloud", ms, {"phys_atk_pct": -lv(6, 22.0) * 0.1}, true)
	stat_debuff(t, "physical defense", -lv(7, 794.0), ms, "acid_pdef")
	stat_debuff(t, "water resistance", -lv(8, 10.0), ms, "acid_water")
