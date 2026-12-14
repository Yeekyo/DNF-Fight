extends DnfSkill
## 12 念气波  指令：↓→ + Z  决斗场 Lv1，CD 1s，施放时间 250ms
## 数值：prop(0)=lv(4) 大小比率%（100）  prop(1)=lv(0)×0.4 射程 px（240）
##       prop(2)=lv(1) 魔法攻击力%（68%）  prop(3)=lv(7) 固定值（+3）
##       prop(4)=lv(2)×0.1 感电几率%  prop(5)=lv(5)×0.001 感电持续（3 秒）  prop(6)=lv(6) 感电攻击力  prop(7)=lv(3) 感电 Lv
## ani：skl 没有专用动作，用 chr 的 throw_2-2 motion（animation/shoot：80/80/80/460ms），第 3 帧（240ms ≈ 施放时间 250ms）发射。
## obj：po/energyball（循环动画带攻击框，命中即消失）  atk：po/attackinfo/energyball（魔法、光属性，[pvp] 推 200 / 浮空 200）。
## 估：飞行速度 SPEED；存活时间 = 射程 / 速度。命中按几率感电（每次受击追加 prop(6) 伤害，持续 prop(5) 秒）。
##
## 蓄念炮（78 energyballcharge，气功师被动 Lv1；其它格斗家没有这个技能，行为不变）：
##   原版说明：念气波可以蓄气，蓄满后大幅增加大小、攻击力、感电几率和射程，100% 穿刺；冷却比普通念气波长。
##   被动数值 c.prop(0)=lv(0) 攻击力 +70%  c.prop(1)=lv(1)×0.1 感电几率 +50%  c.prop(2)=lv(2)×0.001 飞行时间 +0.3 秒
##            c.prop(3)=lv(3) 发射速度 +70%  [static data] [30, 500, 0]；冷却 c.cool_ms()=3000ms。
##   操作：发射帧（shoot 第 3 帧）时仍按住技能键 → 换成 animation/charge（4×80 循环）蓄气，手上播 effect energyball/charge（循环），
##     蓄满播 fullcharge；松开（或蓄气超过 HOLD_MAX_MS）时停在 shoot 发射帧并发射。没蓄满松开 = 普通念气波。
##   蓄满弹：obj 的 etc motion po/animation/energyballcharge（nentan_b 大弹，14×70 由小变大再变小，攻击框随之变化）
##     + etc atk po/attackinfo/energyballcharge（击倒、推 300 浮空 200）；穿刺；命中播 energyballchargehit（nen_t 爆光）。
##   估：蓄满时间 = sd(1) 500ms（[static data] 第 2 项，含义按“蓄气时间”理解）；sd(0)=30 含义不明未用（大小由大弹图本身体现）；
##     HOLD_MAX_MS；蓄满后冷却按蓄念炮的 3 秒（未蓄满仍按 1 秒）；蓄念炮的 MP 10 不额外扣。

const SPEED := 480.0  # 估：px/s
## 念气弹命中或飞到射程尽头消失时，在弹的位置播 po/energyball 的 etc motion EnergyBallExp（4×55 消散，只取画面，不带攻击）。
const EXP_FX := "passiveobject/character/fighter/animation/energyballexp.ani"
const CHARGE_FX := "character/fighter/effect/animation/energyball/charge.ani"
const FULL_FX := "character/fighter/effect/animation/energyball/fullcharge.ani"
const CHARGE_HIT_FX := "passiveobject/character/fighter/animation/energyballchargehit.ani"
const HOLD_MAX_MS := 2000.0  # 估：蓄气最长保持时间，超过自动发射

var _charge_ms := 0.0
var _full := false


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_charge_ms = 0.0
	_full = false
	play("shoot", "cast")


func on_frame(i: int, _f: Dictionary) -> void:
	if phase != 0 or i != 3:
		return
	if owner.skill("energyballcharge") != null and owner.inp.is_held(DnfInput.Key.SKILL, owner.facing):
		phase = 1   # 进入蓄气
		play("charge", "cast")
		owner.set_buff_fx("energyballcharge", {"loop": [{"ani": CHARGE_FX}]})
		return
	_fire(false)


func on_update(dt: float) -> void:
	if phase != 1:
		return
	_charge_ms += dt
	var c = owner.skill("energyballcharge")
	if not _full and _charge_ms >= float(c.sd(1, 500.0)):
		_full = true
		owner.fx_once({"ani": FULL_FX})
	if not owner.inp.is_held(DnfInput.Key.SKILL, owner.facing) or _charge_ms >= HOLD_MAX_MS:
		owner.clear_buff_fx("energyballcharge")
		owner.play_hold_frame("shoot", 3, 460.0)
		_fire(_full)


func _fire(full: bool) -> void:
	phase = 2
	var life := prop(1, 240.0) / SPEED * 1000.0
	if not full:
		spawn("energyball", Vector3(40, 0, 50), {"vel": Vector3(SPEED, 0, 0), "life_ms": life,
			"pierce": false, "pct": prop(2, 68.0), "fixed": prop(3, 3.0),
			"on_hit": func(_o, t, _d): try_status(t, prop(4), "lightning", prop(5, 3.0) * 1000.0, {"dmg": prop(6)}),
			"on_end": func(o): if o.world != null: o.world.play_fx(EXP_FX, o.pos, o.facing, {})})
		return
	var c = owner.skill("energyballcharge")
	var mul: float = 1.0 + float(c.prop(0, 70.0)) / 100.0
	var spd: float = SPEED * (1.0 + float(c.prop(3, 70.0)) / 100.0)
	var chance: float = prop(4) + float(c.prop(1, 50.0))
	spawn("energyball", Vector3(40, 0, 50), {"vel": Vector3(spd, 0, 0),
		"life_ms": life + float(c.prop(2, 0.3)) * 1000.0,
		"motion": "po/animation/energyballcharge", "atk": "po/attackinfo/energyballcharge",
		"pierce": true, "max_hits": 1, "pct": prop(2, 68.0) * mul, "fixed": prop(3, 3.0) * mul,
		"hit_fx": {"ani": CHARGE_HIT_FX},
		"on_hit": func(_o, t, _d): try_status(t, chance, "lightning", prop(5, 3.0) * 1000.0, {"dmg": prop(6)})})
	start_cooldown(c.cool_ms())


func on_ani_end() -> void:
	if phase != 1:   # 蓄气中 charge 是循环动作，不会走到这里
		finish()


func on_end(_interrupted: bool) -> void:
	owner.clear_buff_fx("energyballcharge")
