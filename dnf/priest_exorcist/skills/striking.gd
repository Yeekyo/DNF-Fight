extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 7 武器祝福  指令：→→ + Space   决斗场 Lv10，CD 20s，MP 29
## 数值：prop(0)=sd(0) 有效范围 900px（队友也受益，1v1 只对自己）；prop(1)=lv(0)×0.001 持续 120 秒；
##       prop(2)=lv(1) 武器物攻 +10；prop(3)=lv(2)×0.1 命中 +3%；prop(4)=lv(3) 力量 +24。
## 动作：chr 的 buff 动作（animation/buff，560ms）；光效 character/priest/effect/animation/striking/cast1/cast2（施放）、
##       buff1~3（buff 期间身上）。
## 换算（估）：武器物攻 +10 与力量 +24 合计按 +3% 物攻（公平决斗场基础物攻约 1000 量级）；命中未实现（内核没有命中判定）。

const ATK_PCT_PER_WEAPON := 0.1   # 估：武器物攻 1 点 ≈ 0.1%


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	owner.fx_once({"ani": fx_path("striking/cast1")})
	owner.fx_once({"ani": fx_path("striking/cast2"), "back": true})


func on_ani_end() -> void:
	var ms := prop(1, 120.0) * 1000.0
	var pct := prop(2, 10.0) * ATK_PCT_PER_WEAPON + stat_to_pct(prop(4, 24.0))
	owner.status.add_buff("buff_striking", ms, {"phys_atk_pct": pct})
	owner.set_buff_fx("striking", {"start": [{"ani": fx_path("striking/buff1")}], "loop": [{"ani": fx_path("striking/buff2")}],
		"end": [{"ani": fx_path("striking/buff3")}]})
	owner.status.add_timer(ms, func(): owner.clear_buff_fx("striking"), "striking_fx")
	finish()
