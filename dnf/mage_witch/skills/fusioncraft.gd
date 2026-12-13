extends "res://dnf/mage_witch/witch_skill.gd"
## 109 融合工艺（觉醒）  ↑↑↓↓ + Z   CD 145s，读条 800ms
## 原版：把法米利尔和其他角色的技能相融合产生的机械装置：电鳗罗煞束缚敌人并给予光属性伤害；杰克追击者给予火属性爆炸伤害；
##   雪人风暴给予冰属性伤害；最后用暗影猫之拳破坏机械装置，给予巨大的暗属性伤害并向后击飞。
##   杰克工厂和雪人风暴生成后，连按技能键或攻击键可以更快地生产杰克追击者和冰霜雪人。
## 数值（level property，伤害都是固定值）：电鳗罗煞 lv(0)（22），束缚几率 lv(1)×0.1%、Lv lv(2)、持续 lv(3)ms，多段间隔 lv(10)ms；
##   杰克追击者 lv(4)（77），生成间隔 lv(8)~lv(9)ms；雪人风暴 lv(6)（22），发射间隔 sd(7)~sd(8)ms；暗影猫之拳 lv(7)（441）。
##   [static data]：sd(5) 电鳗持续 3500ms、sd(10~20) 杰克追击者的出场时刻（1450~4600ms）、sd(21) 全程 7450ms（按数值推测，估）。
## 动作：fusioncraftcast → fusioncraftmake1~4（工具光效 effect/fusioncraft/make1-1 … make4-3），全程霸体。
## 未还原：机械装置本体（电鳗罗煞 / 杰克工厂 / 雪人风暴 / 暗影猫之拳）在本客户端 PVF 里没有 .ani（只剩图片
##   sprite_character_mage_effect_fusioncraft.NPK），用各法米利尔的出场光效代替：光电鳗 enhancedmagicmissile/familiar、
##   杰克爆弹 po/launchjol（追击者本体）、冰霜雪人 effect/acidcloud、暗影夜猫 effect/transformflapper。
## 估：装置位置（身前 150）、各段范围、追击者速度、雪人风暴的打击方式（每次打装置前方最近的敌人）、连按加速幅度。

const MACH_DX := 150.0
const EEL_RX := 170.0
const EEL_RY := 50.0
const JACK_SPEED := 380.0
const STORM_START := 4600.0
const FIST_AT := 7000.0
const FAM_EEL := "passiveobject/character/mage/animation/enhancedmagicmissile/familiar/"

var _mach := Vector3.ZERO
var _stage := -1
var _acc := 0.0
var _storm_gap := 400.0
var _jack_i := 0
var _fisted := false


func setup() -> void:
	element = "dark"


func on_start() -> void:
	phase = P_CUSTOM
	_stage = -1
	_acc = 0.0
	_jack_i = 0
	_fisted = false
	_storm_gap = sd(7, 400.0)
	owner.vel = Vector3.ZERO
	owner.super_armor_ms = sd(21, 7450.0) + 800.0
	owner.play_hold_frame("animation/fusioncraftcast", 1, 100000.0)
	_mach = owner.pos + Vector3(owner.facing * MACH_DX, 0, 0)
	_mach.z = 0.0


func _motion(n: int) -> void:
	owner.play_ani("animation/fusioncraftmake%d" % n, "none")
	owner.ani.loop = true
	var layers: Array = {1: ["make1-1", "make1-2"], 2: ["make2-1", "make2-2", "make2-3"], 3: ["make3-1", "make3-2"], 4: ["make4-1", "make4-2", "make4-3"]}[n]
	owner.set_buff_fx("fusioncraft", {"loop": layers.map(func(x): return {"ani": FX + "fusioncraft/%s.ani" % x})})


func on_update(dt: float) -> void:
	var t := t_ms   # 时刻从技能开始算（读条 fusioncraftcast 也在 sd(21) 全程里）
	if t < cast_time_ms():
		return
	if _stage < 0:
		_stage = 1
		_motion(1)
		owner.world.play_fx(FAM_EEL + "great_n.ani", _mach + Vector3(0, 0, 40), owner.facing)
	if owner.inp.pressed(K.SKILL) or owner.inp.pressed(K.ATTACK):   # 连按：更快生产
		owner.inp.consume(K.SKILL)
		owner.inp.consume(K.ATTACK)
		_storm_gap = maxf(sd(8, 150.0), _storm_gap * 0.7)
		_acc += 150.0
	# 电鳗罗煞：0 ~ sd(5)
	if t <= cast_time_ms() + sd(5, 3500.0):
		vars["eel"] = float(vars.get("eel", 0.0)) + dt
		if float(vars["eel"]) >= maxf(100.0, lv(10, 500.0)):
			vars["eel"] = 0.0
			_eel()
	# 杰克追击者：sd(10..20) 时刻
	if _stage == 1 and t >= sd(10, 1450.0):
		_stage = 2
		_motion(2)
	while _jack_i < 11 and t + _acc >= sd(10 + _jack_i, 1450.0 + 300.0 * _jack_i):
		_jack_i += 1
		_jack()
	# 雪人风暴
	if _stage == 2 and t >= STORM_START:
		_stage = 3
		_motion(3)
		vars["storm"] = 0.0
	if _stage == 3 and t < FIST_AT:
		vars["storm"] = float(vars.get("storm", 0.0)) + dt
		if float(vars["storm"]) >= _storm_gap:
			vars["storm"] = 0.0
			_storm_gap = maxf(sd(8, 150.0), _storm_gap - 25.0)
			_snowman()
	# 暗影猫之拳
	if t >= FIST_AT and not _fisted:
		_fisted = true
		_stage = 4
		_motion(4)
		_fist()
	if t >= sd(21, 7450.0):
		finish()


func on_ani_end() -> void:
	pass


func _eel() -> void:
	owner.world.play_fx(FAM_EEL + "success_d.ani", _mach + Vector3(0, 0, 30), owner.facing)
	for t in enemies_in(_mach, EEL_RX, EEL_RY):
		var info := make_info("", 0.0, lv(0, 22.0), "light")
		info.reaction = "damage"
		if owner.world.apply_hit(owner, t, info) > 0 and owner.world.roll(lv(1, 259.0) * 0.1):
			t.apply_status("hold", lv(3, 1534.0), {"level": lv(2, 51.0)}, owner)


func _jack() -> void:
	var p := spawn("po/launchjol", Vector3.ZERO, {"motion": "po/animation/launchjolfiremove", "vel": Vector3(JACK_SPEED, 0, 0),
		"life_ms": 1400.0})
	p.pos = _mach + Vector3(0, rng().randf_range(-20.0, 20.0), 40)
	p.info = null
	p.ani.loop = true
	p.on_update_cb = func(o, _dt) -> void:
		var tgt = nearest_enemy(o.pos, 600.0)
		if tgt != null:   # 追击最近的敌人
			var d: Vector3 = tgt.pos - o.pos
			d.z = 0.0
			if d.length() > 1.0:
				var v := d.normalized() * JACK_SPEED
				o.vel = Vector3(v.x, v.y, 0.0)
				o.facing = 1 if v.x >= 0.0 else -1
		if touching(o.pos, o.facing, [-25, -15, -60, 50, 30, 120]) != null:
			o.kill()
	p.on_end_cb = func(o) -> void:
		var e := spawn("po/launchjolfireexplosion", Vector3.ZERO, {"pct": 0.0, "fixed": lv(4, 77.0), "max_hits": 1})
		e.pos = Vector3(o.pos.x, o.pos.y, 0.0)


func _snowman() -> void:
	var t = nearest_enemy(_mach, 450.0)
	if t == null:
		return
	owner.world.play_fx(FX + "acidcloud/success_n.ani", t.pos + Vector3(0, 0, 80), owner.facing)
	var info := make_info("", 0.0, lv(6, 22.0), "water")
	info.reaction = "damage"
	owner.world.apply_hit(owner, t, info)


func _fist() -> void:
	owner.world.play_fx(FX + "transformflapper/great_n.ani", _mach, owner.facing)
	owner.world.play_fx(FX + "transformflapper/finish_great_n.ani", _mach, owner.facing)
	var e := spawn("po/heatingfurnacenoneexplosion", Vector3.ZERO, {"life_ms": 400.0})
	e.pos = _mach
	e.info = null
	for t in enemies_in(_mach, 260.0, 70.0):
		var info := make_info("", 0.0, lv(7, 441.0), "dark")
		info.reaction = "down"
		info.push_aside = 700.0
		info.lift_up = 350.0
		owner.world.apply_hit(owner, t, info)


func on_end(interrupted: bool) -> void:
	super.on_end(interrupted)
	owner.clear_buff_fx("fusioncraft")
	owner.super_armor_ms = 0.0
