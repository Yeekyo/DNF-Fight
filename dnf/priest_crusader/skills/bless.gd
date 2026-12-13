extends "res://dnf/priest_crusader/crusader_skill.gd"
## 53 天使祝福  指令：↑↑ + Space   决斗场 Lv20，CD 20s，MP 46，施放 0.5 秒
## 数值：prop(0)=sd(0) 有效范围 900px（1v1 只对自己）；prop(1)=lv(0)×0.001 持续 120 秒；prop(2)=lv(1) 武器魔攻 +21；prop(3)=lv(2) 智力 +37。
## 光效：character/priest/effect/animation/blesscast1/2（施放）、bless1~4（buff 期间身上）。
## 换算（估）：武器魔攻 1 点 ≈ 0.1%，智力 10 点 ≈ 1%（与武器祝福同口径），合计按魔攻 % 加。

const ATK_PCT_PER_WEAPON := 0.1   # 估


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	begin_buff([{"ani": fx_path("blesscast1")}, {"ani": fx_path("blesscast2"), "back": true}])


func on_ani_end() -> void:
	var ms := prop(1, 120.0) * 1000.0
	var pct := prop(2, 21.0) * ATK_PCT_PER_WEAPON + stat_to_pct(prop(3, 37.0))
	owner.status.add_timer(ms, func(): owner.clear_buff_fx("bless"), "bless_fx")
	owner.status.add_buff("buff_bless", ms, {"mag_atk_pct": pct})
	owner.set_buff_fx("bless", {"start": [{"ani": fx_path("bless1")}],
		"loop": [{"ani": fx_path("bless2")}, {"ani": fx_path("bless3"), "back": true}], "end": [{"ani": fx_path("bless4")}]})
	finish()
