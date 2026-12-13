extends "res://dnf/gunner_launcher/launcher_skill.gd"
## 62 潜能爆发  指令：→→ + Space   决斗场 Lv10，CD 40s，MP 292
## 数值：prop(0)=lv(0)×0.001 持续 20 秒；prop(1)=lv(1)×0.1 命中率 +15%；prop(2)=lv(2) 攻击力增加率 15%。
## 原版：强化重火器（技能说明为“重火器攻击力增加”）。这里实现为：持续期间枪炮师重火器技能伤害 +15%
##       （mods.heavy_pct，由职业脚本对重火器来源的攻击加成），命中未实现。
## 动作：chr buff；光效 effect/subweaponstuckdown/eye_effect、hand_effect（持续）、radarstuckdown（施放）。

func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	owner.fx_once({"ani": fx_path("radarstuckdown")})


func on_ani_end() -> void:
	var ms := prop(0, 20.0) * 1000.0
	owner.status.add_buff("buff_stuckdown", ms, {"heavy_pct": prop(2, 15.0)})
	owner.set_buff_fx("stuckdown", {"loop": [{"ani": fx_path("subweaponstuckdown/eye_effect")},
		{"ani": fx_path("subweaponstuckdown/hand_effect")}]})
	owner.status.add_timer(ms, func(): owner.clear_buff_fx("stuckdown"), "stuckdown_fx")
	finish()
