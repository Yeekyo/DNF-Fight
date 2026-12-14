extends DnfSkill
## 67 盖波加之拳（觉醒）
## 原版：animation/gaebolgpunch（机械师召唤）+ passiveobject gaebolgpunch（etc：gaebolgpunchgate 传送门 → gaebolgpunch 巨拳
## → gaebolgpunchhit / electric）+ gaebolgpunch.atk。前方传送门里伸出巨拳连续打击：每段魔法固定 prop(0)，最多 prop(1)=8 段。
## [static data] [120, 700, -80, -320, 160] 推测为：巨拳出现的前方距离 120 / 判定范围 700 / 位置偏移（估）。
## 本实现：施放动作第一个攻击帧（无攻击帧时动作一半）生成巨拳物件：攻击框取 gaebolgpunchhit（原点向后 457px，
## 即拳头从远端往回打），物件放在前方 120 + 457，判定正好覆盖身前 120 ~ 577；
## 循环 100ms 一段、同一目标最多 prop(1) 段；传送门 / 巨拳 / 电光用原版动画作画面特效。
## 传送门：gaebolgpunchgate（第 7 帧 600000ms 程序保持帧）与发光层 gaebolgpunchgatedodge（前 880ms 空，第 9 帧 10000ms 保持帧）
## 成对，生成两个只画不打的物件同时播放；两层都走到保持帧、且巨拳打完后，一起跳到收门帧（gate 第 8 帧 / dodge 第 10 帧）播完消失（估）。
## 巨拳出现时在传送门处播 gaebolgpunchshoot（蓝色爆光）；遥控器 effect/gaebolgpunch 挂在身体动作上（data/skill_fx.json）。

const GATE_HOLD := 7
const GATE_CLOSE := 8
const GLOW_HOLD := 9
const GLOW_CLOSE := 10

var _done := false


func on_start() -> void:
	_done = false
	owner.vel = Vector3.ZERO
	play("gaebolgpunch")
	owner.invincible_ms = maxf(owner.invincible_ms, owner.ani.total_ms())


func on_update(_dt: float) -> void:
	if _done:
		return
	var at: int = owner.ani.first_atk_frame()
	var due: float = owner.ani.total_ms() * 0.5 if at < 0 else 0.0
	if (at >= 0 and owner.ani.index >= at) or (at < 0 and owner.ani.elapsed_ms() >= due):
		_done = true
		var p := spawn("po/gaebolgpunch", Vector3(120.0 + 457.0, 0, 0), {"motion": "po/animation/gaebolgpunchhit", "pct": 0.0,
			"fixed": prop(0, 148), "hit_interval_ms": 100.0, "max_hits": int(prop(1, 8)), "life_ms": 100.0 * prop(1, 8) + 50.0})
		if p != null:
			p.ani.loop = true   # 攻击框只在 gaebolgpunchhit 这一帧：循环，100ms 一段
			if p.info != null:
				p.info.attack_type = "magic"
		var at_pos: Vector3 = owner.pos + Vector3(owner.facing * 120.0, 0, 0)
		_spawn_gate(p)
		owner.world.play_fx("passiveobject/character/gunner/animation/gaebolgpunch.ani", at_pos, owner.facing)
		owner.world.play_fx("passiveobject/character/gunner/animation/gaebolgpunchshoot.ani", at_pos, owner.facing)
		owner.world.play_fx("passiveobject/character/gunner/animation/gaebolgpunchelectric.ani", at_pos, owner.facing)


## 传送门两层（只画不打）：各自播到保持帧后停住，巨拳物件结束后同时收门。
func _spawn_gate(punch) -> void:
	var gate := spawn("po/gaebolgpunch", Vector3(120.0, 0, 0), {"motion": "po/animation/gaebolgpunchgate", "life_ms": 20000.0})
	var glow := spawn("po/gaebolgpunch", Vector3(120.0, 0, 0), {"motion": "po/animation/gaebolgpunchgatedodge", "life_ms": 20000.0})
	if gate == null or glow == null:
		return
	gate.info = null
	glow.info = null
	gate.on_update_cb = func(o, _dt):
		if o.vars.get("closed", false):
			return
		var punch_done: bool = punch == null or not is_instance_valid(punch) or punch.dead
		if o.ani.index < GATE_HOLD or not punch_done:
			return
		if is_instance_valid(glow) and not glow.dead and glow.ani.index < GLOW_HOLD:
			return
		o.vars["closed"] = true
		o.ani.set_frame(GATE_CLOSE)
		o.life_ms = o.t_ms + _tail_ms(o.ani, GATE_CLOSE)
		if is_instance_valid(glow) and not glow.dead:
			glow.ani.set_frame(GLOW_CLOSE)
			glow.life_ms = glow.t_ms + _tail_ms(glow.ani, GLOW_CLOSE)


static func _tail_ms(a: DnfAni, from: int) -> float:
	var ms := 0.0
	for i in range(from, a.frames.size()):
		ms += a.delay_of(i)
	return ms
