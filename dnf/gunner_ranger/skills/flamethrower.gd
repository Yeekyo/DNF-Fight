extends DnfSkill
## 13 M-3 喷火器 M-3 Flame Thrower  指令：←↓→ + X   决斗场 Lv25  CD 7s
## 数值（level row [39, 3000, 300, 122, 46]，static data [700, 400, 4]）：
##   prop(0)=lv(1)×0.001=3.0  喷火持续时间（秒）
##   prop(1)=lv(2)×0.001=0.3  多段攻击间隔（秒）
##   prop(2)=lv(4)=46   物理攻击力 %     prop(3)=lv(0)=39 固定伤害
##   prop(4)=lv(3)=122  敌人僵直时间比率 %（作用于强制硬直：间隔 × 比率）
##   static data 未确认（估：sd(0)=700 取枪/收枪相关 ms），未使用
## 动作：subweaponfrontrapid1（取出）→ subweaponfrontrapid2（循环喷射）→ subweaponfrontonce2（收起）
## 投射物：subweaponbulletflamethrower.obj（火属性物理，ani 200ms 后停在最后一帧，6 个攻击框延伸到前方约 280px），
##         跟随自身，存活 prop(0) 秒，同一目标每 prop(1) 秒判定一次。
## 估：火焰对象的高度/前移、僵直换算。

const FLAME_OFFSET := Vector3(40, 0, 62)   # 估

var _flame = null


func on_start() -> void:
	_flame = null
	play("subweaponfrontrapid1")


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			vars["fire_start"] = t_ms
			owner.play_ani("animation/subweaponfrontrapid2", "none")
			_flame = spawn("subweaponbulletflamethrower", FLAME_OFFSET, {
				"pct": prop(2), "fixed": prop(3), "life_ms": prop(0, 3.0) * 1000.0,
				"hit_interval_ms": prop(1, 0.3) * 1000.0, "follow_owner": true})
			if _flame.info != null:
				_flame.info.force_hit_stun_ms = prop(1, 0.3) * 1000.0 * prop(4, 100.0) / 100.0
				_flame.info.hitstop_ms = 0.0
			_show_flame()
		1:
			pass
		_:
			finish()


func on_update(_dt: float) -> void:
	if phase == 1 and t_ms - float(vars["fire_start"]) >= prop(0, 3.0) * 1000.0:
		phase = 2
		_kill_flame()
		play("subweaponfrontonce2")


func on_end(_interrupted: bool) -> void:
	_kill_flame()


func _kill_flame() -> void:
	if _flame != null and is_instance_valid(_flame) and not _flame.dead:
		_end_flame()
		_flame.kill()
	_flame = null


## 火焰画面：火焰弹自身的 ani 只有攻击框没有图，原版由程序叠加 effect/subweapon/flamethrower/fire_*（开始 → 循环 → 结束）和光晕 fire_glow_*。
## 这些动画以火焰弹位置为原点（与攻击框对齐，2026-12-12 离线核对）：挂在火焰弹上，消失时在原地播收尾。
const FLAME_FX := "character/gunner/effect/animation/subweapon/flamethrower/"


func _show_flame() -> void:
	if _flame != null and _flame.has_method("set_buff_fx"):
		_flame.set_buff_fx("flame", {"start": [{"ani": FLAME_FX + "fire_start.ani"}, {"ani": FLAME_FX + "fire_glow_start.ani"}], "loop": [{"ani": FLAME_FX + "fire_loop.ani"}, {"ani": FLAME_FX + "fire_glow_loop.ani"}]})


func _end_flame() -> void:
	if owner.world == null:
		return
	for n in ["fire_end.ani", "fire_glow_end.ani"]:
		owner.world.play_fx(FLAME_FX + n, _flame.pos, _flame.facing)
