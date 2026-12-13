extends DnfSkill
## 67 盖波加之拳（觉醒）
## 原版：animation/gaebolgpunch（机械师召唤）+ passiveobject gaebolgpunch（etc：gaebolgpunchgate 传送门 → gaebolgpunch 巨拳
## → gaebolgpunchhit / electric）+ gaebolgpunch.atk。前方传送门里伸出巨拳连续打击：每段魔法固定 prop(0)，最多 prop(1)=8 段。
## [static data] [120, 700, -80, -320, 160] 推测为：巨拳出现的前方距离 120 / 判定范围 700 / 位置偏移（估）。
## 本实现：施放动作第一个攻击帧（无攻击帧时动作一半）生成巨拳物件：攻击框取 gaebolgpunchhit（原点向后 457px，
## 即拳头从远端往回打），物件放在前方 120 + 457，判定正好覆盖身前 120 ~ 577；
## 循环 100ms 一段、同一目标最多 prop(1) 段；传送门 / 巨拳 / 电光用原版动画作画面特效。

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
		owner.world.play_fx("passiveobject/character/gunner/animation/gaebolgpunchgate.ani", at_pos, owner.facing)
		owner.world.play_fx("passiveobject/character/gunner/animation/gaebolgpunch.ani", at_pos, owner.facing)
		owner.world.play_fx("passiveobject/character/gunner/animation/gaebolgpunchelectric.ani", at_pos, owner.facing)
