extends "res://dnf/priest_infighter/infighter_skill.gd"
## 90 泯灭神击（觉醒）  指令：↑↑↓↓ + Z   决斗场 Lv1，CD 140s（开局冷却 90s），MP 800
## 数值：第一击 lv(0) 47% / 强化 lv(1) 66%；第二击 lv(2) 71% / lv(3) 99%；第三击 lv(4) 94% / lv(5) 132%；
##       最后一击 lv(6) 142% / lv(7) 198%；4 次全部强化成功时 lv(8) 255%。[static data] 1500 / -5000 / 3 / 6 / 9 / 3000 含义不明（未用）。
## 原版说明：聚集强大力量向前方敌人发出 3 次攻击，最后以极具威力的直拳击飞敌人。
## 动作与判定（原版由程序串联，没有 .act；以下对应关系为估）：
##   bigbangpunchready（1400ms 蓄力，第 5~6 帧攻击框 = 第一击，atk bigbangpunchready）——没打中则技能结束；
##   bigbangpunch1（第二击）→ bigbangpunch2（第三击）→ bigbangpunch3（最后一击：击倒、反弹，第 5 帧 2700ms 收势）；
##   4 次全部强化成功：最后一击收势时接 bigbangpunch4（直拳击飞，横推 600），威力 255%。
## 强化（估）：每一击出拳前 WINDOW_MS 内按 Z 或 X = 强化（显示 success 光效）；窗口外先按了算失败（防止连打）。
## 实现：全程霸体；命中后把目标固定在拳前（不被推出攻击框）。
## 光效 character/priest/effect/animation/bigbangpunch/：start1~6（蓄力）、punch0~4（每一拳）、impact1~4（命中处）、success（强化成功）、
##       exp1~3（最后一击）。

const WINDOW_MS := 300.0
const HOLD_DX := 75.0       # 估：目标固定在身前的距离
const FINAL_HOLD_MS := 300.0
const STAGES := ["bigbangpunchready", "bigbangpunch1", "bigbangpunch2", "bigbangpunch3", "bigbangpunch4"]

var _target = null
var _enh: Array = []         # 每一击是否强化
var _judged: Array = []      # 每一击的窗口是否已判定


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_target = null
	_enh = [false, false, false, false]
	_judged = [false, false, false, false]
	_stage(0)
	for k in 6:
		owner.fx_once({"ani": fx_path("bigbangpunch/start%d" % (k + 1))})


func _stage(n: int) -> void:
	phase = n
	var a := play(STAGES[n])
	owner.reset_hits()
	var pct: float
	if n == 4:
		pct = lv(8, 255.0)
	else:
		pct = lv(n * 2 + (1 if _enh[n] else 0), 47.0)
	set_attack(STAGES[n], pct)
	owner.fx_once({"ani": fx_path("bigbangpunch/punch%d" % n)})
	if n >= 1:
		owner.status.add_buff("_bigbang_sa", a.total_ms() + 200.0, {"super_armor": true})
	else:
		owner.status.add_buff("_bigbang_sa", 1600.0, {"super_armor": true})


## 下一个要出的是第几击（0~3；4 = 已全部出完）。
func _pending() -> int:
	if phase == 0 and owner.ani.elapsed_ms() < 500.0:
		return 0
	return phase + 1


func on_update(_dt: float) -> void:
	if _target != null and _target.state != DnfCharacter.State.DEAD and phase >= 1 and phase <= 2:
		_target.pos.x = owner.pos.x + HOLD_DX * owner.facing
		_target.vel.x = 0.0
	if vars.has("end_at") and t_ms >= float(vars["end_at"]):
		finish()
		return
	var idx := _pending()
	if idx > 3 or _judged[idx]:
		return
	var pressed := false
	for k in [DnfInput.Key.SKILL, DnfInput.Key.ATTACK]:
		if owner.inp.pressed(k, 60.0):
			owner.inp.consume(k)
			pressed = true
	if not pressed:
		return
	_judged[idx] = true
	var hit_at: float = 500.0 if idx == 0 else owner.ani.total_ms()   # 第一击在蓄力第 5 帧；其余在当前动作结束时
	if hit_at - owner.ani.elapsed_ms() <= WINDOW_MS:
		_enh[idx] = true
		owner.fx_once({"ani": fx_path("bigbangpunch/success")})
		if idx == 0:   # 第一击还没出：攻击信息换成强化值
			set_attack(STAGES[0], lv(1, 66.0))


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	_target = target
	var at: Vector3 = Vector3(target.pos.x, target.pos.y, 70.0)
	owner.world.play_fx(fx_path("bigbangpunch/impact%d" % (mini(phase, 3) + 1)), at, owner.facing)
	if phase >= 3:
		for k in 3:
			owner.world.play_fx(fx_path("bigbangpunch/exp%d" % (k + 1)), at, owner.facing)


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 3 and i == 5:
		if _enh.all(func(x): return x) and _target != null:
			_stage(4)
		else:
			vars["end_at"] = t_ms + FINAL_HOLD_MS


func on_ani_end() -> void:
	if phase == 0:
		if _target == null:
			finish()   # 第一击没打中
			return
		_stage(1)
		return
	if phase < 3:
		_stage(phase + 1)
		return
	finish()


func on_end(_interrupted: bool) -> void:
	owner.status.remove_buff("_bigbang_sa")

