extends "res://dnf/priest_crusader/crusader_skill.gd"
## 55 快速愈合  指令：←→ + Space   决斗场 Lv20，CD 20s，MP 91，施放 0.5 秒
## 数值：prop(0)=sd(0) 有效范围 900px（1v1 只对自己）；prop(1)=lv(0)×0.001 持续 1 秒；prop(2)=lv(1) HP 恢复量 213。
## 实现：施放后 1 秒内分 4 次恢复（估：原版跳数写在程序里）。光效 character/priest/effect/animation/fasthealcast、curecast1/2。

const TICKS := 4   # 估


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	begin_buff([{"ani": fx_path("fasthealcast")}])


func on_ani_end() -> void:
	var step := prop(1, 1.0) * 1000.0 / TICKS
	var amount := prop(2, 213.0) / TICKS
	var me = self
	for k in TICKS:
		owner.status.add_timer(step * (k + 1), func(): me.heal(amount))
	owner.fx_once({"ani": fx_path("curecast1")})
	owner.fx_once({"ani": fx_path("curecast2"), "back": true})
	finish()
