extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 61 直拳冲击  指令：→(按住) + Z   决斗场 Lv20，CD 3s，MP 53
## 数值：prop(0)=lv(2) 攻击次数 3；prop(1)=lv(0) 基本 104% + prop(2)=lv(4) 9；prop(3)=lv(1) 最后一击 208% + prop(4)=lv(5) 18；
##       prop(5)=lv(3)×0.1 最后一击暴击率 +46.2%。
## ani：luckystraight（7 帧：190 / 40 / 40 / 70 / 70 / 350 / 80ms，第 1~5 帧攻击），atk luckystraight（横推 300、小浮空）。
## 实现：攻击帧里按次数分段——第 1、3 帧各重置一次判定打基本伤害，第 5 帧最后一击（加暴击率）；身体前冲一小段。
## 光效：character/priest/effect/animation/luckystraightglowglove / luckystraightwave。
## 估：分段帧、前冲速度、暴击率用 crit_pct buff 在最后一击期间生效。

const HIT_FRAMES := [1, 3, 5]
const DASH := 260.0   # 估


func setup() -> void:
	turn_on_start = true


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("luckystraight")
	owner.fx_once({"ani": fx_path("luckystraightglowglove")})


func on_frame(i: int, _f: Dictionary) -> void:
	var n := int(prop(0, 3.0))
	var idx := HIT_FRAMES.find(i)
	if idx < 0 or idx >= n:
		owner.vel.x = 0.0 if i > 5 else owner.vel.x
		return
	move_forward(DASH if i < 5 else 0.0)
	if idx == HIT_FRAMES.size() - 1 or idx == n - 1:
		set_attack("luckystraight", prop(3, 208.0), prop(4, 18.0))
		owner.status.add_buff("_luckystraight_crit", 400.0, {"crit_pct": prop(5, 46.2)})
		owner.fx_once({"ani": fx_path("luckystraightwave")})
	else:
		set_attack("luckystraight", prop(1, 104.0), prop(2, 9.0))


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
	owner.status.remove_buff("_luckystraight_crit")
