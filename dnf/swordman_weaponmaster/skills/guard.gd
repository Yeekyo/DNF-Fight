extends DnfSkill
## 1 格挡  指令：↓↓ + X（按住 X 保持格挡姿势）
## 决斗场：pvp 段为空，用通用段数值（Lv5）：level_row [400, 120, 80, 35, 50]
##   prop(0) = lv(2) 吸收物理伤害 80%      prop(1) = lv(3) 吸收魔法伤害 35%
##   prop(2) = lv(1)×0.001 被击退的时间 0.12 秒
## ani：animation/guard（两帧都是 10000ms 保持帧 → 程序控制：按住 X 时保持）
## obj：po/guardwave（格挡冲击波）：短剑 / 巨剑精通生效时，格挡成功放出冲击波——
##      短剑 prop(7) = 42%、prop(8) = 8% 几率眩晕 prop(10) = 1.2 秒；巨剑 prop(3) = 22%、prop(4) = 6.4% 眩晕 prop(6) = 1.08 秒。
##      同一次格挡姿势内最多 WAVE_GAP_MS 出一次（估）。
## 行为：只挡正面攻击（受击前钩子 on_owner_pre_hit，投射物按投射物位置判方向）；挡住时只扣减免后的伤害、不进入硬直、
##       被向后推开 prop(2) 秒；背后/抓取照常受击。
## 估：最短保持 MIN_HOLD_MS、击退速度 PUSH_SPEED、最长保持 MAX_HOLD_MS。

const MIN_HOLD_MS := 250.0     # 估：松开 X 后至少保持的时间
const MAX_HOLD_MS := 3000.0    # 估：防止无限格挡
const PUSH_SPEED := 220.0      # 估：被击退速度 px/s

const WAVE_GAP_MS := 400.0     # 估：连续被打时冲击波的最小间隔

var push_ms := 0.0
var _wave_t := -1e9


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH,
		DnfCharacter.State.ATTACK]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("guard", "none")
	push_ms = 0.0
	_wave_t = -1e9


func on_update(dt: float) -> void:
	if push_ms > 0.0:
		push_ms -= dt
		if push_ms <= 0.0:
			owner.vel.x = 0.0
	var holding: bool = owner.inp.is_held(DnfInput.Key.ATTACK)
	if (t_ms >= MIN_HOLD_MS and not holding and push_ms <= 0.0) or t_ms >= MAX_HOLD_MS:
		finish()


func on_ani_end() -> void:
	pass  # 保持帧，由 on_update 结束


## 正面攻击被格挡：伤害按吸收率减少，改成不进硬直（reaction none），向后推开。
func on_owner_pre_hit(hit: Dictionary) -> void:
	var info: DnfAttackInfo = hit["info"]
	if info.is_grab or hit["back"]:
		return
	var absorb := prop(1, 35.0) if info.attack_type == "magic" else prop(0, 80.0)
	hit["dmg"] = maxi(1, int(hit["dmg"] * (1.0 - absorb / 100.0)))
	var g := info.copy()
	g.reaction = "none"
	hit["info"] = g
	hit["guard"] = true
	# 原版格挡特效：刀与攻击接触处的火花 guard/spark（锚点估：身前 25、高 75），脚下推开的扬尘 guard/dust
	if owner.world != null:
		var fx := "character/swordman/effect/animation/guard/"
		owner.world.play_fx(fx + "spark.ani", owner.pos + Vector3(25 * owner.facing, 0, 75), owner.facing)
		owner.world.play_fx(fx + "dust.ani", owner.pos, owner.facing)
	push_ms = prop(2, 0.12) * 1000.0
	owner.vel.x = -owner.facing * PUSH_SPEED
	_guard_wave()


## 短剑 / 巨剑精通：格挡成功放出冲击波（命中按几率眩晕）。
func _guard_wave() -> void:
	if t_ms - _wave_t < WAVE_GAP_MS:
		return
	var sm: DnfSkill = owner.mastery("shortswordmastery")
	var hm: DnfSkill = owner.mastery("heavyswordmastery")
	var m := sm if sm != null else hm
	if m == null:
		return
	_wave_t = t_ms
	var pct := sm.prop(7, 42.0) if sm != null else hm.prop(3, 22.0)
	var chance := sm.prop(8, 8.0) if sm != null else hm.prop(4, 6.4)
	var ms := (sm.prop(10, 1.2) if sm != null else hm.prop(6, 1.08)) * 1000.0
	spawn("po/guardwave", Vector3(30, 0, 0), {"pct": pct,
		"on_hit": func(_o, t, _d): try_status(t, chance, "stun", ms)})
