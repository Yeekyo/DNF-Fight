extends "res://dnf/mage_elementalist/mage_skill.gd"
## 31 雷旋  指令：←↓→ + Z   决斗场 Lv28，CD 7s，读条 200ms（蓄气型，光属性）
## 数值（a~b = 未蓄气~满蓄气）：prop(0)~prop(1) 魔法（武器）攻击力 216~432%；prop(2)~prop(3) 雷旋大小 135.5~149.1%；
##       蓄气时间上限 = sd(0)×0.001 = 0.5s。
## obj：po/sunburst（SunBurst.ani 8 帧，前 7 帧是覆盖施放者周围的大攻击框 160×60×100；atk sunburst 击倒、推 300 浮空 200）。
## 原版：雷球在施放者周围旋转一圈，全方向攻击，单次伤害。
## 实现：以施放者为中心生成（跟随施放者），同一目标只命中一次。
## 估：中心高度 H。

const H := 50.0  # 估


func setup() -> void:
	cast_motion = "throw_2"
	release_frame = 1
	charge_max_ms = sd(0, 500.0)
	element = "light"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var p := spawn("po/sunburst", Vector3(0, 0, H), {"pct": by_charge(prop(0), prop(1)), "follow_owner": true})
	# 施放者脚下的地面光环（character/mage/effect/animation/sunburstfloor1/2，400ms，贴地跟随施放者）
	owner.fx_once({"ani": "character/mage/effect/animation/sunburstfloor1.ani", "ground": true})
	owner.fx_once({"ani": "character/mage/effect/animation/sunburstfloor2.ani", "ground": true})
	scale_obj_boxes(p, by_charge(prop(2, 135.0), prop(3, 149.0)) / 100.0)
