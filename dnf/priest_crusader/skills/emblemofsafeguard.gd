extends "res://dnf/priest_crusader/crusader_skill.gd"
## 20 守护徽章  指令：↓→ + Space   决斗场 Lv25，CD 10s，MP 140，施放 0.5 秒
## 数值：prop(0)=sd(0) 有效范围 900px；prop(1)=lv(0)×0.001 持续 60 秒；prop(2)=lv(1) 物防 +810；prop(3)=lv(2) 魔防 +1621；
##       prop(4)=lv(3) 体力 +22；prop(5)=lv(4) 精神 +45；prop(6)=sd(2) 分担伤害 15%；prop(7)=lv(5) 分担上限 3065。
## 原版对象是 1 名队员，圣骑士替他分担一部分伤害；1v1 只对自己，“分担”没有意义，不实现。
## 换算（估）：体力 / 精神 10 点 ≈ 物防 / 魔防各 +1%（体力、精神原版主要影响 HP / MP 与防御）。
## 光效：character/priest/effect/animation/emblemofsafeguard/emblemofsafeguardcast1/2（施放）、guard（生效）、buff2/3（身上，循环）、safeguard（结束）。

const DEF_PCT_PER_STAT := 0.1   # 估


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	begin_buff([{"ani": fx_path("emblemofsafeguard/emblemofsafeguardcast1")},
		{"ani": fx_path("emblemofsafeguard/emblemofsafeguardcast2")}])


func on_ani_end() -> void:
	var ms := prop(1, 60.0) * 1000.0
	var pd: float = prop(2, 810.0) + float(owner.stats.get("physical defense", 0.0)) * prop(4, 22.0) * DEF_PCT_PER_STAT / 100.0
	var md: float = prop(3, 1621.0) + float(owner.stats.get("magical defense", 0.0)) * prop(5, 45.0) * DEF_PCT_PER_STAT / 100.0
	var o = owner
	o.status.add_timer(ms, func(): o.clear_buff_fx("emblemofsafeguard"), "emblemofsafeguard_fx")
	stat_buff("emblemofsafeguard", ms, {"physical defense": pd, "magical defense": md})
	o.fx_once({"ani": fx_path("emblemofsafeguard/guard")})
	o.set_buff_fx("emblemofsafeguard", {"loop": [{"ani": fx_path("emblemofsafeguard/buff2")},
		{"ani": fx_path("emblemofsafeguard/buff3"), "back": true}], "end": [{"ani": fx_path("emblemofsafeguard/safeguard")}]})
	finish()
