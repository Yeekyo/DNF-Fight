extends DnfSkill
## 80 崩拳  指令：↑→ + Z  决斗场 Lv29，CD 8s
## 数值：prop(0)=lv(0) 物理攻击力%（304%）  prop(1)=lv(5)×0.1 敌人硬直比率%（163.1%）  prop(2)=lv(6) 出拳速度增加率%（44%）
##       lv(1)=1685 / lv(3)=506 在说明里没有对应占位符（推测为位移速度相关，未用）。
## [static data] [750, -10000]：推测 sd(0)=750 为基础强制硬直 ms（估），实际硬直 = sd(0) × 硬直比率。
## skl 说明：“用强劲的直拳攻击敌人并使敌人进入硬直状态，施展时可以按方向键使自身向相应方向移动着出拳。”
## ani：animation/dashpunch（7×80ms，攻击框第 1~5 帧连续 = 一次判定）  atk：attackinfo/dashpunch（站立硬直，无推力）
## （dashpunchex / dashpunchexbodyhit 是男格斗/后期版本的强化版，不使用。）
## 估：方向键移动速度 MOVE_X / MOVE_Y。

const MOVE_X := 260.0
const MOVE_Y := 120.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("dashpunch")
	owner.ani.speed *= 1.0 + prop(2, 44.0) / 100.0
	var a := set_attack("dashpunch", prop(0, 304.0))
	a.force_hit_stun_ms = sd(0, 750.0) * prop(1, 163.1) / 100.0


func on_update(_dt: float) -> void:
	var inp: DnfInput = owner.inp
	owner.vel.x = inp.axis_x() * MOVE_X
	owner.vel.y = inp.axis_y() * MOVE_Y


func on_end(_i: bool) -> void:
	owner.vel = Vector3(0, 0, owner.vel.z)
