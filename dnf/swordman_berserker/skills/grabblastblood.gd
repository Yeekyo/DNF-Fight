extends DnfSkill
## 31 嗜魂之手  指令：→→ + Z    决斗场 Lv25  CD 6s  MP 125
## 数值：prop(0) = lv(0) 物理攻击力 165（类型 -2 = 固定伤害）   prop(1) = lv(1) 喷发时物理攻击力 241（固定）
##       prop(2) = lv(2)×0.001 增加力量持续 10 秒   prop(3) = lv(3) 增加力量 116
##       抓取出血状态的敌人时：prop(4) = lv(4) 物理攻击力 159（固定，追加）   prop(5) = lv(5)×0.001 增加力量持续 20 秒
##       prop(6) = sd(3)：地下城 4 / 决斗场 2，估为吸取段数（录像里吸取期间同一数字连跳多次）
## [static data] sd(0)=1200 / sd(1)=500 / sd(2)=600：估为 吸取 / 停顿 / 喷发前 时间（ms）。录像（狂战士.mp4 121~123.3s）
##       从抓中到喷发约 2.3 秒 = 三者之和，所以抓中后保持 sd(0)+sd(1)+sd(2) 再喷发；吸取的 sd(3) 段在 sd(0) 内平均分布。
## [shake screen] 2, 400：震屏强度 2、400ms（喷发时，时机估）。
##
## 只用嗜魂之手自己的原版素材（2026-12-14 逐项对照原版收紧）：
##   ani：grab（17 帧 640ms，第 7~15 帧抓取判定框，第 16 帧延迟 0 = 程序控制的保持帧；无 als）
##   atk：attackinfo/grab（抓取判定）、attackinfo/grabblastblood（吸取：无反应、硬直 −1000）
##   obj：po/grabblastblood（吸取：impact-normal 6×80 打击帧 + [etc motion] impact-dodge / blood-normal / blood-dodge 成对层）
##        po/grabblastbloodbig（喷发：同上 + blood 大血雾，atk 击倒推 500 浮空 100）
##   effect：character/swordman/effect/animation/grabblastblood.ani（吸血血雾 blood-dodge 12 帧 650ms，与 po/grabblastblood
##        的血雾层同图同锚点，是更长的版本；原版由程序播放，抓中时在吸取位置播一次，时机估）
##   不用：effect/grabblastbloodex/*、po/grabblastbloodex、attackinfo/grabblastbloodex——属于后期强化技能 grabblastbloodex.skl
##        （职业数据里与 ChargeCrashEx 等后期攻击信息列在一起，物件附加层还是青少年版），之前借来做的空抓 / 抓中血球、
##        出血目标专用喷发都已去掉。原版没有空抓特效数据，空抓时没有特效。
## 行为：抓取前方一名敌人（抓中处播吸血血雾）→ 吸取 sd(3) 段（po/grabblastblood 在手前打击被抓目标，
##       合计 prop(0)，出血目标合计追加 prop(4)；估：按段平分，保持原来的总伤害）
##       → 喷发（放开目标，以 po/attackinfo/grabblastbloodbig 结算 prop(1)，同时生成喷发特效物件、震屏）→ 自身力量 +prop(3)
##       （出血目标持续 prop(5) 秒，否则 prop(2) 秒）。
## 力量换算成物攻 %：攻击力 ∝ 1 + 力量 / 250，基础力量 BASE_STAT（同卡赞的估法）。血之狂暴中攻击力 +10%、冷却 −1 秒（职业脚本）。
## 估：HOLD（被抓目标位置）、BASE_STAT、三段时间的分配、吸取伤害按段平分、血雾与震屏的时机。

## 伤害单位：原版标为固定伤害（类型 -2），走内核固定伤害通道（固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）。
const BASE_STAT := 1000.0
const HOLD := Vector3(45, 0, 20)
const DRAIN_FX := "character/swordman/effect/animation/grabblastblood.ani"
const SHAKE := Vector2(2, 400)   # 原版 grabblastblood.skl [shake screen]
const PO_ANI := "passiveobject/character/swordman/animation/"

var _target = null


func setup() -> void:
	auto_shake = false   # 震屏在喷发时（_blast），不用内核的“首次命中”
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


func on_start() -> void:
	_target = null
	owner.vel = Vector3.ZERO
	play("grab")
	set_attack("attackinfo/grab", 0.0)


func on_update(_dt: float) -> void:
	if phase == 0:
		var i: int = owner.ani.index
		if i >= 7 and i <= 15:
			var t = owner.find_grab_target()
			if t != null and owner.grab(t):
				_target = t
				phase = 1
				t_ms = 0.0
				owner.cur_atk = null
				owner.hold_target(t, HOLD)
				vars["bleeding"] = t.status.has("bleeding")
				vars["drains"] = 0
				owner.fx_once({"ani": DRAIN_FX, "dx": HOLD.x})   # 吸血血雾：与 po/grabblastblood 同锚点
	elif phase == 1 and _target != null:
		owner.hold_target(_target, HOLD)
		var n := _drain_count()
		var done: int = vars.get("drains", 0)
		if done < n and t_ms >= sd(0, 1200.0) * done / n:
			vars["drains"] = done + 1
			_drain(n)
		if t_ms >= sd(0, 1200.0) + sd(1, 500.0) + sd(2, 600.0):
			_blast()


func _drain_count() -> int:
	return maxi(1, int(sd(3, 2.0)))


func _drain(n: int) -> void:
	var bleeding: bool = vars.get("bleeding", false)
	var p := spawn("po/grabblastblood", Vector3(HOLD.x, 0, 0), {"motion": "po/animation/grabblastblood1",
		"atk": "attackinfo/grabblastblood",
		"pct": 0.0, "fixed": (prop(0, 165.0) + (prop(4, 159.0) if bleeding else 0.0)) / n, "max_hits": 1})
	_layer(p, "grabblastblood", 4)


## 原版物件 basic motion + [etc motion] 是成对的普通层 / 发光层（impact-normal/dodge、blood-normal/dodge，位置相同、时长相近），
## 同时叠加播放；之前只播了 basic motion（无发光的冲击），手前的冲击光和血雾都没有。其余几段作为一次性特效叠在物件上。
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
	var fx := spawn("po/grabblastbloodbig", Vector3(HOLD.x, 0, 0))
	fx.info = null   # 喷发伤害已在放开时结算，物件只是画面
	_layer(fx, "grabblastbloodbig", 6)
	if owner.world != null:
		owner.world.request_shake(SHAKE.x, SHAKE.y)
	var str_add := prop(3, 116.0)
	var base := 1.0 + BASE_STAT / 250.0
	var ms := (prop(5, 20.0) if bleeding else prop(2, 10.0)) * 1000.0
	owner.status.add_buff("grabblastblood_str", ms, {"phys_atk_pct": str_add / 250.0 / base * 100.0})
	finish()


func on_ani_end() -> void:
	if phase == 0:
		finish()   # 没抓到：原版没有空抓特效
	# 抓中后停在 grab 最后一帧（第 16 帧延迟 0 = 保持帧），等吸取结束由 on_update 喷发
