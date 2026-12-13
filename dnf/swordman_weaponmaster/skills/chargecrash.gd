extends DnfSkill
## 68 破军升龙击  指令：←→→ + Z    决斗场 Lv25  CD 13s（结束后计算，[auto cooltime apply] 0）
## 数值：prop(0) = lv(0) 冲撞攻击力 192%（武器物攻）   prop(1) = lv(1) 上斩攻击力 287%
##       prop(2) = sd(3)×0.001 下捶击蓄气上限 0.6 秒（巨剑/钝器才有的下捶击，太刀不用）
## [static data] sd(0)=700 冲撞初速 px/s、sd(1)=-1500 冲撞减速度 px/s²（按此解释，估）
## ani：chargecrashdash（.[pvp] 版，全程霸体、全程攻击框，350ms）→ chargecrashupper（.[pvp] 版，霸体，第 2~3 帧上斩）
##      chargecrashfinish / chargecrashex* 为巨剑/钝器的下捶击派生，未用。
## atk：chargecrashdash（推 200，命中即转上斩）、chargecrashupper（击倒，浮空 400）
## obj：po/chargecrashsub（钝器冲击波）：钝器精通生效时上斩出招放出，物理攻击力 prop(7) = 60（原版说明无 %，固定伤害，走内核固定伤害通道：固定值 × 攻击力 / FIXED_ATK_DIV），身前 60px（估）。
## 武器：短剑精通 prop(6) 攻击力 +5%；巨剑 / 钝器的下捶击派生（chargecrashfinish / ex*）未做。
## 行为：霸体向前冲撞，撞到对手或冲撞动作结束后立即接单手上斩把对手挑空。


func on_start() -> void:
	phase = 0
	play("chargecrashdash")
	set_attack("chargecrashdash", prop(0, 192.0) * _short_bonus())
	move_forward(sd(0, 700.0))


func on_update(dt: float) -> void:
	if phase == 0:
		var v := maxf(0.0, absf(owner.vel.x) + sd(1, -1500.0) * dt / 1000.0)
		owner.vel.x = v * owner.facing


func on_hit(_t, _info: DnfAttackInfo, _dmg: int) -> void:
	if phase == 0:
		_upper()


func _upper() -> void:
	phase = 1
	owner.vel = Vector3.ZERO
	play("chargecrashupper")
	set_attack("chargecrashupper", prop(1, 287.0) * _short_bonus())
	var bm: DnfSkill = owner.mastery("bluntmastery")
	if bm != null:
		spawn("po/chargecrashsub", Vector3(60, 0, 0), {"pct": 0.0, "fixed": bm.prop(7, 60.0)})


## 短剑精通：[破军升龙击]攻击力 +prop(6)%。
func _short_bonus() -> float:
	var sm: DnfSkill = owner.mastery("shortswordmastery")
	return 1.0 + sm.prop(6, 5.0) / 100.0 if sm != null else 1.0


func on_ani_end() -> void:
	if phase == 0:
		_upper()
	else:
		finish()


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
	start_cooldown()
