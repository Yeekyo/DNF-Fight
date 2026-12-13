extends DnfSkill
## 31 嗜魂之手  指令：→→ + Z    决斗场 Lv25  CD 6s  MP 125
## 数值：prop(0) = lv(0) 物理攻击力 165（类型 -2 = 固定伤害）   prop(1) = lv(1) 喷发时物理攻击力 241（固定）
##       prop(2) = lv(2)×0.001 增加力量持续 10 秒   prop(3) = lv(3) 增加力量 116
##       抓取出血状态的敌人时：prop(4) = lv(4) 物理攻击力 159（固定，追加）   prop(5) = lv(5)×0.001 增加力量持续 20 秒
##       prop(6) = sd(3) = 2（用途不明，未用）
## [static data] sd(0)=1200 / sd(1)=500 / sd(2)=600：估为抓取保持 / 吸取 / 喷发时间（ms），只用 sd(2) 作吸取时长
## ani：grab（17 帧 640ms，第 7~15 帧抓取判定框）  atk：attackinfo/grab（抓取判定）、grabblastblood（吸取，硬直 −1000）、
##      grabblastbloodex（出血目标）  obj：po/grabblastblood（吸取血气，第 0~5 帧打击）、po/grabblastbloodbig（喷发，击倒推 500）、
##      po/grabblastbloodex（出血目标的喷发）
## 行为：抓取前方一名敌人 → 吸取（po/grabblastblood 在手前打击被抓目标 prop(0)%，出血目标追加 prop(4)%）
##       → 喷发（放开目标，以 po/attackinfo/grabblastbloodbig 结算 prop(1)%，同时生成喷发特效物件）→ 自身力量 +prop(3)。
## 力量换算成物攻 %：攻击力 ∝ 1 + 力量 / 250，基础力量 BASE_STAT（同卡赞的估法）。血之狂暴中攻击力 +10%、冷却 −1 秒（职业脚本）。
## 估：HOLD（被抓目标位置）、BASE_STAT、出血目标喷发改用 grabblastbloodex 物件。

## 伤害单位：原版标为固定伤害（类型 -2），走内核固定伤害通道（固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）。
const BASE_STAT := 1000.0
const HOLD := Vector3(45, 0, 20)

var _target = null


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


func on_start() -> void:
	_target = null
	owner.vel = Vector3.ZERO
	play("grab")
	set_attack("attackinfo/grab", 0.0)


func on_update(_dt: float) -> void:
	if phase == 0:
		var i: int = owner.ani.index
		if i > 15:
			_whiff_fx()
		if i >= 7 and i <= 15:
			var t = owner.find_grab_target()
			if t != null and owner.grab(t):
				_target = t
				phase = 1
				t_ms = 0.0
				owner.cur_atk = null
				owner.hold_target(t, HOLD)
				_drain()
	elif phase == 1 and _target != null:
		owner.hold_target(_target, HOLD)
		if t_ms >= sd(2, 600.0):
			_blast()


func _drain() -> void:
	var bleeding: bool = _target.status.has("bleeding")
	var p := spawn("po/grabblastblood", Vector3(HOLD.x, 0, 0), {"motion": "po/animation/grabblastblood1",
		"atk": "attackinfo/grabblastbloodex" if bleeding else "attackinfo/grabblastblood",
		"pct": 0.0, "fixed": prop(0, 165.0) + (prop(4, 159.0) if bleeding else 0.0), "max_hits": 1})
	_layer(p, "grabblastblood", 4)
	vars["bleeding"] = bleeding


## 原版物件 basic motion + [etc motion] 是成对的普通层 / 发光层（impact-normal/dodge、blood-normal/dodge，位置相同、时长相近），
## 同时叠加播放；之前只播了 basic motion（无发光的冲击），手前的冲击光和血雾都没有。其余几段作为一次性特效叠在物件上。
const PO_ANI := "passiveobject/character/swordman/animation/"


func _layer(o, base: String, n: int) -> void:
	for i in range(2, n + 1):
		o.fx_once({"ani": PO_ANI + "%s%d.ani" % [base, i]})


func _blast() -> void:
	phase = 2
	var t = _target
	_target = null
	var bleeding: bool = vars.get("bleeding", false)
	var info := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/grabblastbloodbig")
	info.power(0.0, prop(1, 241.0))
	info.source = key
	info.is_grab = true
	info.ignore_super_armor = true
	owner.release_target(t, info)
	var fx := spawn("po/grabblastbloodex" if bleeding else "po/grabblastbloodbig", Vector3(HOLD.x, 0, 0))
	fx.info = null   # 喷发伤害已在放开时结算，物件只是画面
	if not bleeding:   # grabblastbloodex 的 etc motion 是青少年版（替换用），不叠加
		_layer(fx, "grabblastbloodbig", 6)
	var str_add := prop(3, 116.0)
	var base := 1.0 + BASE_STAT / 250.0
	var ms := (prop(5, 20.0) if bleeding else prop(2, 10.0)) * 1000.0
	owner.status.add_buff("grabblastblood_str", ms, {"phys_atk_pct": str_add / 250.0 / base * 100.0})
	finish()


## 没抓到：手前出现血色光圈 + 向内聚拢的血气粒子（原版 effect/animation/grabblastbloodex/drain_blood_normal、cast1、cast2，
## 原版由程序播放、脚本里没有引用；用户确认原版空抓时有光圈。触发时机与位置为估：抓取窗口结束时、手前 WHIFF_AT）。
const WHIFF_FX := "character/swordman/effect/animation/grabblastbloodex/"
const WHIFF_AT := Vector2(45, 80)   # 估：相对脚底，前方 45、高 80 = 伸出的爪子处（离线对照 grab 第 13 帧）


func _whiff_fx() -> void:
	if vars.get("whiff_fx", false):
		return
	vars["whiff_fx"] = true
	for n in ["cast1", "cast2", "drain_blood_normal"]:
		owner.fx_once({"ani": WHIFF_FX + n + ".ani", "dx": WHIFF_AT.x, "dy": WHIFF_AT.y})


func on_ani_end() -> void:
	if phase == 0:
		_whiff_fx()
		finish()   # 没抓到
	elif phase == 1 and _target != null:
		_blast()
