extends DnfSkill
## 70 武神步（散打觉醒被动，req 48）  决斗场 Lv1
## 原版说明：用助跑方式使自身的力量大幅度增加，且增加的数值与移动距离成正比，效果持续一定时间。
##   上下移动的距离将不计入力量增加值中，停止前冲时，增加的力量可以持续一定时间。
## 数值（[level property]）：prop(0) = lv(0) 每 100px 距离增加的力量 9   prop(1) = lv(0)×5 增加力量上限 45
##       prop(2) = lv(1)×0.001 增加效果持续时间 1.5 秒
## [static data] sd(0)=500：含义不明（估：可能是特效刷新间隔），未用。
## 实现：非技能状态每帧由内核调用 on_owner_state；处于前冲（State.DASH）时累计横向位移（只取 x，上下移动不计），
##   力量 = min(上限, floor(距离 / 100) × prop(0))，以 buff "powerupondash_str" 生效，前冲中每帧刷新持续时间，
##   停止前冲后再持续 prop(2) 秒（前冲攻击、技能中照常生效）。效果结束前再次前冲：在剩余力量上继续累计（估）。
## 力量换算成物攻 %：攻击力 ∝ 1 + 力量 / 250，基础力量 BASE_STAT（同嗜魂之手 grabblastblood.gd 的估法）。
## 特效（skl 预载 PowerUpOnDash/stem-back、stem-front）：character/fighter/effect/animation/powerupondash/
##   dashfloor（stem-back，脚下光圈 + 气流，画在身后）/ dashnormal（stem-front，前方气流）前冲中循环；
##   maintain（stem-back 光圈，250ms 渐隐循环）在力量加成生效期间常驻。估：三者的挂法（原版由程序播放，脚本里无引用）。

const BASE_STAT := 1000.0
const BUFF := "powerupondash_str"
const FX := "character/fighter/effect/animation/powerupondash/"

var _dist := 0.0          # 本次累计的横向距离（px）
var _last_x := 0.0
var _dashing := false


func on_owner_state(state: int, _dt: float) -> void:
	if state != DnfCharacter.State.DASH:
		if _dashing:
			_dashing = false
			owner.clear_buff_fx("powerupondash_dash")
		return
	var x: float = owner.pos.x
	if not _dashing:
		_dashing = true
		_last_x = x
		if not owner.status.has_buff(BUFF):
			_dist = 0.0   # 上次的加成已结束：从 0 开始累计
		owner.set_buff_fx("powerupondash_dash", {"loop": [{"ani": FX + "dashfloor.ani", "back": true},
			{"ani": FX + "dashnormal.ani"}]})
	_dist += absf(x - _last_x)
	_last_x = x
	_refresh()


## 当前力量加成（每满 100px 加一次，不超过上限）。
func str_add() -> float:
	return minf(prop(1, 45.0), floorf(_dist / 100.0) * prop(0, 9.0))


func _refresh() -> void:
	var s := str_add()
	if s <= 0.0:
		return
	var ms := prop(2, 1.5) * 1000.0
	var base := 1.0 + BASE_STAT / 250.0
	owner.status.add_buff(BUFF, ms, {"phys_atk_pct": s / 250.0 / base * 100.0})
	owner.status.set_buff_stacks(BUFF, int(s))
	if not owner.buff_fx.has("powerupondash"):
		owner.set_buff_fx("powerupondash", {"loop": [{"ani": FX + "maintain.ani", "back": true}]})
	# buff 到期后撤掉常驻特效（刷新时同 key 旧计时器会被立即执行：buff 仍在则不处理）
	var me = self
	owner.status.add_timer(ms + DnfConst.TICK_MS, func(): me._expire(), "powerupondash_fx")


func _expire() -> void:
	if owner == null or owner.status.has_buff(BUFF):
		return
	_dist = 0.0
	owner.clear_buff_fx("powerupondash")
