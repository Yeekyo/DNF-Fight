extends DnfSkill
## 88 暗天波动眼（觉醒，大暗黑天）  指令：↑↑↓↓ + Z    Lv1  CD 200s  MP 1000
## 数值（level property 顺序）：prop(0)=lv(13)×0.001 持续 40 秒   prop(1)=sd(6)×0.001 天照冷却 3.5 秒
##   prop(2)=lv(12)×0.001 光翼冷却 2 秒   prop(3)=sd(8)×0.001 闪枪冷却 7 秒   prop(4)=lv(10) 降低命中率范围 700px
##   prop(5)=lv(0)×0.1 降低命中率 2.8%   prop(6)=lv(11) 降低攻速范围 200px   prop(7)=lv(1)×0.1 降低攻速 40%
##   prop(8~10)=lv(2~4) 普攻第 1~3 击魔法攻击力 72 / 79 / 86%   prop(11)=lv(5) 天照 57%   prop(12)=lv(6) 光翼 122%
##   prop(13)=lv(7) 闪枪 90%   prop(14)=lv(8) 刺轮 14%   prop(15)=lv(9) 最后天眼爆炸 252（固定伤害）
## ani：waveeyestart（400ms）→ waveeyecast（480ms）开眼；普攻 waveeyeattack1~3；变异技 waveeyeclaw / waveeyewing / waveeyespear
## obj：po/waveeyeclaw（天照：claw1 → claw2，最后一击 waveeyeclawfinal）、po/waveeyespear（闪枪：spearappear → spearattack）、
##      po/waveeyewheel（刺轮：wheelappear → wheelloop 多段）、po/waveeye（结束时 finishhit 大范围爆炸）
## 行为：开眼后 prop(0) 秒内：
##   - 自身周围 prop(6) 内的敌人攻速 −prop(7)%（命中率降低：内核无命中判定，未做）；
##   - 普攻 1~3 击换成 waveeyeattack，变为无属性魔法攻击（swordman_asura.gd start_attack）；
##   - 波动剑变异（估的对应关系）：爆炎 → 天照、邪光斩 → 光翼、冰刃 → 闪枪、地裂 → 刺轮，冷却换成变异技的冷却；
##   - 结束时天眼爆炸 prop(15)。开眼动作期间霸体。
## 估：变异对应关系、天照 / 闪枪出现在前方最近敌人处（找不到则身前 FRONT_X）、刺轮速度与持续、领域光效挂点。

const U := preload("res://dnf/swordman_asura/asura_util.gd")
const FRONT_X := 150.0
const SEEK_X := 600.0
const SEEK_Y := 120.0
const AURA_MS := 500.0
const WHEEL_SPEED := 160.0
const WHEEL_LIFE := 2000.0
const WHEEL_INTERVAL := 150.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	play("waveeyestart", "cast")
	owner.super_armor_ms = maxf(owner.super_armor_ms, 900.0)


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("waveeyecast", "cast")
		return
	_activate()
	finish()


func is_on() -> bool:
	return owner != null and owner.status.buffs.has("waveeye")


func _activate() -> void:
	var dur := prop(0, 40.0) * 1000.0
	owner.status.add_buff("waveeye", dur, {})
	owner.set_buff_fx("waveeye", {"loop": [{"ani": U.FX + "waveeye/aurarange1.ani", "ground": true},
		{"ani": U.FX + "waveeye/aurarange2.ani", "ground": true}]})
	owner.status.add_timer(AURA_MS, _aura)
	owner.status.add_timer(dur, _finish)


## 领域：周围的敌人攻速降低（每 AURA_MS 刷新一次短时减益）。
func _aura() -> void:
	if not is_on():
		return
	var r := prop(6, 200.0)
	for t in U.enemies_in(owner, owner.pos, r, r * 0.5):
		t.status.add_buff("waveeye_slow", AURA_MS * 1.5, {"attack_rate": 1.0 - prop(7, 40.0) / 100.0}, true)
	owner.status.add_timer(AURA_MS, _aura)


func _finish() -> void:
	owner.clear_buff_fx("waveeye")
	if owner.world == null or owner.state == DnfCharacter.State.DEAD:
		return
	spawn("po/waveeye", Vector3.ZERO, {"motion": "po/animation/waveeye/finishhit", "pct": 0.0,
		"fixed": prop(15, 252.0), "max_hits": 1})
	for a in ["finisheye1.ani", "finisheye2.ani", "finisheyelight.ani"]:
		owner.world.play_fx(U.PO + "waveeye/" + a, owner.pos, owner.facing, {})


# ------------------------------------------------------------------ 波动剑变异（由 wave_cast.gd / normalwave.gd 调用）
func variant_start(sk, kind: String) -> void:
	sk.owner.vel = Vector3.ZERO
	match kind:
		"claw":
			sk.cooldown_ms = prop(1, 3.5) * 1000.0
			sk.play("waveeyeclaw", "cast")
		"wing":
			sk.cooldown_ms = prop(2, 2.0) * 1000.0
			sk.play("waveeyewing")
			sk.set_attack("attackinfo/waveeyewing", prop(12, 122.0))
		"spear":
			sk.cooldown_ms = prop(3, 7.0) * 1000.0
			sk.play("waveeyespear", "cast")
		"wheel":
			sk.play("wave", "cast")
	sk.vars["eye_done"] = false


func variant_update(sk, kind: String, _dt: float) -> void:
	if kind == "wheel" and sk.owner.ani.index == 0 and sk.t_ms >= float(sk.data.get("casting_time_ms", 200.0)):
		sk.owner.ani.set_frame(1)


func variant_frame(sk, kind: String, i: int, _f: Dictionary) -> void:
	if sk.vars.get("eye_done", false):
		return
	var at_frame := {"claw": 2, "spear": 2, "wheel": 3}
	if not at_frame.has(kind) or i != at_frame[kind]:
		return
	sk.vars["eye_done"] = true
	match kind:
		"claw":
			var c: DnfPassiveObject = U.spawn_at(sk, "po/waveeyeclaw", _target_pos(), {"motion": "po/animation/waveeye/claw1",
				"pct": prop(11, 57.0), "life_ms": 1000.0, "max_hits": 1,
				"on_update": func(o, _dt): _claw2(o)})
			c.vars["final"] = false
		"spear":
			U.spawn_at(sk, "po/waveeyespear", _target_pos(), {"motion": "po/animation/waveeye/spearappear",
				"pct": prop(13, 90.0), "life_ms": 450.0, "max_hits": 1,
				"on_update": func(o, _dt): _spear(o)})
		"wheel":
			var w: DnfPassiveObject = sk.spawn("po/waveeyewheel", Vector3(80, 0, 40), {"motion": "po/animation/waveeye/wheelappear",
				"atk": "po/attackinfo/waveeyewheelmove", "pct": prop(14, 14.0), "vel": Vector3(WHEEL_SPEED, 0, 0),
				"life_ms": WHEEL_LIFE, "hit_interval_ms": WHEEL_INTERVAL,
				"on_update": func(o, _dt): _wheel(o)})
			w.vars["loop"] = false


func variant_next(_sk, _kind: String) -> bool:
	return false


func _claw2(o) -> void:
	if o.ani.finished and not o.vars.get("final", false):
		o.vars["final"] = true
		o.set_motion("po/animation/waveeye/claw2", "po/attackinfo/waveeyeclawfinal")


func _spear(o) -> void:
	if o.ani.finished and not o.vars.get("attack", false):
		o.vars["attack"] = true
		o.set_motion("po/animation/waveeye/spearattack")


func _wheel(o) -> void:
	if o.ani.finished and not o.vars.get("loop", false):
		o.vars["loop"] = true
		o.set_motion("po/animation/waveeye/wheelloop", "po/attackinfo/waveeyewheelstay")


## 天照 / 闪枪出现位置：前方最近的敌人，找不到时身前 FRONT_X。
func _target_pos() -> Vector3:
	var best = null
	var bd := INF
	for t in owner.world.enemies_of(owner):
		if t.state == DnfCharacter.State.DEAD:
			continue
		var dx: float = (t.pos.x - owner.pos.x) * owner.facing
		if dx < -20.0 or dx > SEEK_X or absf(t.pos.y - owner.pos.y) > SEEK_Y:
			continue
		if dx < bd:
			bd = dx
			best = t
	if best != null:
		return Vector3(best.pos.x, best.pos.y, 0)
	return owner.pos + Vector3(FRONT_X * owner.facing, 0, -owner.pos.z)
