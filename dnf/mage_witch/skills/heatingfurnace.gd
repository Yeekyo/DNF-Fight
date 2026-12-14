extends "res://dnf/mage_witch/witch_skill.gd"
## 106 暴炎加热炉  ↑→→ + Z   决斗场 Lv13，CD 25s，读条 600ms（杰克爆弹系列）
## 原版：在地面设置暴炎加热炉，炉里喷出火焰石块生成火属性爆炸；连续按键增加喷出频率；按跳跃键、时间到或受到一定伤害时
##   加热炉爆炸；可按方向键设置攻击方向。失败 / 大成功效果不同。
## 数值（level property，伤害都是固定值）：持续 lv(0)ms（4 秒）；成功 / 失败时加热炉爆炸 lv(1)（170）；成功石块 lv(2)（45）；
##   大成功石块 lv(3)（61）；失败石块 lv(4)（36，无属性爆炸）；大成功加热炉爆炸 lv(5)（256）；加热炉 HP lv(6)（15310）；
##   失败 / 成功 / 大成功率 sd(0~2)×0.1%（40 / 45 / 15）；被击时伤害比率 sd(17)%（50）。
## 动作：施放 heatingfurnacecast；加热炉工作期间 heatingfurnacejump（踩风箱，循环）；
##   加热炉 po/heatingfurnace（body_n_startup → body_n_loop，叠加 foot_n_loop / eye_n_loop；大成功 great_d_up / great_bulb；
##   失败 failed_smoke）；石块 po/heatingfurnacestone（stone_piece_normal / great / failed）→ 落地爆炸
##   po/heatingfurnacestonefireexplosion（失败 stonenoneexplosion）；加热炉爆炸 po/heatingfurnacenoneexplosion（大成功 fireexplosiongreat）。
## 实现：石块每 sd(6)ms（800）向前方抛出一块，按技能键缩短到 MASH_GAP；方向键 → / ← 让石块飞远 / 飞近；
##   加热炉受到的伤害 × sd(17)%。按跳跃键、时间到或 HP 打空时爆炸，技能结束。
## 估：抛物线参数、石块落点（120~320px）、连按间隔。

const MASH_GAP := 300.0     # 估
const STONE_VX := 260.0     # 估
const STONE_VZ := 420.0     # 估
const FURNACE_DX := 60.0    # 估
const FURNACE := "passiveobject/character/mage/animation/heatingfurnace/"

var _furnace: DnfPassiveObject = null
var _res := SUCCESS
var _acc := 0.0
var _gap := 800.0
var _boomed := false


func setup() -> void:
	cast_motion = "throw_2"
	element = "fire"


func on_start() -> void:
	phase = P_CUSTOM
	_boomed = false
	_furnace = null
	owner.vel = Vector3.ZERO
	owner.play_hold_frame("animation/heatingfurnacecast", 1, cast_time_ms())
	vars["cast_ms"] = cast_time_ms()


func on_update(dt: float) -> void:
	if _furnace == null:
		if t_ms >= float(vars.get("cast_ms", 600.0)):
			_place()
		return
	if _boomed:
		return
	if owner.inp.pressed(K.JUMP):
		owner.inp.consume(K.JUMP)
		_explode()
		return
	if owner.inp.pressed(K.SKILL):
		owner.inp.consume(K.SKILL)
		_gap = MASH_GAP
		_acc = maxf(_acc, _gap)
	_acc += dt
	if _acc >= _gap:
		_acc = 0.0
		_gap = sd(6, 800.0)
		_stone()
	if t_ms >= float(vars["cast_ms"]) + lv(0, 4000.0) or _furnace.dead:
		_explode()


func on_ani_end() -> void:
	pass


func _place() -> void:
	_res = roll_result()
	owner.play_ani("animation/heatingfurnacejump", "none")
	owner.ani.loop = true
	_furnace = spawn("po/heatingfurnace", Vector3(FURNACE_DX, 0, 0), {"life_ms": lv(0, 4000.0) + 2000.0,
		"hp": lv(6, 15310.0) / maxf(0.01, sd(17, 50.0) / 100.0), "body_box": [-35, -12, 0, 70, 24, 90]})
	_furnace.info = null
	var loop := [{"ani": FURNACE + "eye_n_loop.ani"}]
	if _res == GREAT:
		loop += [{"ani": FURNACE + "great_d_up.ani"}, {"ani": FURNACE + "great_d_up_fire.ani"}, {"ani": FURNACE + "great_bulb.ani"}]
	elif _res == FAIL:
		loop += [{"ani": FURNACE + "failed_smoke.ani"}]
	else:
		loop += [{"ani": FURNACE + "normal_d_up.ani"}]
	_furnace.set_buff_fx("furnace", {"loop": loop})
	# 炉脚：foot_n_startup（前 800ms 空帧 = body_n_startup 长度，800~1100ms 伸出炉脚）播完再循环 foot_n_loop。
	# 不走 obj_overlays：主动画 800ms 时切到 body_n_loop 会撤掉挂在 body_n_startup 上的叠加层，炉脚还没出来就被清掉。
	_furnace.set_buff_fx("foot", {"start": [{"ani": FURNACE + "foot_n_startup.ani"}], "loop": [{"ani": FURNACE + "foot_n_loop.ani"}]})
	_furnace.on_update_cb = func(o, _dt) -> void:
		if o.ani.finished and not o.vars.get("looping", false):
			o.vars["looping"] = true
			o.set_motion("po/animation/heatingfurnace/body_n_loop")
	_acc = 0.0
	_gap = sd(6, 800.0)


func _stone() -> void:
	var ax: int = owner.inp.axis_x() * owner.facing   # 方向键：前 = 飞远，后 = 飞近
	var vx := STONE_VX * (1.0 + 0.35 * ax)
	var piece: String = pick(_res, "failed", "normal", "great")
	var s := spawn("po/heatingfurnacestone", Vector3(FURNACE_DX, 0, 80), {
		"motion": "po/animation/heatingfurnace/stone_piece_%s%d" % [piece, rng().randi() % 2 + 1],
		"vel": Vector3(vx, rng().randf_range(-30.0, 30.0), STONE_VZ), "gravity": 1.0, "life_ms": 3000.0})
	s.info = null
	s.pos.x = _furnace.pos.x
	s.on_update_cb = func(o, _dt) -> void:
		if o.dead:
			return
		var hit = touching(o.pos, o.facing, [-20, -15, -20, 40, 30, 40]) if o.pos.z < 120.0 else null
		if o.pos.z <= 0.5 and o.t_ms > 100.0 or hit != null:
			_stone_boom(Vector3(o.pos.x, o.pos.y, 0.0))
			o.kill()


func _stone_boom(at: Vector3) -> void:
	var obj := "po/heatingfurnacestonenoneexplosion" if _res == FAIL else "po/heatingfurnacestonefireexplosion"
	var e := spawn(obj, Vector3.ZERO, {"pct": 0.0, "fixed": pick(_res, lv(4, 36.0), lv(2, 45.0), lv(3, 61.0)), "max_hits": 1})
	e.pos = at


func _explode() -> void:
	if _boomed:
		return
	_boomed = true
	if _furnace != null:
		var obj := "po/heatingfurnacefireexplosiongreat" if _res == GREAT else "po/heatingfurnacenoneexplosion"
		var e := spawn(obj, Vector3.ZERO, {"pct": 0.0, "fixed": lv(5, 256.0) if _res == GREAT else lv(1, 170.0), "max_hits": 1})
		e.pos = Vector3(_furnace.pos.x, _furnace.pos.y, 0.0)
		_furnace.kill()
	finish()


func on_end(interrupted: bool) -> void:
	super.on_end(interrupted)
	if interrupted and not _boomed and _furnace != null:
		_explode_detached()


## 施放者被打断时加热炉仍按时爆炸（不再喷石块）。
func _explode_detached() -> void:
	_boomed = true
	var f := _furnace
	if f == null or f.dead:
		return
	var res := _res
	var me = self
	f.on_update_cb = func(o, _dt) -> void:
		if o.t_ms >= me.lv(0, 4000.0):
			var obj := "po/heatingfurnacefireexplosiongreat" if res == GREAT else "po/heatingfurnacenoneexplosion"
			var e: DnfPassiveObject = me.spawn(obj, Vector3.ZERO, {"pct": 0.0, "fixed": me.lv(5, 256.0) if res == GREAT else me.lv(1, 170.0), "max_hits": 1})
			e.pos = Vector3(o.pos.x, o.pos.y, 0.0)
			o.kill()
