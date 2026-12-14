extends "res://dnf/priest_crusader/crusader_skill.gd"
## 73 胜利之矛  指令：→↑ + Z   决斗场 Lv15，CD 6.6s，MP 95
## 数值：prop(0)=lv(0) 魔法攻击力 106% + prop(1)=lv(1) 104；prop(2)=lv(2) 蓄满 151% + prop(3)=lv(3) 151；
##       prop(4)=sd(0)×0.001 蓄气上限 0.3 秒；prop(5)=sd(2) 穿刺上限 10；prop(6)=sd(3) 蓄满穿刺上限 16。
## 动作：spearofvictoryready（280ms，蓄气：按住 Z 时停在最后一帧）→ spearofvictorythrow（440ms，第 1 帧出手）。
## obj po/spearofvictory：普通 spear、蓄满 spearfull（etc motion），落地 land / landfull；atk 光属性魔法、无硬直（原版 [damage reaction] none）。
## 实现：Z 按住最多 0.3 秒，按蓄气比例在普通 / 蓄满之间插值伤害；矛直线飞出，每个目标只吃 1 次，穿过上限个数后消失，末端播落地动画。
## 光效：character/priest/effect/animation/spearofvictory/charge1~3（蓄气）、spearstart（手中矛，280ms = ready 动作）、throweffect（出手）。
##       手中矛：spearstart 播完（ready 动作结束、开始蓄气）后循环 spearloop，蓄满换 spearfullcharge（均 3 帧 210ms 循环）；
##       出手时 throwspear（单帧 70ms，蓄满用 throwspearfullcharge）= throw 第 0 帧手里的矛。
## 估：飞行速度 SPEED、射程 RANGE（[static data] 的 2000 / 1000 含义不明）、出手高度。

const SPEED := 1000.0   # 估
const RANGE := 600.0    # 估
const SPAWN := Vector3(60, 0, 0)
const SPEAR_KEY := "spearofvictory_spear"

var _charge := 0.0


func setup() -> void:
	turn_on_start = true


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_charge = 0.0
	play("spearofvictoryready")
	owner.fx_once({"ani": fx_path("spearofvictory/spearstart")})
	owner.set_buff_fx("spearofvictory", {"loop": [{"ani": fx_path("spearofvictory/charge1")}, {"ani": fx_path("spearofvictory/charge2"), "back": true}]})


func on_update(dt: float) -> void:
	if phase == 0 and owner.ani.finished:
		var cap := prop(4, 0.3) * 1000.0
		if skill_key_held() and _charge < cap:
			_charge = minf(cap, _charge + dt)
			if _charge >= cap:
				owner.fx_once({"ani": fx_path("spearofvictory/charge3")})
				owner.set_buff_fx(SPEAR_KEY, {"loop": [{"ani": fx_path("spearofvictory/spearfullcharge")}]})
			return
		_throw()


func on_ani_end() -> void:
	if phase == 0:
		owner.ani.hold()   # 停在最后一帧，on_update 判断蓄气
		if not owner.buff_fx.has(SPEAR_KEY):
			owner.set_buff_fx(SPEAR_KEY, {"loop": [{"ani": fx_path("spearofvictory/spearloop")}]})
		return
	finish()


func _throw() -> void:
	phase = 1
	owner.clear_buff_fx("spearofvictory")
	owner.clear_buff_fx(SPEAR_KEY)
	play("spearofvictorythrow")
	owner.fx_once({"ani": fx_path("spearofvictory/throweffect")})
	var r := _charge / maxf(1.0, prop(4, 0.3) * 1000.0)
	var full := r >= 1.0
	owner.fx_once({"ani": fx_path("spearofvictory/throwspearfullcharge" if full else "spearofvictory/throwspear")})
	var pct := lerpf(prop(0, 106.0), prop(2, 151.0), r)
	var fixed := lerpf(prop(1, 104.0), prop(3, 151.0), r)
	var cap := int(prop(6, 16.0) if full else prop(5, 10.0))
	var p := spawn("po/spearofvictory", SPAWN, {"vel": Vector3(SPEED, 0, 0), "life_ms": RANGE / SPEED * 1000.0,
		"pct": pct, "fixed": fixed, "max_hits": 1,
		"motion": "po/animation/spearofvictory/spearfull" if full else "po/animation/spearofvictory/spear"})
	p.ani.loop = true
	p.vars["n"] = 0
	p.on_hit_cb = func(o, _t, _d):
		o.vars["n"] = int(o.vars["n"]) + 1
		if int(o.vars["n"]) >= cap:
			o.kill()
	var land := "landfull" if full else "land"
	p.on_end_cb = func(o):
		o.world.play_fx(po_fx("spearofvictory/" + land), o.pos, o.facing)


func on_end(_interrupted: bool) -> void:
	owner.clear_buff_fx("spearofvictory")
	owner.clear_buff_fx(SPEAR_KEY)
