extends DnfSkill
## 11 雷霆背摔（被动）  决斗场 Lv31  前置：背摔 Lv1
## 原版说明：将[背摔]升级为[雷霆背摔]。用[背摔]攻击敌人后会自动落下闪电追击敌人，并有一定几率使敌人进入感电状态。
## 数值（[level property]）：prop(0)=lv(0) 闪电魔法攻击力（固定伤害，Lv31=133）  prop(1)=lv(1)×0.1 感电几率%（61.4）
##       prop(2)=lv(3)×0.001 感电持续（7.5 秒）  prop(3)=lv(4) 感电攻击力（167）  prop(4)=lv(2) 感电 Lv（77）
## obj：po/thunderbolt（passiveobject/character/fighter/thunderbolt.obj，data_extra 补收录）：
##   动画 passiveobject/common/animation/thunderbolt（9×60ms，前 4 帧带从地面到 470px 高的竖直攻击框），
##   atk po/attackinfo/thunderbolt（魔法、光属性、推 50 浮空 0）。
## 实现：背摔脚本（dnf/fighter_striker/skills/suplex.gd）摔地结算后调用 strike(目标)：在目标脚下生成闪电物件，
##   命中按 prop(1)% 几率感电。只有学了本被动的职业（气功师）才会调用，其它格斗家不受影响。
## 估：闪电在摔地同一时刻落下（原版落下时机未知），落点取摔地瞬间目标的位置。


func setup() -> void:
	usable_states = []


## 背摔摔地后调用：在 target 当前位置落下闪电。
func strike(target) -> void:
	if target == null or not is_instance_valid(target) or owner.world == null:
		return
	var off := Vector3((target.pos.x - owner.pos.x) * owner.facing, target.pos.y - owner.pos.y, 0.0)
	spawn("thunderbolt", off, {"pct": 0.0, "fixed": prop(0, 133.0), "max_hits": 1,
		"on_hit": func(_o, t, _d): try_status(t, prop(1, 61.4), "lightning", prop(2, 7.5) * 1000.0,
			{"dmg": prop(3, 167.0), "level": prop(4, 77.0)})})
