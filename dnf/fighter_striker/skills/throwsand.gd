extends DnfSkill
## 13 抛沙  指令：←→ + Z  决斗场 Lv6，CD 3s
## 数值：prop(0)=lv(2) 物理攻击力%（116%）  prop(1)=lv(6) 固定值（+8）
##       prop(2)=lv(0)×0.1 失明几率%（41%）  prop(3)=lv(3)×0.001 失明持续（2.9 秒）  prop(4)=lv(4) 减少视野%  prop(5)=lv(5) 减少命中率%  prop(6)=lv(1) 失明 Lv
## [static data] [150, 300, 0]：含义不明（推测沙子的生成距离/范围，未用）。
## ani：skl 没有专用动作，用 chr 的 throw_1-2 motion（animation/throw2：5×70 + 120ms），第 2 帧撒出。
## obj：po/throwsand（原地展开的扇形沙子，4 帧攻击框由近到远） atk：po/attackinfo/throwsand（站立硬直，推 30）。
## 命中按几率失明（视野、命中率降低；命中率暂未参与判定，AI 会受视野影响）。


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("throw2")


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 2:
		var sand := spawn("throwsand", Vector3(10, 0, 0), {"pct": prop(0, 116.0), "fixed": prop(1, 8.0),
			"on_hit": func(_o, t, _d): try_status(t, prop(2), "blind", prop(3, 2.9) * 1000.0, {"vision": prop(4), "hit": prop(5)})})
		# 判定物件自身无图；原版沙粒 throwsand1_1~1_4（passiveobject 动画，各 500ms）在物件处叠加
		if owner.world != null and sand != null:
			for k in range(1, 5):
				owner.world.play_fx("passiveobject/character/fighter/animation/throwsand1_%d.ani" % k, sand.pos, owner.facing)
