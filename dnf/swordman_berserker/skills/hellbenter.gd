extends DnfSkill
## 85 魔狱血刹（觉醒）  指令：↑↑↓↓ + Z    Lv1  CD 140s  MP 900
## 数值（[level property]，类型 -2 = 固定伤害）：prop(0) = lv(11)×0.001 吸收血气时间 30 秒
##       prop(1)~prop(2) = lv(0)~lv(1) 血气之刃物理攻击力 30~89   prop(3)~prop(4) = lv(2)~lv(3) 多段物理攻击力 22~67
##       prop(5) = sd(16) 多段次数 20   prop(6)~prop(7) = lv(4)~lv(5) 爆炸物理攻击力 112~335
##       prop(8)~prop(9) = lv(6)~lv(7)×0.1 攻速 +0.4~2%   prop(10)~prop(11) = lv(8)~lv(9)×0.1 移速 +0.4~2%
##       prop(12) = lv(10) 强化特殊出血状态的攻击力 142
##       lv(12)=500 / lv(13)=25 / lv(14)=1000：说明里没有，估为 吸收间隔 ms / 每次吸收量 / 血气上限（40 次命中攒满）
## 原版说明（skl [explain]）：发动后吸收敌人的血气并释放累积的血气力量。技能施放状态下增加攻速、移速；攻击敌人时吸收血气，
##   进一步增加攻速、移速，并增加血气之刃的体积；累积的血气达到最大值后可以发出最强威力的攻击。
##   吸收血气时 [血之狂暴] 普攻 100% 使敌人进入特殊出血状态。各项数值在“最小~最大”之间随吸收的血气量变化。
## 两段式（对照 技能展示.mp4：4.0s 第一段、28.1s 第二段，在 30 秒内）：
##   第一段（施放）：buff 动作 summon2；魔剑飞入（sword2 剑影 + cast1/cast2 放射光），之后常驻：头顶“杀”字（buffmark）、
##     身后悬浮魔剑（sword1 停在最后一帧）与剑下的血气之刃（blade，随血气放大）；攒满时 completesword + completeflash。
##     持续 prop(0) 秒，攻速 / 移速 +lerp(min, max, 血气)。命中敌人时吸收血气（敌人身上出现血斑 bleeding1/2，魔剑处 absorb）。
##   第二段（吸收中再按一次，或时间到后可行动时自动）：hellbenterfinish 身体动作 + finish1~3 斩击光，第 3~5 帧血气之刃，
##     第 6 帧在脚下生成 po/hellbenterfinish：appear（约 1.7s，appear5 第 1680ms 打击）→ loop 火柱多段 prop(5) 次
##     → disappear 爆炸。图层见 data/obj_overlays.json。伤害按血气插值。冷却从第二段开始算。
## 吸收血气的光球：每次吸收从被吸敌人身体中部飞出一颗只显示的光球（程序物件，不参与判定），每帧重新瞄准施放者身后的魔剑，
##   到达后消失、魔剑处播 absorb。外观 = ballhead（energy 光点）+ balltail（energy 短尾，贴在光点后方）
##   + balltail1~4（sword_light_tail 染红，由大到小）沿飞行反方向依次排开成渐细的尾巴。
##   素材核对：balltail1~4 四个都是单帧、锚点相同、只是光斑由大到小（18×15 → 18×9），判断为原版程序沿路径摆放的尾迹；
##   (tn) 版本是青少年版，不用。
## 特殊出血（原版说明：吸收血气时血之狂暴普攻 100% 使敌人进入特殊出血；最后一击命中特殊出血的敌人时强化特殊出血，
##   强化的重叠数 = 爆炸时多段攻击的次数）：吸收中血之狂暴普攻造成的出血使目标获得“特殊出血”标记（减益 hb_special，
##   frenzy.on_basic_hit → mark_special），头顶显示原版 targetmark（sim2 标记，targetmark1 出现 → targetmark3 循环）。
##   标记持续到吸收结束 + SPECIAL_EXTRA_MS（终结释放约 1.7s 裂地 + 4s 火柱；决斗场出血只有 3 秒，跟出血走会在爆炸前消失，
##   强化永远触发不了）。终结物件记下每个目标吃到的多段次数，最后爆炸命中带标记的目标时追加出血：固定伤害 prop(12) × 段数
##   （整段总伤害，走持续伤害通道），持续时间取血之狂暴出血时间，随后撤掉标记（估：数值口径、标记时长、标记高度）。
## 估：吸收数值（lv(12)~lv(14) 的含义）、魔剑 / “杀”字位置、血气之刃放大倍率、
##     MULTI_MS（录像火柱约 4 秒 / 20 段）、到期自动释放、吸收中再施放不耗 MP。

## 伤害单位：原版标为固定伤害（类型 -2），走内核固定伤害通道（固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）。
## 火柱生成在刀砍下的位置：hellbenterfinish 第 3~5 帧太刀图层为空，挥刀画面是程序叠加的 finish1~3——
## 斩击刀光 slash 第 5~6 帧落在前方 x≈100~500（中心约 320）、砸地冲击 impact 中心约 350，
## 身体第 5 帧贴地攻击框 x 118~492（中心 305）。取攻击框中心（之前误按录像放在脚下，刀和火柱错开）。
const OFFSET_X := 305.0
const MULTI_MS := 200.0
const SWORD_AT := Vector2(-45, 70)     # 估：魔剑锚点（剑柄处）相对脚底：身后 45、高 70（录像里剑下火球在腰间、剑身过头顶）
const MARK_DY := 105.0                 # 估：“杀”字锚点高度（图在锚点上方 9~79px，录像里在头顶）
const BLADE_MAX_SCALE := 1.6           # 估：血气攒满时血气之刃放大倍率
const FX := "character/swordman/effect/animation/hellbenter/"
const MARK_TARGET_DY := 100.0   # 估：特殊出血标记在目标头顶的高度（图在锚点上方 6~53px）
const SPECIAL_EXTRA_MS := 8000.0   # 估：吸收结束后特殊出血标记再保留的时间（覆盖终结释放到爆炸）
const BALL_Z := 60.0                   # 估：光球起点高度（被吸敌人身体中部，和 bleeding 同高）
const BALL_SPEED := 520.0              # 估：光球飞行速度 px/s
const BALL_LIFE_MS := 3000.0           # 安全上限：追不上（施放者高速移动）时到时消失
const TAIL_GAP := 8.0                  # 估：尾巴各段间距 px（balltail1~4 依次往后排）

var absorbing := false
var blood := 0.0          # 0~1
var _last_absorb := -1e9
var _expired := false
var _blade_step := -1
var _f := 0.0             # 第二段施放时锁定的血气量


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


# ------------------------------------------------------------------ 两段式的施放条件
## 吸收中：再次施放（第二段）不看冷却，不耗 MP。
func can_use() -> bool:
	if absorbing:
		if owner.state == DnfCharacter.State.SKILL:
			return owner.cur_skill != null and owner.cur_skill != self and owner.cur_skill.can_be_canceled_by(self)
		return owner.state in usable_states
	return super.can_use()


func mp_cost() -> float:
	return 0.0 if absorbing else super.mp_cost()


## 冷却从第二段开始（第一段不进冷却，第二段需要可用）。
func start_cooldown(ms := -1.0) -> void:
	if absorbing:
		super.start_cooldown(ms)


func on_start() -> void:
	owner.vel = Vector3.ZERO
	if absorbing:
		_start_finish()
	else:
		phase = 10
		play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if phase == 10:
		if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("done", false):
			vars["done"] = true
			_begin_absorb()
		return
	if i == 3:
		owner.fx_once({"ani": FX + "blade.ani", "scale": _blade_scale(_f)})
	if i == 6 and not vars.get("spawned", false):
		vars["spawned"] = true
		_spawn_blood()


func on_ani_end() -> void:
	finish()


# ------------------------------------------------------------------ 第一段：吸收血气
func _begin_absorb() -> void:
	absorbing = true
	_expired = false
	blood = 0.0
	_last_absorb = -1e9
	_blade_step = -1
	owner.fx_once({"ani": FX + "sword2.ani", "dx": SWORD_AT.x, "dy": SWORD_AT.y, "back": true})
	for n in ["cast1", "cast2"]:   # 施放光是左半张（-82~0）：同帧再生成一份左右镜像
		owner.fx_once({"ani": FX + n + ".ani"})
		owner.fx_once({"ani": FX + n + ".ani", "mirror": true})
	owner.set_buff_fx("hellbenter", {
		"start": [{"ani": FX + "buffmark1.ani", "dy": MARK_DY},
			{"ani": FX + "sword1.ani", "dx": SWORD_AT.x, "dy": SWORD_AT.y, "back": true, "hold": true}],
		"loop": [{"ani": FX + "buffmark3.ani", "dy": MARK_DY}]})
	_refresh(prop(0, 30.0) * 1000.0)
	var me = self
	owner.status.add_timer(prop(0, 30.0) * 1000.0, func(): me._expire(), "hellbenter_absorb")


## 攻速 / 移速增益与血气之刃大小按当前血气刷新（ms = 剩余时间）。
func _refresh(ms: float) -> void:
	owner.status.add_buff("hellbenter", ms, {
		"attack_rate": 1.0 + lerpf(prop(8, 0.4), prop(9, 2.0), blood) / 100.0,
		"move_rate": 1.0 + lerpf(prop(10, 0.4), prop(11, 2.0), blood) / 100.0})
	var step := int(floor(blood * 4.0))   # 分 5 档放大，避免每次吸收都重播循环特效
	if step != _blade_step:
		_blade_step = step
		owner.set_buff_fx("hellbenter_blade", {"loop": [{"ani": FX + "blade.ani", "dx": SWORD_AT.x, "dy": SWORD_AT.y,
			"back": true, "scale": _blade_scale(blood)}]})


func _blade_scale(f: float) -> float:
	return lerpf(1.0, BLADE_MAX_SCALE, f)


## 职业脚本转发：本人（含召唤物 / 投射物）命中敌人。间隔 lv(12) 内只吸一次。
func on_owner_hit(target) -> void:
	if not absorbing or _expired or owner.world == null or target == null or target == owner:
		return
	var now: float = owner.world.now_ms
	if now - _last_absorb < lv(12, 500.0):
		return
	_last_absorb = now
	var was_full := blood >= 1.0
	blood = minf(1.0, blood + lv(13, 25.0) / maxf(1.0, lv(14, 1000.0)))
	if target.has_method("fx_once"):
		target.fx_once({"ani": FX + "bleeding1.ani", "dy": 60.0})
		target.fx_once({"ani": FX + "bleeding2.ani", "dy": 60.0})
	_spawn_ball(target)   # 魔剑处的 absorb 在光球到达时播放
	var left := float(owner.status.buffs.get("hellbenter", {}).get("ms", 0.0))
	_refresh(left)
	if blood >= 1.0 and not was_full:
		_complete_fx()


# ------------------------------------------------------------------ 吸收光球（只影响画面）
## 魔剑在世界里的当前位置（施放者会移动 / 转身）。
func _sword_world() -> Vector3:
	return owner.pos + Vector3(SWORD_AT.x * owner.facing, 0.0, SWORD_AT.y)


func _spawn_ball(target) -> void:
	var at: Vector3 = target.pos + Vector3(0.0, 0.0, BALL_Z)
	var off := Vector3((at.x - owner.pos.x) * owner.facing, at.y - owner.pos.y, at.z)
	var me = self
	var o := spawn("", off, {"life_ms": BALL_LIFE_MS, "on_update": func(ob, dt): me._ball_update(ob, dt)})
	o.info = null   # 只显示，不参与判定
	_ball_fx(o, Vector2(float(owner.pos.x - at.x), 0.0))


## 每帧重新瞄准魔剑当前位置，按 BALL_SPEED 移动；到达后消失、魔剑处播 absorb。
func _ball_update(o, dt: float) -> void:
	if owner == null or not is_instance_valid(owner):
		o.kill()
		return
	var goal: Vector3 = _sword_world()
	var d: Vector3 = goal - o.pos
	var step: float = BALL_SPEED * dt / 1000.0
	if d.length() <= step:
		o.pos = goal
		o.kill()
		if absorbing:
			owner.fx_once({"ani": FX + "absorb.ani", "dx": SWORD_AT.x, "dy": SWORD_AT.y, "back": true})
		return
	o.pos += d.normalized() * step
	_ball_fx(o, Vector2(d.x, d.y - d.z))   # 屏幕上的飞行方向（纵深 y 与高度 z 合成屏幕竖直方向）


## 光球外观：光点 + 短尾朝飞行方向（facing 按水平方向翻转），balltail1~4 沿飞行反方向排开。
## 偏移取整后与上一帧相同则不改 spec（BuffFx 比较 spec，不同才重建图层）。
func _ball_fx(o, dir: Vector2) -> void:
	if dir.length_squared() < 0.01:
		return
	var n: Vector2 = dir.normalized()
	o.facing = 1 if n.x >= 0.0 else -1
	var es: Array = [{"ani": FX + "ballhead.ani"}, {"ani": FX + "balltail.ani"}]
	for i in 4:
		var k: float = TAIL_GAP * float(i + 1)
		# dx 随朝向镜像（正 = 前方），dy 为抬高（屏幕向上为正）
		es.append({"ani": FX + "balltail%d.ani" % (i + 1), "back": true,
			"dx": float(roundi(-absf(n.x) * k)), "dy": float(roundi(n.y * k))})
	var spec := {"loop": es}
	if o.buff_fx.get("ball", {}) != spec:
		o.set_buff_fx("ball", spec)


## 血气攒满：魔剑完全体光效（completesword1/2 → 3 循环）+ 闪光，叠在常驻魔剑上（单独的 key，不重播魔剑飞入）。
func _complete_fx() -> void:
	owner.fx_once({"ani": FX + "completeflash1.ani", "dx": SWORD_AT.x, "dy": SWORD_AT.y})
	owner.fx_once({"ani": FX + "completeflash2.ani", "dx": SWORD_AT.x, "dy": SWORD_AT.y})
	owner.set_buff_fx("hellbenter_complete", {
		"start": [{"ani": FX + "completesword1.ani", "dx": SWORD_AT.x, "dy": SWORD_AT.y, "back": true},
			{"ani": FX + "completesword2.ani", "dx": SWORD_AT.x, "dy": SWORD_AT.y, "back": true}],
		"loop": [{"ani": FX + "completesword3.ani", "dx": SWORD_AT.x, "dy": SWORD_AT.y, "back": true}]})


## 吸收时间到：可行动时自动释放第二段（on_owner_state）；增益随之结束。
func _expire() -> void:
	if absorbing:
		_expired = true
		owner.status.remove_buff("hellbenter")


func on_owner_state(state: int, _dt_ms: float) -> void:
	if absorbing and _expired and state in usable_states:
		owner.cast(id, true)


func _end_absorb() -> void:
	absorbing = false
	_expired = false
	owner.status.remove_buff("hellbenter")
	owner.clear_buff_fx("hellbenter")
	owner.clear_buff_fx("hellbenter_blade")
	owner.clear_buff_fx("hellbenter_complete")
	for t in owner.status.timers.duplicate():   # 提前释放：撤掉到期计时器
		if t["key"] == "hellbenter_absorb":
			owner.status.timers.erase(t)


# ------------------------------------------------------------------ 第二段：释放
func _start_finish() -> void:
	_f = blood            # 冷却已由 start_skill → start_cooldown 开始（当时 absorbing 仍为 true）
	_end_absorb()
	phase = 0
	play("hellbenterfinish")
	set_attack("attackinfo/hellbenterfinish", 0.0, lerpf(prop(1, 30.0), prop(2, 89.0), _f))
	for n in ["finish1", "finish2", "finish3"]:
		owner.fx_once({"ani": FX + n + ".ani"})


func _spawn_blood() -> void:
	var me = self
	var o := spawn("po/hellbenterfinish", Vector3(OFFSET_X, 0, 0), {
		"motion": "po/animation/hellbenterfinish/appear5", "atk": "po/attackinfo/hellbenterfinish",
		"pct": 0.0, "fixed": lerpf(prop(3, 22.0), prop(4, 67.0), _f), "life_ms": 60000.0,
		"on_update": func(ob, _dt): me._blood_update(ob)})
	o.vars["stage"] = 0


func _blood_update(o) -> void:
	match int(o.vars.get("stage", 0)):
		0:
			if o.ani != null and o.ani.finished:
				o.vars["stage"] = 1
				o.vars["t"] = 0.0
				o.set_motion("po/animation/hellbenterfinish/loop2")
				# 发光层 kaaa-d2、消失光柱 existence 都只有左半张（右边缘正好在锚点），判断为程序补的另一半（估）：
				# 物件主动画同帧左右镜像再画一份（AniView._draw_mirror）；普通火焰层 loop1/loop3 是整张，作为叠加层不镜像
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
				o.vars["multi"] = o.hit_count.duplicate()   # 每个目标吃到的多段次数 → 强化特殊出血的重叠数
				var me = self
				o.on_hit_cb = func(ob, t, _dmg): me._final_hit(ob, t)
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


# ------------------------------------------------------------------ 特殊出血
## 血之狂暴普攻（吸收血气中）造成出血后调用：目标获得特殊出血标记（减益）并在头顶显示，标记到期撤掉。
func mark_special(target) -> void:
	if target == null or not is_instance_valid(target) or not target.has_method("set_buff_fx"):
		return
	var left := float(owner.status.buffs.get("hellbenter", {}).get("ms", 0.0))
	var ms := left + SPECIAL_EXTRA_MS
	var was := is_special(target)
	target.status.add_buff("hb_special", ms, {}, true)
	var t = target
	target.status.add_timer(ms, func(): if is_instance_valid(t) and not t.status.has_buff("hb_special"): t.clear_buff_fx("hb_special"),
		"hb_special_fx")
	if not was:
		target.set_buff_fx("hb_special", {"start": [{"ani": FX + "targetmark1.ani", "dy": MARK_TARGET_DY}],
			"loop": [{"ani": FX + "targetmark3.ani", "dy": MARK_TARGET_DY}]})


static func is_special(target) -> bool:
	return target != null and is_instance_valid(target) and target.status.has_buff("hb_special")


## 终结爆炸命中：目标处于特殊出血时，按多段命中次数强化（追加出血）。
func _final_hit(o, t) -> void:
	if not is_special(t):
		return
	var n: int = int(o.vars.get("multi", {}).get(t.get_instance_id(), 0))
	if n <= 0:
		return
	var fr = owner.skill("frenzy")
	var ms: float = fr.prop(6, 3.0) * 1000.0 if fr != null else 3000.0
	t.apply_status("bleeding", ms, {"dmg": prop(12, 142.0) * n}, owner)
	t.status.remove_buff("hb_special")
	t.clear_buff_fx("hb_special")
	t.fx_once({"ani": FX + "bleeding1.ani", "dy": 60.0})
	t.fx_once({"ani": FX + "bleeding2.ani", "dy": 60.0})
