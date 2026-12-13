extends DnfSkill
## 42 念气罩  指令：←→ + Space  决斗场 Lv13，CD 25s，MP 84.35，施放 500ms
## 数值：prop(0)=lv1 守护罩范围 340px  prop(1)=lv0×0.001 持续 7.636 秒  prop(2)=lv2 念气罩 HP 7295；[static data] [800, 900]（未用）。
## 原版：在原地展开念气罩（passiveobject/character/fighter/nenguard.obj：罩体 nenguard 14 帧，最后一帧保持；
##   [etc motion] 地面光环 nenguardfloor（循环）、nenguardeffect；attackinfo/nenguard 推 30 浮空 30），
##   敌人和敌方投射物进不来，罩内的敌人被推出；罩被打掉 HP 或时间到消失。
## 实现：buff motion 施放后在脚下生成罩体：HP = prop(2)、挡敌方投射物与敌方角色（body_box 宽 = 范围），
##   展开瞬间用 nenguard 攻击信息把罩内敌人推开；地面光环用持续特效（贴地循环）。
## 估：罩的纵深 DEPTH 与高度 HEIGHT（原版是圆形，这里用长方体近似）、推开伤害 0。

const DEPTH := 120.0
const HEIGHT := 220.0
const FLOOR_ANI := "passiveobject/character/fighter/animation/nenguardfloor.ani"   # 贴地光环（AniLib 按 pvf 路径读）


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")


func on_ani_end() -> void:
	var w := prop(0, 340.0)
	var bb := [-w / 2.0, -DEPTH / 2.0, 0.0, w, DEPTH, HEIGHT]
	var p := spawn("nenguard", Vector3.ZERO, {"life_ms": prop(1, 7.636) * 1000.0, "hp": prop(2, 7295.0),
		"body_box": bb, "blocks_projectiles": true, "blocks_movement": true, "pierce": true, "box": []})
	if p.info != null:   # 罩体本身不造成伤害：只在展开时推人
		p.info = null
	p.set_buff_fx("floor", {"loop": [{"ani": FLOOR_ANI, "ground": true}]})
	var push := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/nenguard")
	push.power(0.0, 0.0)
	push.source = key
	owner.area_hit(bb, push)
	finish()
