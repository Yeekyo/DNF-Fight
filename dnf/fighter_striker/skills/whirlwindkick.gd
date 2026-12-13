extends DnfSkill
## 58 旋风腿  指令：←↓→ + C  决斗场 Lv10，CD 10s
## 数值：prop(0)=lv(0) 物理攻击力%（78%）  prop(1)=lv(1) 攻击次数（4）
## [static data] [250, 50, 100]：推测 sd(0)=250 前进速度 px/s（估，按此使用），其余未用。
## ani：animation/whirlwindkick（.[pvp] 版：4 帧×80ms，全帧攻击框，前后 150px 宽）—— 播放 prop(1) 遍，每遍一次判定。
## atk：attackinfo/whirlwindkick（站立硬直，推 200 / 浮空 150）。

var _loops := 0


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH,
		DnfCharacter.State.ATTACK, DnfCharacter.State.DASH_ATTACK]


func trigger_priority() -> int:
	return 110  # ←↓→+C 要优先于后跳（↓&C）


func on_start() -> void:
	_loops = 0
	play("whirlwindkick")
	set_attack("whirlwindkick", prop(0, 78.0))
	move_forward(sd(0, 250.0))


func on_update(_dt: float) -> void:
	move_forward(sd(0, 250.0))


func on_ani_end() -> void:
	_loops += 1
	if _loops >= int(prop(1, 4.0)):
		owner.vel.x = 0.0
		finish()
		return
	owner.ani.set_frame(0)
	owner.reset_hits()
