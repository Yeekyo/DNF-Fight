extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 70 式神：白虎  指令：←→→ + Space   决斗场 Lv25，CD 5s，MP 281
## 数值：prop(0)=sd(3) 跳跃力 +70；prop(1)=lv(2)×0.1 移速 +9.4%；prop(2)=lv(4)×0.1 两只白虎时魔法攻击力 %（决斗场为 0）；
##       prop(3)=lv(3) 三只时攻击力增加 150%；prop(4~6)=sd(7~9) 四只 / 五只以上 50 / 100 / 150%；
##       prop(7)=lv(0)×0.001 白虎持续 18 秒；prop(8)=lv(1) 白虎 HP 12285。
## obj：po/baekho（出现 baekhoappear1 → 光环 baekhoaura1 循环；etc 里还有锁链 chain、消失 disappear），
##      po/baekhothunder（两只以上时白虎放雷，atk baekhothunder 光属性魔法）。
## 实现：每次施放召唤一只白虎跟在身后（可叠加，各自 18 秒），在场期间自身跳跃力 / 移速提高（不随数量叠加，估）；
##       两只以上时每 THUNDER_MS 对前方最近敌人落雷（_thunder_pct）；决斗场的雷基础攻击力为 0，实际不放雷（按原版数据）。
##       白虎有 HP，可被打掉。
## 估：施放动作（chr throw 2：pray）、跟随位置、跳跃力换算（+70 → +7%）、雷的间隔与距离。

const THUNDER_MS := 1500.0   # 估
const THUNDER_RANGE := 400.0 # 估
const JUMP_TO_PCT := 0.1     # 估

var _tigers: Array = []
var _acc := 0.0


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]
	pre_hit_always = false


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("throw_2-1", 0, "cast")


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		owner.play_motion("throw_2-2", 0, "cast")
		_summon()
	else:
		finish()


func _summon() -> void:
	_tigers = _tigers.filter(func(o): return is_instance_valid(o) and not o.dead)
	var n := _tigers.size()
	var off := Vector3(-55.0 - 25.0 * (n % 3), -20.0 + 20.0 * (n % 3), 0)
	var life := prop(7, 18.0) * 1000.0
	var p := spawn("po/baekho", off, {"life_ms": life, "follow_owner": true, "hp": prop(8, 12285.0),
		"body_box": [-30, -10, 0, 60, 20, 60]})
	p.info = null
	p.on_update_cb = func(o, _dt):
		if o.ani.finished and not o.vars.get("aura", false):
			o.vars["aura"] = true
			o.set_motion("po/animation/baekhoaura1")
	p.on_end_cb = func(o):
		for i in [1, 2, 3, 4]:   # 消失：脸 / 脸发光 / 身体 / 光环四层同时（原版成对图层）
			o.world.play_fx("passiveobject/character/priest/animation/baekhodisappear%d.ani" % i, o.pos, o.facing)
	_tigers.append(p)
	owner.status.add_buff("buff_baekho", life, {"jump_power_pct": prop(0, 70.0) * JUMP_TO_PCT,
		"move_rate": 1.0 + prop(1, 9.4) / 100.0})


## 白虎在场时（技能结束后也要放雷）：由职业脚本每帧调用 tick_tigers。
func tick_tigers(dt: float) -> void:
	_tigers = _tigers.filter(func(o): return is_instance_valid(o) and not o.dead)
	if _tigers.size() < 2:
		_acc = 0.0
		return
	_acc += dt
	if _acc < THUNDER_MS:
		return
	_acc = 0.0
	var pct := _thunder_pct(_tigers.size())
	if pct <= 0.0:
		return
	var t = front_enemy(THUNDER_RANGE, 150.0, false)
	if t == null:
		return
	var p := spawn("po/baekhothunder", Vector3(absf(t.pos.x - owner.pos.x), t.pos.y - owner.pos.y, 0),
		{"pct": pct, "life_ms": 480.0, "max_hits": 1})
	p.pos = Vector3(t.pos.x, t.pos.y, 0)


## 雷的魔法攻击力 = 两只时的基础值 prop(2) ×（1 + 数量加成%）：三只 prop(3)、四只 prop(4)、五只以上 prop(6)（估：按“增加攻击力”理解为倍率）。
## 决斗场基础值为 0，所以决斗场里白虎不放雷（按原版数据）。
func _thunder_pct(n: int) -> float:
	var inc := 0.0
	match n:
		2: inc = 0.0
		3: inc = prop(3, 150.0)
		4: inc = prop(4, 50.0)
		_: inc = prop(6, 150.0)
	return prop(2, 0.0) * (1.0 + inc / 100.0)
