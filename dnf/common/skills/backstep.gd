extends DnfSkill
## 169 后跳（全职业通用）  指令：↓(按住) + C   [static data] 200
## 原版：向后小跳，起跳瞬间短暂无敌，落地恢复可控。用跳跃动作播放。
## 后跳距离/高度/无敌时间原版写在程序里（估值），[static data][0]=200 推测为水平位移量。

const VZ := 330.0            # 估：起跳竖直速度 px/s
const INVINCIBLE_MS := 200.0 # 估


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


## 普通跳跃不走技能指令，不需要特别高的优先级；按指令长度（2）检测，让更长的 ↓↓ + C（蓝拳摆动、街霸蹲伏）先匹配。
func trigger_priority() -> int:
	return 2


func on_start() -> void:
	owner.play_motion("jump", 0, "none")
	owner.vel = Vector3(-owner.facing * sd(0, 200.0) * 1.6, 0, VZ)
	owner.pos.z = maxf(owner.pos.z, 0.01)
	owner.invincible_ms = INVINCIBLE_MS


func on_update(_dt: float) -> void:
	var h1: int = owner.ani.find_hold_frame(0)
	if h1 >= 0 and owner.vel.z <= 0.0 and owner.ani.index <= h1:
		owner.ani.set_frame(h1 + 1)


func on_ani_end() -> void:
	pass  # 落地才结束


func on_landed() -> void:
	owner.vel = Vector3.ZERO
	finish()
