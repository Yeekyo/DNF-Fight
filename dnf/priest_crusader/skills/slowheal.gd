extends "res://dnf/priest_crusader/crusader_skill.gd"
## 51 缓慢愈合  指令：→ + Space   决斗场 Lv25，CD 20s，MP 22，施放 0.8 秒
## 数值：prop(0)=sd(0) 有效范围 900px（1v1 只对自己）；prop(1)=lv(0)×0.001 持续 20 秒；prop(2)=lv(1) HP 总恢复量 266。
## 实现：每秒恢复 总量 / 秒数（估：原版每跳间隔写在程序里，取 1 秒）。重复施放刷新（旧的剩余跳数作废）。
## 光效：character/priest/effect/animation/slowhealcast1/2、slowhealcastwave（施放）；持续期间无身上光效（原版只有施放光效）。

const TICK_MS := 1000.0   # 估

var _cast_n := 0


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	begin_buff([{"ani": fx_path("slowhealcast1")}, {"ani": fx_path("slowhealcast2"), "back": true},
		{"ani": fx_path("slowhealcastwave")}])


func on_ani_end() -> void:
	_cast_n += 1
	var ticks := maxi(1, int(prop(1, 20.0) * 1000.0 / TICK_MS))
	var amount := prop(2, 266.0) / ticks
	var me = self
	var n := _cast_n
	for k in ticks:
		owner.status.add_timer(TICK_MS * (k + 1), func():
			if me._cast_n == n:
				me.heal(amount))
	finish()
