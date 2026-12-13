extends "res://dnf/gunner_launcher/launcher_skill.gd"
## 40 反坦克炮  指令：←→ + Z   决斗场 Lv25，CD 7s，MP 162
## 数值：prop(0)=lv(3) 物理攻击力 54% + prop(1)=lv(0) 45；prop(2)=lv(4) 爆炸 216% + prop(3)=lv(1) 180；
##       prop(4)=lv(2)×0.001 拔出武器 0.184 秒；prop(5)=lv(5) 爆炸大小 150%；prop(6)=sd(6) 爆炸次数 1。
## 动作：subweaponfrontonce1（取出，按 prop(4) 加速，估）→ subweaponfrontonce2；武器图层 effect/subweapon/steyrheavyrifle/frontonce*。
## obj：subweaponbulletsteyr（狙击弹，单帧循环带攻击框，命中第一个敌人即停）→ 命中处生成 steyrfireexplosion
##      （通用火焰爆炸，atk steyrfireexplosion 火属性），按爆炸大小放大判定。
## 估：子弹速度、射程、枪口位置。

const MUZZLE := Vector3(30, 0, 70)   # 估（离身体近一点，贴身也能打中）
const SPEED := 1600.0                 # 估
const RANGE := 900.0                  # 估


func on_start() -> void:
	begin_once()
	owner.ani.speed *= 400.0 / maxf(80.0, prop(4, 0.184) * 1000.0)


func on_ani_end() -> void:
	if not once_ani_end():
		finish()


func on_fire() -> void:
	var b := spawn("po/subweaponbulletsteyr", MUZZLE, {"pct": prop(0, 54.0), "fixed": prop(1, 45.0),
		"vel": Vector3(SPEED, 0, 0), "life_ms": RANGE / SPEED * 1000.0, "pierce": false, "max_hits": 1})
	var me = self
	b.on_hit_cb = func(o, _t, _d):
		me._explode(o.pos)
	b.on_end_cb = func(o):
		if o.hit_count.is_empty():
			me._explode(o.pos)


func _explode(at: Vector3) -> void:
	for i in int(prop(6, 1.0)):
		var e := spawn("po/steyrfireexplosion", Vector3.ZERO, {"pct": prop(2, 216.0), "fixed": prop(3, 180.0), "max_hits": 1})
		e.pos = Vector3(at.x, at.y, maxf(0.0, at.z - 40.0))
		e.scale_boxes(prop(5, 150.0) / 100.0)
