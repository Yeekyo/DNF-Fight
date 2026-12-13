extends DnfSkill
## 20 鞭挞  ↑→ + Z
## 原版：animation/whip + attackinfo/whiptoenemy（敌人：魔法 prop(0)% + prop(1)，僵直 +prop(2)%）；
## 同一鞭打到自己的召唤兽（whiptomonster）给召唤兽 buff，打到队友（whiptocharacter）给队员 buff，持续 prop(3) 秒。
## level_property 里夹着“队员 Buff / 召唤兽 Buff”标题行，数值顺序为：攻击力 %(0) + 固定(1)、僵直(2)、持续(3)、
## 队员移速(4) / 攻速(5)、召唤兽移速(6) / 攻速(7) / 好战(8) / 视野(9) / 攻击几率(10) / 力量(11) / 智力(12)。
## 本实现：出鞭时身前 200 × 60（估）内自己的召唤兽获得 buff（移速 / 攻速 / 视野，力量智力按 10 点 ≈ 1% 攻击力，估）；
## 召唤者自己算作“队员”获得移速 / 攻速 buff。

var _buffed := false


func on_start() -> void:
	_buffed = false
	owner.vel = Vector3.ZERO
	play("whip")
	var a := set_attack("whiptoenemy", prop(0, 189), prop(1, 19))
	a.attack_type = "magic"
	if a.force_hit_stun_ms < 0.0:
		a.force_hit_stun_ms = DnfConst.HITSTUN_BASE_MS * (1.0 + prop(2, 15) / 100.0)


func on_frame(i: int, _frame: Dictionary) -> void:
	if _buffed or i < owner.ani.first_atk_frame():
		return
	_buffed = true
	var ms := prop(3, 20) * 1000.0
	owner.status.add_buff("whip_party", ms, {"move_rate": 1.0 + prop(4, 7.5) / 100.0, "attack_rate": 1.0 + prop(5, 7.5) / 100.0})
	for s in owner.world.summons_of(owner):
		var me: DnfSummon = s
		if (me.pos.x - owner.pos.x) * owner.facing < -20.0 or absf(me.pos.x - owner.pos.x) > 200.0 or absf(me.pos.y - owner.pos.y) > 60.0:
			continue
		var atk := maxf(prop(11, 32), prop(12, 32)) / 10.0
		me.status.add_buff("whip", ms, {"move_rate": 1.0 + prop(6, 30) / 100.0, "attack_rate": 1.0 + prop(7, 21) / 100.0,
			"phys_atk_pct": atk, "mag_atk_pct": atk})
		var sight_add := prop(9, 150)
		if not me.tags.has("whip_sight"):
			me.sight += sight_add
			me.tags["whip_sight"] = true
			me.status.add_timer(ms, func() -> void:
				me.sight -= sight_add
				me.tags.erase("whip_sight"), "whip_sight")
		owner.world.play_fx("character/mage/effect/animation/whiptomonsterhit.ani", me.pos + Vector3(0, 0, 50), me.facing)
