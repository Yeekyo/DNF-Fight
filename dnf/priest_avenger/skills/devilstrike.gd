extends "res://dnf/priest_avenger/avenger_skill.gd"
## 123 恶魔之力（复仇者被动）  决斗场 Lv15
## skl：复仇者特有技能；使基本攻击产生变化，普通攻击或技能攻击时积攒恶魔能量。施放技能后可以按 Z、X、C 追加施放不同的
##      恶魔之力攻击，给予敌人暗属性魔法伤害；也可以连续按 X 按顺序施放。普通攻击、恶魔形态、施放[黑暗之触]时无法追加。
## 数值（决斗场 level row [30, 20, 20, 177, 118, 118]）：prop(0)=sd0 能量上限 150；prop(1)=lv0 Z 消耗 30；prop(2)=lv1 X / C 消耗 20；
##       prop(3)=lv3 Z 攻击力 177%；prop(4)=lv4 X 118%；prop(5)=lv5 C 118%。
## obj：devilstrike1 / 2 / 3（原版 passiveobject，basic motion = 恶魔影子 2_shadow_normal（带前后层光效），atk devilstrike1~3 暗属性魔法）。
##      对应关系（估）：Z → devilstrike1、X → devilstrike2、C → devilstrike3；连续按 X 依次 2 → 3 → 1。
## 实现：职业脚本在技能进行中每帧调用 try_follow()（估：技能结束后不能再追加，避免吞掉下一招的指令）；影子在自己身前生成、跟随朝向，独立攻击，不打断当前技能。
##   两次追加至少间隔 FOLLOW_GAP_MS（估）。普攻变化（avengerattack*）与能量积攒在职业脚本 priest_avenger.gd。

const FOLLOW_GAP_MS := 300.0
const NO_FOLLOW := ["ripper", "awakening"]
const NO_Z := ["spincutter"]      # 回旋飞镰：再按技能键是收回镰刀
const X_ORDER := [2, 3, 1]

var _last_ms := -1e9
var _x_i := 0


func try_follow() -> bool:
	var o = owner
	if o.demon != null:
		return false
	var cs = o.cur_skill
	if cs != null and (cs.key in NO_FOLLOW):
		return false
	if o.state != DnfCharacter.State.SKILL or cs == null or cs.t_ms < 150.0:
		return false   # 只在技能进行中追加；刚开始的 150ms 内的按键是放技能本身的指令
	if o.now_ms() - _last_ms < FOLLOW_GAP_MS:
		return false
	var kind := 0
	if o.inp.pressed(DnfInput.Key.ATTACK, 100.0):
		o.inp.consume(DnfInput.Key.ATTACK)
		kind = X_ORDER[_x_i % X_ORDER.size()]
	elif o.inp.pressed(DnfInput.Key.SKILL, 100.0) and (cs == null or not cs.key in NO_Z):
		o.inp.consume(DnfInput.Key.SKILL)
		kind = 1
	elif o.inp.pressed(DnfInput.Key.JUMP, 100.0):
		o.inp.consume(DnfInput.Key.JUMP)
		kind = 3
	if kind == 0:
		return false
	var cost := prop(1, 30.0) if kind == 1 else prop(2, 20.0)
	if not o.spend_devil(cost):
		return false
	_x_i = (X_ORDER.find(kind) + 1) % X_ORDER.size()
	_last_ms = o.now_ms()
	_shadow(kind)
	return true


func _shadow(kind: int) -> void:
	var pct := prop(3, 177.0) if kind == 1 else (prop(4, 118.0) if kind == 2 else prop(5, 118.0))
	var p := spawn_world("po/devilstrike%d" % kind, owner.pos, {"pct": pct, "max_hits": 1})
	p.facing = owner.facing
	if p.info != null:
		p.info.source = "devilstrike%d" % kind
