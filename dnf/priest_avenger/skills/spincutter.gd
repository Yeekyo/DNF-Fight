extends "res://dnf/priest_avenger/avenger_skill.gd"
## 113 回旋飞镰  指令：↑←↓→ + Space  决斗场 Lv25，CD 10s
## skl：向前方投掷回旋的恶魔镰刀，使敌人受到暗属性魔法伤害。再按一次技能键或等待一定时间后收回镰刀，收回时给予多段暗属性魔法伤害。
## 数值：prop(0)=lv0 投掷魔法攻击力 90%；prop(1)=lv1 多段魔法攻击力 63%。sd：[750, 500, 8]（估：飞行距离 750 内的速度基准、
##       自动收回前停留 500ms、收回最多 8 段）。
## ani：spincutter1（720ms，第 2 帧掷出）→ spincutter2（480ms，拉着锁链等待，循环）→ spincutter3（320ms，接住镰刀）。
## obj：spincutterthrow（掷出的镰刀，throwt 动画 160×38 攻击框，atk spincutterthrow）；
##      spincutter（收回时旋转的镰刀，[etc motion] recall/1_sickle_02_normal 攻击框 172×40，atk spincutter）。
## 实现：掷出镰刀以 THROW_SPEED 前进并减速，停住后等 sd1 毫秒或玩家再按技能键（Z / Space 都算）→ 换成旋转镰刀飞回自己，
##   每 RECALL_GAP_MS 结算一段、每个目标最多 sd2 段；回到身边后接住收招。

const THROW_SPEED := 900.0   # 估
const THROW_DECEL := 1200.0  # 估
const RECALL_SPEED := 650.0  # 估
const RECALL_GAP_MS := 70.0  # 估

var _cut: DnfPassiveObject = null
var _stop_at := -1.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_cut = null
	_stop_at = -1.0
	play("spincutter1")


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 0 and i == 2 and _cut == null:
		_cut = spawn("po/spincutterthrow", Vector3(60, 0, 0), {"pct": prop(0, 90.0), "max_hits": 1, "life_ms": 4000.0,
			"vel": Vector3(THROW_SPEED, 0, 0)})


func on_update(dt: float) -> void:
	if _cut == null or _cut.dead:
		if phase in [1, 2] and phase != 3:
			_catch()
		return
	if phase <= 1:
		_cut.vel.x = move_toward(_cut.vel.x, 0.0, THROW_DECEL * dt / 1000.0)
		if absf(_cut.vel.x) < 1.0 and _stop_at < 0.0:
			_stop_at = t_ms
		var pressed: bool = owner.inp.pressed(DnfInput.Key.SKILL, 150.0) or owner.inp.pressed(DnfInput.Key.BUFF, 150.0)
		if phase == 1 and (pressed and t_ms > 400.0 or _stop_at >= 0.0 and t_ms - _stop_at >= sd(1, 500.0)):
			owner.inp.consume(DnfInput.Key.SKILL)
			owner.inp.consume(DnfInput.Key.BUFF)
			_recall()
	elif phase == 2:
		var d: Vector3 = owner.pos - _cut.pos
		d.z = 0.0
		if d.length() < 40.0:
			_catch()
		else:
			_cut.vel = d.normalized() * RECALL_SPEED


func _recall() -> void:
	phase = 2
	var at: Vector3 = _cut.pos
	_cut.kill()
	_cut = spawn_world("po/spincutter", at, {"motion": "po/animation/spincutter/recall/1_sickle_02_normal",
		"pct": prop(1, 63.0), "hit_interval_ms": RECALL_GAP_MS, "max_hits": int(sd(2, 8.0)), "life_ms": 3000.0})
	_cut.ani.loop = true


func _catch() -> void:
	if phase == 3:
		return
	phase = 3
	if _cut != null and not _cut.dead:
		_cut.kill()
	_cut = null
	play("spincutter3")


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			play("spincutter2")
			owner.ani.loop = true
		1, 2:
			owner.ani.set_frame(0)
		_:
			finish()


func on_end(_interrupted: bool) -> void:
	if _cut != null and not _cut.dead:
		_cut.kill()
	_cut = null
