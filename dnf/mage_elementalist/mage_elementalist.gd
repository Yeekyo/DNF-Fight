extends DnfCharacter
## 元素师（女魔法师 growtype 1，武器魔杖 rod，觉醒：大魔导师）职业脚本。
##
## 普攻：chr [attack motion] attack1~3 = 魔杖挥击 3 段（物理，atk damage_bonus -25/-5/+40，第 2 段挑起、第 3 段击倒），
##       用公共内核的连段逻辑即可。魔法星弹是单独的主动技能（无指令，快捷栏释放），普攻本身不发射魔法弹。
## 跳攻：jumpattack.ani（魔杖下劈，3 帧都有攻击框，atk 击倒），公共逻辑。
## 跑攻：dashattack.ani 共 5 帧，第 3 帧（index 3）是 delay=10000 的“保持帧”——原版由程序控制：
##       角色持杖向前滑行，滑行速度衰减到很小（或滑行时间到）才进入收招帧。公共内核没有处理这个保持帧，
##       导致跑攻 10 秒才结束（smoke “dash attack did not end”）。这里覆写：进入攻击帧(index 2)时给一个前冲速度，
##       保持帧在速度衰减到 DASH_ATK_END_VX 以下或保持超过 DASH_ATK_HOLD_MAX_MS 时跳到收招帧。
##
## 移动施法受伤增加、魔法护盾 MP 抵伤：见 moveoncast.gd / aurashield.gd 的受击前钩子。

const DASH_ATK_VX := 420.0          # 估：跑攻攻击帧开始时的前冲速度 px/s（之后按地面摩擦衰减）
const DASH_ATK_END_VX := 60.0       # 估：速度低于此值结束保持帧
const DASH_ATK_HOLD_MAX_MS := 350.0 # 估：保持帧最长时间

var _dash_hold_ms := 0.0


func start_dash_attack() -> void:
	super.start_dash_attack()
	_dash_hold_ms = 0.0


func _on_frame(i: int) -> void:
	super._on_frame(i)
	if state == State.DASH_ATTACK and ani != null and i == 2:
		vel.x = facing * DASH_ATK_VX


func _update_state(dt: float) -> void:
	super._update_state(dt)
	if state != State.DASH_ATTACK or ani == null:
		return
	var h := ani.find_hold_frame(0)
	if h >= 0 and ani.index == h:
		_dash_hold_ms += dt
		if absf(vel.x) < DASH_ATK_END_VX or _dash_hold_ms >= DASH_ATK_HOLD_MAX_MS:
			ani.set_frame(h + 1)

