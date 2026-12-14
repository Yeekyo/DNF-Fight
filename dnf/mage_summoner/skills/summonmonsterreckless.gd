extends DnfSkill
## 81 召唤兽狂化  ↑→↑ + Space
## 原版：范围 prop(0)=1000px 内自己的召唤兽，持续 prop(1) 秒：技能冷却 −prop(2)%，力量 / 智力 +prop(3)/prop(4)，
## 攻击速度 +prop(5)%，移动速度 +prop(6)%。力量 / 智力换算为攻击力 10 点 ≈ +1%（估，同驱魔师 / 元素师）。
## 动作：buff（施法），出手时生效；每只召唤兽身上挂原版狂化光效（若资源中有则显示）。
## 画面：summonmonsterreckless1（500ms）播完接着播 summonmonsterreckless2（同图第 5~10 帧），在召唤兽当时的位置。
const FX := "character/mage/effect/animation/"
const FX1_MS := 500.0   # summonmonsterreckless1.ani 总长


func setup() -> void:
	pass


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	var r := prop(0, 1000)
	var ms := prop(1, 38) * 1000.0
	var atk_pct := maxf(prop(3, 338), prop(4, 338)) / 10.0
	for s in owner.world.summons_of(owner):
		if absf(s.pos.x - owner.pos.x) > r:
			continue
		s.stat_bonus = {"cd_pct": prop(2, 10), "atk_speed_pct": prop(5, 28), "move_pct": prop(6, 28)}
		s.status.add_buff("reckless", ms, {"phys_atk_pct": atk_pct, "mag_atk_pct": atk_pct})
		s.tags["reckless_until"] = owner.world.now_ms + ms
		owner.world.play_fx(FX + "summonmonsterreckless1.ani", s.pos + Vector3(0, 0, 60), s.facing)
		var me: DnfSummon = s
		var w = owner.world
		me.status.add_timer(FX1_MS, func() -> void:
			if is_instance_valid(me) and not me.removed and w != null:
				w.play_fx(FX + "summonmonsterreckless2.ani", me.pos + Vector3(0, 0, 60), me.facing), "reckless_fx2")
		me.status.add_timer(ms, func() -> void: me.stat_bonus = {}, "reckless")


func on_ani_end() -> void:
	finish()
