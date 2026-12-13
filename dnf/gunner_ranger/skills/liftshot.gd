extends DnfSkill
## 47 浮空弹 Rising Shot  指令：→(按住) + Z   决斗场 Lv20  CD 6s
## 原版：向前方地面开一枪，子弹弹起把敌人打上天（特效 liftshotdown / liftshotup）。
## 数值（level row [579, 75, 275, 29]，static data [250]）：
##   prop(0)=lv(2)=275   物理攻击力 %     prop(1)=lv(3)=29 固定伤害
##   prop(2)=lv(0)×0.2857=165.4  浮空力比率 %
##   lv(1)=75 说明文字未引用；sd(0)=250 估：射程 px
## 动作：attack1shootdown.ani（从第 1 帧开始，第 1 帧开火，第 3 帧保持帧 → HOLD_MS 后结束）
## 判定：子弹即时命中（owner.area_hit，前方 sd(0) px 内最近的 1 名敌人，地面到 110 高）；
##       攻击信息基于 BulletRevolver.atk，改为 [down]/挑起，浮空力 = LIFT × prop(2)%。
## 估：LIFT、HOLD_MS、判定框。

const LIFT := 260.0     # 估
const HOLD_MS := 250.0  # 估


func on_start() -> void:
	var a: DnfAni = play("attack1shootdown")
	a.set_frame(1)
	var info := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/bulletrevolver")
	info.power(prop(0), prop(1))
	info.reaction = "down"
	info.direction = "lift_up"
	info.lift_up = LIFT * prop(2, 100.0) / 100.0
	info.source = key
	owner.area_hit([10, -20, 0, sd(0, 250.0), 40, 110], info, 1)
	# 原版特效：枪口火光 + 子弹打到前方地面的蓝色火花 liftshotdown（落点估 110px）
	var w = owner.world
	if w != null:
		w.play_fx(owner.FX + "shooteffect/downpistol.ani", owner.pos + Vector3(78 * owner.facing, 0, 85), owner.facing, {"args": owner.muzzle_args()})
		w.play_fx(owner.FX + "liftshotdown.ani", owner.pos + Vector3(110 * owner.facing, 0, 0), owner.facing)


func on_update(_dt: float) -> void:
	if t_ms >= HOLD_MS:
		finish()
