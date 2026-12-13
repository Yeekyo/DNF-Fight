extends "res://dnf/priest_crusader/crusader_skill.gd"
## 19 天籁之音  指令：↑→ + Space   决斗场 Lv15，CD 10s，MP 107，施放 0.5 秒
## 数值：prop(0)=sd(0) 有效范围 900px（1v1 只对自己）；prop(1)=lv(2)×0.001 持续 120 秒；prop(2)=lv(0) HP 上限 +172；prop(3)=lv(1) MP 上限 +274。
## 原版：施放时和结束时当前 HP / MP 与上限的比率不变。
## 光效：character/priest/effect/animation/hpmaxup/personalcast1~4（施放）、personalblast（生效）、buff（身上，10.8 秒一轮）。

func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	begin_buff([{"ani": fx_path("hpmaxup/personalcast1")}, {"ani": fx_path("hpmaxup/personalcast2")},
		{"ani": fx_path("hpmaxup/personalcast3"), "back": true}, {"ani": fx_path("hpmaxup/personalcast4")}])


func on_ani_end() -> void:
	var ms := prop(1, 120.0) * 1000.0
	var o = owner
	var hp_add := prop(2, 172.0)
	var mp_add := prop(3, 274.0)
	o.status.add_timer(ms, func():
		_change_max(o, -hp_add, -mp_add)
		o.clear_buff_fx("hpmaxup"), "hpmaxup")
	_change_max(o, hp_add, mp_add)
	o.fx_once({"ani": fx_path("hpmaxup/personalblast")})
	o.set_buff_fx("hpmaxup", {"loop": [{"ani": fx_path("hpmaxup/buff")}]})
	finish()


## 改上限并保持当前比率。
static func _change_max(o, hp_add: float, mp_add: float) -> void:
	var hr: float = o.hp / maxf(1.0, o.hp_max)
	var mr: float = o.mp / maxf(1.0, o.mp_max)
	o.hp_max = maxf(1.0, o.hp_max + hp_add)
	o.mp_max = maxf(1.0, o.mp_max + mp_add)
	if o.state != DnfCharacter.State.DEAD:
		o.hp = o.hp_max * hr
	o.mp = o.mp_max * mr
