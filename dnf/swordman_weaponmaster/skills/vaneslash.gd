extends DnfSkill
## 58 裂波斩  指令：→↑ + Z    决斗场 Lv10  CD 6s  施放时间 400ms（未用：pvp ani 本身已含起手）
## 数值：prop(0) = lv(0) 上斩魔法攻击力 50%   prop(1) = lv(1) 下斩魔法攻击力 71%
##       prop(2)+prop(3) = lv(2)%+lv(3) 裂波魔法攻击力 40% + 4   裂波多段次数 = sd(1) = 4 次
##       （level property 第 5 项类型为 1 → 取 [static data][1]）
## [static data] sd(0)=500：推测为抓取后上斩高度/裂波距离（估，未用）
## ani：vaneslashtry（.[pvp] 版：第 2~3 帧抓取判定框）→ 抓住后 vaneslash（7 帧：上斩 → 下斩 → 第 6 帧 1000ms 收招）
## atk：vaneslashtry（抓取判定，无反应）、vaneslashupper（上斩）、vaneslashsmash（下斩）
## obj：po/vaneslash（裂波：第 5~14 帧攻击框，第 13 帧 10000ms 保持帧）+ 最后一击 po/attackinfo/vaneslashfinal
##      （obj 的 [etc attack info]，data_extra.txt 补入；推 500 浮空 200 击倒）
## 行为：上斩带抓取判定，抓住（目标须站立在地面）后把对手挑起再砸下，随后在对手脚下放出裂波多段攻击，
##       最后一击击飞；抓取落空则只做上斩动作后收招。
## 估：抓住后的托举位置、裂波每段间隔 WAVE_INTERVAL、最后一击时间 FINAL_MS、收招截断 END_HOLD_MS。

const WAVE_INTERVAL := 110.0   # 估
const FINAL_MS := 920.0        # 估：裂波 obj 进入保持帧时打最后一击
const END_HOLD_MS := 450.0     # 估：vaneslash 第 6 帧（1000ms）只保留这么久

var target = null


func on_start() -> void:
	owner.vel = Vector3.ZERO
	target = null
	phase = 0
	play("vaneslashtry")
	var a := set_attack("vaneslashtry", 0.0)
	a.is_grab = true
	a.can_hit_air = false
	a.can_hit_down = false


func on_hit(t, _info: DnfAttackInfo, _dmg: int) -> void:
	if phase == 0 and target == null and owner.grab(t):
		target = t
		phase = 1
		owner.cur_atk = null
		play("vaneslash")
		owner.hold_target(t, Vector3(55, 0, 0))


func on_frame(i: int, _f: Dictionary) -> void:
	if phase != 1 or target == null:
		return
	if i == 2:   # 上斩
		owner.hold_target(target, Vector3(55, 0, 70))
		_hit_held("vaneslashupper", prop(0, 50.0))
	elif i == 4:  # 下斩：砸回地面并放开
		owner.hold_target(target, Vector3(55, 0, 0))
		var a := _info("vaneslashsmash", prop(1, 71.0))
		owner.release_target(target, a)
		_spawn_wave(target.pos)
		phase = 2


func on_update(_dt: float) -> void:
	if phase == 1 and target != null and owner.ani.index < 2:
		owner.hold_target(target, Vector3(55, 0, 30))
	if phase == 2 and owner.ani.index == 6 and owner.ani.t_ms >= END_HOLD_MS:
		finish()


func _info(rel: String, pct: float) -> DnfAttackInfo:
	var a := DnfAttackInfo.from_file(owner.cid, rel)
	a.power(pct, 0.0)
	a.source = key
	return a


func _hit_held(rel: String, pct: float) -> void:
	if owner.world:
		owner.world.apply_hit(owner, target, _info(rel, pct))


func _spawn_wave(at: Vector3) -> void:
	var off := Vector3((at.x - owner.pos.x) * owner.facing, at.y - owner.pos.y, 0)
	var p := spawn("po/vaneslash", off, {
		"pct": prop(2, 40.0), "fixed": prop(3, 4.0),
		"hit_interval_ms": WAVE_INTERVAL, "max_hits": int(sd(1, 4.0)), "life_ms": FINAL_MS + 150.0,
		"on_update": _wave_update})
	p.vars["final"] = false


func _wave_update(o, _dt: float) -> void:
	if not o.vars.get("final", false) and o.t_ms >= FINAL_MS:
		o.vars["final"] = true
		var a := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/vaneslashfinal")
		a.power(prop(2, 40.0), prop(3, 4.0))
		a.source = key
		o.info = a
		o.hit_count.clear()
		o.max_hits = 1


func on_ani_end() -> void:
	finish()


func on_end(_interrupted: bool) -> void:
	target = null
