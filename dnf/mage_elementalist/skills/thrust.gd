extends "res://dnf/mage_elementalist/mage_skill.gd"
## 4 龙牙  指令：→(按住) + Z   决斗场 Lv6，CD 2s
## 数值：prop(0) 物理攻击力 %（lv0=112），prop(1) 固定伤害（lv2=8），prop(2) 攻击速度增加率 %（lv1×0.1=3.6）。
## ani：animation/thrust（7 帧，第 4~5 帧攻击框；powderthrust 是战斗法师版本，不用）；atk：attackinfo/thrust
##      （[pvp] hit_info 硬直倍率 1.5：原版“使敌人进入较长时间的僵直”，公共内核未实现该字段）。
## 原版：魔杖前刺使敌人长时间僵直；命中后可以中断龙牙立即使用 天击 / 落花掌（/碎霸，元素师没有）。
## 实现：命中后 cancelable_by_skill=true 且 cancel_into 限定为 upperswing/handstrike（内核 DnfSkill.can_be_canceled_by 检查）。
## 估：出招时向前滑步 SLIDE_VX。

const SLIDE_VX := 160.0  # 估


func on_start() -> void:
	phase = P_CUSTOM
	cancel_into = ["upperswing", "handstrike"]
	cancelable_by_skill = false
	var a := play("thrust")
	a.speed *= 1.0 + prop(2) / 100.0
	set_attack("thrust", prop(0), prop(1))


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 3:
		move_forward(SLIDE_VX)
	elif i == 6:
		owner.vel.x = 0.0


func on_hit(_t, _info, _dmg) -> void:
	cancelable_by_skill = true


func on_end(interrupted: bool) -> void:
	super.on_end(interrupted)
	cancelable_by_skill = false
	owner.vel.x = 0.0
