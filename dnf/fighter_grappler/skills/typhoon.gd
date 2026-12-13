extends DnfSkill
## 63 末日风暴（柔道家一次觉醒“暴风眼”的觉醒技）  指令：↑↑↓↓ + Z  决斗场 Lv1，CD 140s，MP 900
## 数值：prop(0)=sd2×0.001 风暴多段攻击间隔 0.5 秒  prop(1)=lv0 抓取敌人物理攻击力 26（固定，每段）
##   prop(2)=lv1 吸附敌人物理攻击力 16（每段）  prop(3)=lv2 抓取敌人最后一击 291  prop(4)=lv3 吸附敌人最后一击 175
##   prop(5)=lv4 最后一击冲击波范围 303px  prop(6)=lv7×0.001 风暴持续 5.069 秒；[static data] [500, 500, 500, 300, 150]。
## 原版：抓住敌人（animation/trytyphoon：100 + 400ms，第 1 帧攻击框；抓空 failtyphoon 240ms）→ 抱着敌人高速旋转形成风暴
##   （typhoonspin 4×80ms 循环，期间每 0.5 秒对抓住的敌人造成伤害，风暴把周围的敌人吸过来并造成伤害：
##   passiveobject/character/fighter/typhoonsub.obj [basic motion] typhoon/spin，attackinfo/typhoonsubspin reaction none）
##   → 抛起（typhoonupper 6 帧）→ 砸地（typhoonfinish 9 帧），最后一击冲击波（typhoonsub 的 [etc motion] typhoon/finish、
##   [etc attack info] typhoonsubfinish）。
## 实现：旋转期间抓住的敌人绕身体公转（每段用 compute_damage + take_dot 结算 prop(1)，不打断抓取）；风暴物件跟随自己，
##   对其他敌人每 prop(0) 秒造成 prop(2) 并把他们往中心拉（PULL px/s）；时间到接 upper → finish，finish 第 SLAM_FRAME 帧
##   release_target（prop(3)，击倒、无视霸体），同时生成最后一击冲击波（prop(4)，攻击框宽度按 prop(5) 缩放）。
## 估：公转半径 / 周期、PULL、SLAM_FRAME、冲击波缩放（303 当作全宽）、upper 期间的抱持高度。
## 内核被抓上限 3 秒（GRAB_ESCAPE_MS），风暴 5 秒：抓住期间每帧刷新目标的被抓计时（_keep_grab）。

## 画面（原版 character/fighter/effect/animation/typhoon/，程序叠加，不在 ani / als 里）：抓取 trygrab；旋转中风暴
## spin1~4 循环（*-1 / spin4 为下半与地面碎片，画在身后 / 贴地；*-2、spin3 画在身前）；砸地 finish1/2。
## 旋转身体动作 320ms 一圈、风暴 600ms 一圈，节奏不同，所以风暴用 buff_fx 独立循环而不挂在身体动作上。
const FX := "character/fighter/effect/animation/typhoon/"
const ORBIT_R := 45.0
const ORBIT_MS := 320.0   # 估：与 typhoonspin 一圈（4×80ms）同步
const PULL := 160.0
const SLAM_FRAME := 3
const UPPER_HOLD := [Vector3(35, 0, 30), Vector3(30, 0, 60), Vector3(20, 0, 100), Vector3(20, 0, 120), Vector3(25, 0, 90), Vector3(30, 0, 60)]

var _target = null
var _spin_ms := 0.0
var _tick := 0.0
var _storm = null


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


func on_start() -> void:
	_target = null
	_storm = null
	phase = 0
	owner.vel = Vector3.ZERO
	play("trytyphoon")
	owner.fx_once({"ani": FX + "trygrab.ani"})


func on_update(dt: float) -> void:
	match phase:
		0:
			if owner.ani.has_atk():
				var t = owner.find_grab_target()
				if t != null and owner.grab(t):
					_target = t
					_begin_spin()
		1:
			_keep_grab()
			_spin_ms += dt
			_tick += dt
			var a: float = TAU * _spin_ms / ORBIT_MS
			if _target != null:
				owner.hold_target(_target, Vector3(cos(a) * ORBIT_R * owner.facing, sin(a) * ORBIT_R * 0.35, 25.0))
			_pull_others(dt)
			if _tick >= prop(0, 0.5) * 1000.0:
				_tick = 0.0
				_tick_grabbed()
			if _spin_ms >= prop(6, 5.069) * 1000.0:
				phase = 2
				_end_storm()
				play("typhoonupper")
		2, 3:
			_keep_grab()
			if _target != null and phase == 2:
				owner.hold_target(_target, UPPER_HOLD[mini(owner.ani.index, UPPER_HOLD.size() - 1)])


## 内核防卡死：被抓超过 GRAB_ESCAPE_MS（3 秒）自动挣脱；风暴持续 5 秒多，抓住期间每帧刷新被抓计时。
func _keep_grab() -> void:
	if _target != null and _target.state == DnfCharacter.State.GRABBED and _target.grabbed_by == owner:
		_target.state_ms = 0.0


func _begin_spin() -> void:
	phase = 1
	_spin_ms = 0.0
	_tick = 0.0
	play("typhoonspin")
	owner.set_buff_fx("typhoon", {"loop": [
		{"ani": FX + "spin1-1.ani", "back": true}, {"ani": FX + "spin2-1.ani", "back": true}, {"ani": FX + "spin4.ani", "ground": true},
		{"ani": FX + "spin1-2.ani"}, {"ani": FX + "spin2-2.ani"}, {"ani": FX + "spin3.ani"}]})
	_storm = spawn("typhoonsub", Vector3.ZERO, {"pct": 0.0, "fixed": prop(2, 16.0), "hit_interval_ms": prop(0, 0.5) * 1000.0,
		"follow_owner": true, "life_ms": prop(6, 5.069) * 1000.0 + 200.0, "max_hits": 9999})
	if _target != null:
		_storm.hit_count[_target.get_instance_id()] = 9999   # 被抓的人不吃风暴伤害，由 _tick_grabbed 结算


func _tick_grabbed() -> void:
	if _target == null or owner.world == null:
		return
	var info := DnfAttackInfo.from_file(owner.cid, "attackinfo/typhoon")
	info.power(0.0, prop(1, 26.0))
	info.source = key
	var dmg: int = owner.world.compute_damage(owner, _target, info)
	_target.take_dot(key, dmg, owner)


func _pull_others(dt: float) -> void:
	if owner.world == null:
		return
	for e in owner.world.enemies_of(owner):
		if e == _target or e.state in [DnfCharacter.State.DEAD, DnfCharacter.State.GRABBED] or e.is_invincible():
			continue
		var d: Vector3 = owner.pos - e.pos
		d.z = 0.0
		if d.length() < 300.0 and d.length() > 30.0:
			e.pos += d.normalized() * PULL * dt / 1000.0


func _end_storm() -> void:
	owner.clear_buff_fx("typhoon")
	if _storm != null and is_instance_valid(_storm) and not _storm.dead:
		_storm.kill()
	_storm = null


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 3 and i == SLAM_FRAME:
		_slam()


func _slam() -> void:
	phase = 4
	var t = _target
	_target = null
	var ex := []
	if t != null:
		owner.hold_target(t, Vector3(35, 0, 0))
		var info := DnfAttackInfo.from_file(owner.cid, "attackinfo/typhoon")
		info.power(0.0, prop(3, 291.0))
		info.reaction = "down"
		info.lift_up = 200.0
		info.push_aside = 150.0
		info.is_grab = true
		info.ignore_super_armor = true
		info.source = key
		owner.release_target(t, info)
		ex.append(t.get_instance_id())
	var wave := spawn("typhoonsub", Vector3(35, 0, 0), {"motion": "po/animation/typhoon/finish",
		"atk": "po/attackinfo/typhoonsubfinish", "pct": 0.0, "fixed": prop(4, 175.0), "max_hits": 1})
	owner.scale_object_boxes(wave, prop(5, 303.0) / 200.0, 1.0, 1.0)
	for id in ex:
		wave.hit_count[id] = 1


func on_ani_end() -> void:
	match phase:
		0:
			if _target == null:
				phase = 5
				play("failtyphoon")
		2:
			phase = 3
			play("typhoonfinish")
			owner.fx_once({"ani": FX + "finish1.ani"})
			owner.fx_once({"ani": FX + "finish2.ani"})
		_:
			finish()


func on_end(_interrupted: bool) -> void:
	_end_storm()
	if _target != null:
		owner.release_target(_target)
		_target = null
