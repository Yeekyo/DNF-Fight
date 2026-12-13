extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 47 脉轮：烈焰  指令：↑→ + Space   决斗场 Lv19，CD 40s，MP 173
## 数值：prop(0)=lv(0)×0.001 持续 20 秒；prop(1)=lv(1) 力量 +200；prop(2)=lv(2)×0.1 命中 +5.3%；prop(3)=lv(3) 僵直时间 +20%。
## 原版：烈焰与曜日互斥（施放一个会取消另一个）。动作：chr buff 动作；光效 character/priest/effect/animation/
##       chakraofpassion/cast（施放）、start、front1~3 / back1~3（持续，身前 / 身后）。
## 换算（估）：力量 → 物攻 %（stat_to_pct，10 点 ≈ 1%）；僵直 +20% 用 hitstun_add_pct（内核未读取时无效，见汇报）；命中未实现。

const KEY_SELF := "chakra"


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	owner.fx_once({"ani": fx_path(fx_dir() + "/cast")})


func fx_dir() -> String:
	return "chakraofpassion"


func deltas() -> Dictionary:
	return {"phys_atk_pct": stat_to_pct(prop(1, 200.0))}


func on_ani_end() -> void:
	var ms := prop(0, 20.0) * 1000.0
	# 互斥：同一个 buff key，后放的覆盖先放的
	owner.status.add_buff("buff_" + KEY_SELF, ms, deltas())
	owner.clear_buff_fx(KEY_SELF)
	owner.set_buff_fx(KEY_SELF, {"start": [{"ani": fx_path(fx_dir() + "/start")}],
		"loop": [{"ani": fx_path(fx_dir() + "/front1")}, {"ani": fx_path(fx_dir() + "/back1"), "back": true}]})
	owner.status.add_timer(ms, func(): owner.clear_buff_fx(KEY_SELF), "chakra_fx")
	finish()
