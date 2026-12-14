extends "res://dnf/gunner_launcher/launcher_skill.gd"
## 73 加农炮  指令：↑→ + Z   决斗场 Lv10，CD 5s，MP 63（蓄气）
## 数值：prop(0)~prop(1)=lv(0)~lv(1) 物理攻击力 184~257%（未蓄~满蓄）；prop(2)=sd(0)×0.001 蓄气上限（决斗场 0 秒）；
##       prop(3)=sd(1)×0.001 满蓄后自动发射 2 秒；prop(4)=sd(2) 射程 250px；sd(3)=500、sd(4)=700（估：满蓄射程 / 弹速）。
## 决斗场蓄气上限为 0 → 按住也立刻是满蓄（原版数据），所以这里只要出手就用满蓄弹（fullcharge）与 257%。
## 动作：subweaponfrontonce1 → once2；光效 effect/cannonball/charge*、shoot*（按 key 过滤）。
## obj：cannonball（炮弹 normal / fullcharge 循环带攻击框，atk cannonballnormal / cannonballfullcharge），
##      命中或飞完射程在该处生成 cannonballexplosion（atk cannonballexplosion）。
## 估：弹速 SPEED、满蓄射程取 sd(3)、爆炸伤害与炮弹同值（各结算一次）。

const MUZZLE := Vector3(80, 0, 70)   # 估
const SPEED := 700.0                  # 估
## 开火特效：effect/cannonball/shoot1（炮口爆焰 5×70ms）+ shoot2 / shoot3（炮口冲击环 150ms）。ani 以脚底为原点，
## 原版由程序放到炮口；这里放在 MUZZLE 稍后（冲击环在炮口、火焰向前，估）。用 fx_once 跟随本体，不按技能过滤 skill_fx，
## 免得和共用 subweaponfrontonce2 的激光炮 / 反坦克炮冲突。
const SHOOT_FX := ["cannonball/shoot1", "cannonball/shoot2", "cannonball/shoot3"]


func on_start() -> void:
	begin_once()


func on_ani_end() -> void:
	if not once_ani_end():
		finish()


func on_fire() -> void:
	for rel in SHOOT_FX:
		owner.fx_once({"ani": fx_path(rel), "dx": MUZZLE.x - 10.0, "dy": MUZZLE.z})
	var full := prop(2, 0.0) <= 0.0
	var pct := prop(1, 257.0) if full else prop(0, 184.0)
	var rng := sd(3, 500.0) if full else prop(4, 250.0)
	var b := spawn("po/cannonball", MUZZLE, {"motion": "po/animation/cannonball/fullcharge" if full else "",
		"atk": "po/attackinfo/cannonballfullcharge" if full else "", "pct": pct,
		"vel": Vector3(SPEED, 0, 0), "life_ms": rng / SPEED * 1000.0, "pierce": false, "max_hits": 1})
	var me = self
	b.on_hit_cb = func(o, _t, _d):
		me._explode(o.pos, pct)
		o.kill()
	b.on_end_cb = func(o):
		if o.hit_count.is_empty():
			me._explode(o.pos, pct)


func _explode(at: Vector3, pct: float) -> void:
	var e := spawn("po/cannonballexplosion", Vector3.ZERO, {"pct": pct, "max_hits": 1})
	e.pos = Vector3(at.x, at.y, maxf(0.0, at.z - 40.0))
