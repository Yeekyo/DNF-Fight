extends DnfSkill
## 85 魔狱血刹（觉醒）  指令：↑↑↓↓ + Z    Lv1  CD 140s  MP 900
## 数值（[level property]，类型 -2 = 固定伤害）：prop(0) = lv(11)×0.001 吸收血气时间 30 秒
##       prop(1)~prop(2) = lv(0)~lv(1) 血气之刃物理攻击力 30~89   prop(3)~prop(4) = lv(2)~lv(3) 多段物理攻击力 22~67
##       prop(5) = sd(16) 多段次数 20   prop(6)~prop(7) = lv(4)~lv(5) 爆炸物理攻击力 112~335
##       prop(8)~prop(9) = lv(6)~lv(7)×0.1 攻速 +0.4~2%   prop(10)~prop(11) = lv(8)~lv(9)×0.1 移速 +0.4~2%
##       prop(12) = lv(10) 强化特殊出血状态的攻击力 142
## 原版说明：发动后吸收敌人的血气并释放累积的血气力量，使敌人受到无属性的爆炸伤害。各项数值在“最小~最大”之间随吸收的血气量变化。
## ani：hellbenterfinish（18 帧 3040ms，第 3~5 帧血气之刃）  atk：attackinfo/hellbenterfinish（击倒，浮空 300）
## obj：po/hellbenterfinish（无 basic motion：appear1~5 出现（appear5 第 6 帧打击）→ loop1~3 循环（loop2 全程多段打击）
##      → disappear1/2 消失（disappear2 第 0 帧爆炸，etc attack info HellbenterFinishFinal：击倒推 200 浮空 300））
## 特效：character/swordman/effect/animation/hellbenter/（absorb 吸取、cast1/2 施放、blade 刀刃）
## 实现：血气量 f：施放时范围内出血的敌人越多越高——没有出血目标 f = BASE_F，每个出血目标 +BLEED_F（封顶 1）；
##       身体第 3~5 帧血气之刃 lerp(prop(1), prop(2), f)；第 6 帧在前方 OFFSET_X 生成血气物件：appear5 打击后转 loop2，
##       多段 prop(5) 次（间隔 MULTI_MS）lerp(prop(3), prop(4), f)，之后 disappear2 爆炸 lerp(prop(6), prop(7), f)；
##       自身攻速 / 移速 +lerp(...) 持续 prop(0) 秒（估：沿用吸收时间作为增益时间）。
## 未实现：“特殊出血状态”强化（prop(12)，需要专用出血状态）。
## 估：BASE_F / BLEED_F / OFFSET_X / MULTI_MS、物件阶段切换时长。

## 伤害单位：原版标为固定伤害（类型 -2），走内核固定伤害通道（固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）。
const BASE_F := 0.4
const BLEED_F := 0.6
const OFFSET_X := 160.0
const MULTI_MS := 90.0
const FX := "character/swordman/effect/animation/hellbenter/"

var _f := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_f = BASE_F
	if owner.world != null:
		for t in owner.world.enemies_of(owner):
			if t.status.has("bleeding") and absf(t.pos.x - owner.pos.x) <= 600.0:
				_f += BLEED_F
	_f = clampf(_f, 0.0, 1.0)
	play("hellbenterfinish")
	set_attack("attackinfo/hellbenterfinish", 0.0, lerpf(prop(1, 30.0), prop(2, 89.0), _f))
	for n in ["cast1", "cast2"]:   # 施放光也是左半张（-82~0）：同帧再生成一份左右镜像（一次性特效同时生成，天然同步）
		owner.fx_once({"ani": FX + n + ".ani"})
		owner.fx_once({"ani": FX + n + ".ani", "mirror": true})
	owner.fx_once({"ani": FX + "absorb.ani"})
	var ms := prop(0, 30.0) * 1000.0
	owner.status.add_buff("hellbenter", ms, {"attack_rate": 1.0 + lerpf(prop(8, 0.4), prop(9, 2.0), _f) / 100.0,
		"move_rate": 1.0 + lerpf(prop(10, 0.4), prop(11, 2.0), _f) / 100.0})


func on_frame(i: int, _f2: Dictionary) -> void:
	if i == 3:
		owner.fx_once({"ani": FX + "blade.ani"})
	if i == 6 and not vars.get("spawned", false):
		vars["spawned"] = true
		_spawn_blood()


func _spawn_blood() -> void:
	var me = self
	var o := spawn("po/hellbenterfinish", Vector3(OFFSET_X, 0, 0), {
		"motion": "po/animation/hellbenterfinish/appear5", "atk": "po/attackinfo/hellbenterfinish",
		"pct": 0.0, "fixed": lerpf(prop(3, 22.0), prop(4, 67.0), _f), "life_ms": 60000.0,
		"on_update": func(ob, _dt): me._blood_update(ob)})
	o.vars["stage"] = 0
	o.set_buff_fx("hb", {"start": [{"ani": "passiveobject/character/swordman/animation/hellbenterfinish/appear1.ani"},
		{"ani": "passiveobject/character/swordman/animation/hellbenterfinish/appear2.ani"}]})


func _blood_update(o) -> void:
	match int(o.vars.get("stage", 0)):
		0:
			if o.ani != null and o.ani.finished:
				o.vars["stage"] = 1
				o.vars["t"] = 0.0
				o.set_motion("po/animation/hellbenterfinish/loop2")
				# 血柱图 kaaa-d2、消失光柱 existence 都只有左半张（右边缘正好在锚点），原版数据里没有镜像图层，判断为程序补的另一半（估）：
				# 物件主动画同帧左右镜像再画一份（AniView._draw_mirror，与主体同步，之前用独立特效会慢一帧、最后一帧只剩一半）
				o.mirror_main = true
				o.info.power(0.0, lerpf(prop(3, 22.0), prop(4, 67.0), _f))
				o.hit_interval_ms = MULTI_MS
				o.max_hits = int(prop(5, 20.0))
				o.hit_count.clear()
				o.last_hit_ms.clear()
		1:
			o.vars["t"] = float(o.vars["t"]) + DnfConst.TICK_MS
			if float(o.vars["t"]) >= MULTI_MS * prop(5, 20.0) + 200.0:
				o.vars["stage"] = 2
				o.set_motion("po/animation/hellbenterfinish/disappear2", "po/attackinfo/hellbenterfinishfinal")
				o.info.power(0.0, lerpf(prop(6, 112.0), prop(7, 335.0), _f))
				o.info.source = key
				o.hit_interval_ms = 0.0
				o.max_hits = 1
				o.hit_count.clear()
				o.last_hit_ms.clear()
		2:
			if o.ani != null and o.ani.finished:
				o.kill()


func on_ani_end() -> void:
	finish()
