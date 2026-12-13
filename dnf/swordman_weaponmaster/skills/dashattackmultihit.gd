extends DnfSkill
## 11 连突刺  指令：(前冲攻击中) X    决斗场 Lv10  CD 1s
## 数值：prop(0)+prop(1) = lv(0)%+lv(2) = 156% + 13（物理）  prop(2) = lv(1)×0.1 命中率 4.5%（未用）
## [static data] sd(0)=300 / sd(2)=500：推测为突刺前冲速度相关（估，未直接使用）
## ani：dashattackmultihit（第 1~7 帧攻击框，500ms）  atk：attackinfo/dashattackmultihit（推 250 浮空 200）
## obj：po/dashattackmultihitsub（镭射剑气）只在光剑精通生效时出现：物理攻击力 prop(9) = 27（原版说明无 %，固定伤害，走内核固定伤害通道：固定值 × 攻击力 / FIXED_ATK_DIV），
##      命中时 prop(4) = 50% 几率感电 prop(7) = 1 秒。
## 条件：前冲攻击（DASH_ATTACK）中按 X 预约，前冲攻击出现攻击框后（第 QUEUE_FRAME 帧起）接出突刺。
## 估：QUEUE_FRAME、前冲速度 THRUST_SPEED。

const QUEUE_FRAME := 3          # 估：前冲攻击第几帧之后可接
const THRUST_SPEED := 150.0     # 估：突刺时（攻击帧 1~5）向前滑行速度

var queued := false


func setup() -> void:
	usable_states = [DnfCharacter.State.DASH_ATTACK]


func trigger_priority() -> int:
	return 120


func want_trigger(inp: DnfInput) -> bool:
	if inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		queued = true
	return queued and owner.ani != null and owner.ani.index >= QUEUE_FRAME


func on_owner_state(state: int, _dt: float) -> void:
	if state != DnfCharacter.State.DASH_ATTACK:
		queued = false


func on_start() -> void:
	queued = false
	play("dashattackmultihit")
	set_attack("dashattackmultihit", prop(0, 156.0), prop(1, 13.0))
	owner.vel = Vector3.ZERO
	var lm: DnfSkill = owner.mastery("lightswordmastery")
	if lm != null:   # 光剑：镭射剑气
		spawn("po/dashattackmultihitsub", Vector3.ZERO, {"pct": 0.0, "fixed": lm.prop(9, 27.0), "follow_owner": true,
			"on_hit": func(_o, t, _d): lm.shock(t, lm.prop(4, 50.0), lm.prop(7, 1.0) * 1000.0)})


func on_update(_dt: float) -> void:
	var i: int = owner.ani.index
	owner.vel.x = THRUST_SPEED * owner.facing if i >= 1 and i <= 5 else 0.0
