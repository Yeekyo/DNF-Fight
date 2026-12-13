extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 蓝拳圣使技能共用小工具（不设 class_name；技能脚本 extends 本文件）。继承驱魔师的 exorcist_skill.gd（范围判定、光效路径等）。
##
## 派生体系（按 skl 的 [command key explain] 与说明）：
##   意念驱动（巨兵插入地面）存在时才能用 俯冲（Z）/ 摆动（↓↓+C）；
##   俯冲动作中 →/↓/↑ + X 派生 俯冲直拳 / 俯冲腹拳 / 俯冲翔拳；摆动动作中 X 派生 破碎之捶。
##   俯冲 ↔ 摆动互相中断、圣拳连击后接俯冲 / 摆动需要“强制 - 俯冲 / 摆动”（cancelducking / cancelsway），60 版公平决斗场技能树里没有，不做。
##   觉醒被动 极限燃烧（dryout）：神击系技能之间可强制中断、立即施放另一个（冷却 33 秒，见 priest_infighter.gd）。
## 被动加成：
##   拳技精通（corkscrewmastery）：直拳冲击 / 俯冲腹拳 / 破碎之捶 暴击率 +20%；俯冲直拳 / 俯冲翔拳 / 圣拳连击 命中后追击（30% / 30% / 24%）。
##   技巧精通（technicalmastery）：神圣反击（Lv10 起）没被攻击时自主出拳 40%；刺拳猛击（Lv7 起）吸附 300px 内敌人。
##   急速闪避（quickparry）的回避率：内核没有命中 / 回避判定，不做。

## 神击系（估：极限燃烧说明里的“神击系”取急速闪避列出的拳技）。
const SHINE := ["duckingstraight", "duckingbodyblow", "duckingupper", "gorgeouscombination", "holycounter",
	"choppinghammer", "machinegunjab", "sidewind", "divinecrush"]


func willdriver_on() -> bool:
	var w = owner.skill("willdriver")
	return w != null and w.get("planted") == true


## 派生技：当前技能是 parent_key 时才触发。
func in_skill(parent_key: String) -> bool:
	return owner.state == DnfCharacter.State.SKILL and owner.cur_skill != null and owner.cur_skill.key == parent_key


## 本技能可被谁取消：派生（cancel_into）或极限燃烧（神击系之间）。
func can_be_canceled_by(other) -> bool:
	if other.key in cancel_into:
		return true
	return key in SHINE and other.key in SHINE and other != self and owner.has_method("dryout_ready") and owner.dryout_ready()


## 神击系 / 有派生的技能：技能中也检测指令（极限燃烧学了才对神击系打开）。
func enable_cancel() -> void:
	cancelable_by_skill = not cancel_into.is_empty() or (key in SHINE and owner.skill("dryout") != null)


func passive(k: String):
	return owner.skill(k)


## 拳技精通：技能期间暴击率加成（on_end 时撤销）。
func cork_crit() -> void:
	var c = passive("corkscrewmastery")
	if c != null:
		owner.status.add_buff("_cork_crit", 5000.0, {"crit_pct": c.prop(1, 20.0)})


func cork_crit_off() -> void:
	owner.status.remove_buff("_cork_crit")


## 拳技精通追击：技能 Lv ≥ 门槛时，命中后追加一下 pct% 的物理攻击（程序结算，原版追击光效 corkscrewmastery/hit）。
func cork_follow(target, pct_prop: int, lv_sd: int) -> void:
	var c = passive("corkscrewmastery")
	if c == null or level < int(c.sd(lv_sd, 1.0)) or target == null:
		return
	var info := DnfAttackInfo.from_dict({"attack_type": "physic", "reaction": "damage", "push_aside": 40, "lift_up": 0})
	info.power(c.prop(pct_prop, 30.0))
	info.source = key
	var o = owner
	var at: Vector3 = Vector3(target.pos.x, target.pos.y, 70.0)
	o.status.add_timer(120.0, func():
		if target.state != DnfCharacter.State.DEAD and o.world != null:
			o.world.apply_hit(o, target, info)
			o.world.play_fx(fx_path("corkscrewmastery/hit"), at, o.facing))


## 技巧精通的附加效果是否生效（本技能 Lv ≥ 门槛）。
func technical_on(lv_sd: int) -> bool:
	var t = passive("technicalmastery")
	return t != null and level >= int(t.sd(lv_sd, 99.0))


## 俯冲 / 摆动的位移：在 dur_ms 内匀速走完 dist（相对朝向，dir=1 前进 / -1 后退），按住上 / 下沿对角线。
func dash_move(dir: int, dist: float, depth: float, dur_ms: float) -> void:
	var s := 1000.0 / maxf(1.0, dur_ms)
	owner.vel.x = dist * s * dir * owner.facing
	owner.vel.y = depth * s * float(owner.inp.axis_y())
