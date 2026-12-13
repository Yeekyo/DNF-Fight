extends "res://dnf/gunner_launcher/launcher_skill.gd"
## 36 聚焦喷火器  指令：←↑→ + Z   决斗场 Lv6，CD 8s，MP 171
## 数值：prop(0)=lv(2)×0.001 攻击间隔 0.2 秒；prop(1)=lv(4) 物理攻击力 19% + prop(2)=lv(0) 19；prop(3)=lv(3)×0.1 喷射时移速 15.5%；
##       lv(1)=2500 → 喷射持续 2.5 秒（估：level row 第 2 列）。sd = [600, 300, 4]。
## 与漫游枪手的 M-3 喷火器（flamethrower.gd）同一套动作：subweaponfrontrapid1（取出）→ rapid2（循环喷射）→ frontonce2（收起），
## 区别：火焰对象换成 subweaponbulletflamethrowerboost（聚焦，火属性），喷射中可按方向键以 15.5% 移速移动。
## 武器 / 火焰光效：effect/subweapon/flamethrowerboost/frontrapid*、fire_*（skill_fx 按 key 过滤）。
## 估：火焰对象位置、持续时间列。

const FLAME_OFFSET := Vector3(40, 0, 62)   # 估（与 M-3 喷火器相同）

var _flame = null


func on_start() -> void:
	_flame = null
	owner.vel = Vector3.ZERO
	play("subweaponfrontrapid1")


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			vars["fire_start"] = t_ms
			owner.play_ani("animation/subweaponfrontrapid2", "none")
			_flame = spawn("po/subweaponbulletflamethrowerboost", FLAME_OFFSET, {
				"pct": prop(1, 19.0), "fixed": prop(2, 19.0), "life_ms": lv(1, 2500.0),
				"hit_interval_ms": prop(0, 0.2) * 1000.0, "follow_owner": true})
			if _flame.info != null:
				_flame.info.hitstop_ms = 0.0
			_show_flame()
		1:
			pass
		_:
			finish()


func on_update(_dt: float) -> void:
	if phase == 1:
		var spd: float = owner.stat("move speed", 300.0) * prop(3, 15.5) / 100.0
		owner.vel.x = owner.inp.axis_x() * spd
		owner.vel.y = owner.inp.axis_y() * spd * 0.6
		if t_ms - float(vars["fire_start"]) >= lv(1, 2500.0):
			phase = 2
			owner.vel = Vector3.ZERO
			_kill_flame()
			play("subweaponfrontonce2")


func on_end(_interrupted: bool) -> void:
	owner.vel = Vector3.ZERO
	_kill_flame()


func _kill_flame() -> void:
	if _flame != null and is_instance_valid(_flame) and not _flame.dead:
		_end_flame()
		_flame.kill()
	_flame = null


## 火焰画面：火焰弹自身的 ani 只有攻击框没有图，原版由程序叠加 effect/subweapon/flamethrowerboost/fire_*（开始 → 循环 → 结束）（聚焦版光晕原图是空的）。
## 这些动画以火焰弹位置为原点（与攻击框对齐，2026-12-12 离线核对）：挂在火焰弹上，消失时在原地播收尾。
const FLAME_FX := "character/gunner/effect/animation/subweapon/flamethrowerboost/"


func _show_flame() -> void:
	if _flame != null and _flame.has_method("set_buff_fx"):
		_flame.set_buff_fx("flame", {"start": [{"ani": FLAME_FX + "fire_start.ani"}], "loop": [{"ani": FLAME_FX + "fire_loop.ani"}]})


func _end_flame() -> void:
	if owner.world == null:
		return
	for n in ["fire_end.ani"]:
		owner.world.play_fx(FLAME_FX + n, _flame.pos, _flame.facing)
