extends DnfSkill
## 65 圆舞棍  指令：→↓ + Z  决斗场 Lv25，CD 6s，MP 112.57
## skl：“用武器向前直刺挑起前方敌人，并把其猛力砸摔向后方，砸摔时会引发冲击波并给予周围敌人一定伤害。”（命中生成暗属性炫纹）
## 数值：prop(0)=lv0 物理攻击力 410%；prop(1)=lv1 冲击波固定 246（fixed_part 通道）；prop(2)=lv2 直刺速度 +38%；
##       prop(3)=sd1 可抓取敌人的数量 1。
## 动作：pokethrowtry.ani（7 帧，第 4~5 帧攻击框，第 6 帧 [SET FLAG] 1）按直刺速度加快播放；直刺框碰到可抓取的敌人即挑起
##       （抓取，不在直刺时结算伤害）→ pokethrowsmash.ani（10 帧，约 0.9 秒）把敌人从身前举过头顶砸到身后，
##       结束时放开并结算 pokethrow.atk（410%），在落点生成 pokethrowsub.obj 冲击波（固定 246）。没抓到则直刺结束。
## 估：被举起的轨迹（身前 → 头顶 → 身后）、冲击波位置。

const FRONT := Vector3(60, 0, 60)
const TOP := Vector3(0, 0, 150)
const BACK := Vector3(-70, 0, 0)

var target = null


func on_start() -> void:
	owner.vel = Vector3.ZERO
	target = null
	var a := play("animation/pokethrowtry")
	a.speed *= 1.0 + prop(2, 38.0) / 100.0
	owner.cur_atk = null


func on_update(_dt: float) -> void:
	if phase == 0 and target == null:
		var t = owner.find_grab_target()
		if t != null and owner.grab(t):
			target = t
	if target != null and is_instance_valid(target):
		var k: float = owner.ani.progress() if phase == 1 else 0.0
		var off: Vector3
		if k < 0.5:
			off = FRONT.lerp(TOP, k * 2.0)
		else:
			off = TOP.lerp(BACK, (k - 0.5) * 2.0)
		owner.hold_target(target, off)


func on_ani_end() -> void:
	if phase == 0:
		if target == null:
			finish()
			return
		phase = 1
		play("animation/pokethrowsmash")
		return
	if target != null and is_instance_valid(target):
		owner.hold_target(target, BACK)
		var info := DnfAttackInfo.from_file(owner.cid, "attackinfo/pokethrow")
		info.power(prop(0, 410.0))
		info.source = key
		owner.release_target(target, info)
		# 寿命放到 540ms：叠加层 pokethrowsub2（碎石，obj_overlays）总长 537ms，比主动画 pokethrowsub1（295ms）长；
		# 主动画最后一帧无攻击框，延长寿命不增加判定时间
		var p := spawn("po/pokethrowsub", BACK, {"pct": 0.0, "fixed": prop(1, 246.0), "life_ms": 540.0})
		if p.info != null:
			p.info.power(0.0, prop(1, 246.0))
	target = null
	finish()


func on_end(_interrupted: bool) -> void:
	target = null
