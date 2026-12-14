extends DnfSkill
## 86 极 · 鬼剑术 (暴风式)（觉醒，剑圣）  指令：↑↑↓↓ + Z    决斗场 Lv1  CD 145s  MP 980
## 数值（说明文字无 %% = 固定伤害，走内核固定伤害通道：固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）：
##   prop(0) = lv(0) 剑插入地面时的物理攻击力 59
##   prop(1) = lv(1) 剑阵物理攻击力 39
##   prop(2) = lv(2) 完结技能物理攻击力 237
## [static data] [150, 35, 250, 20, 3, 6, 9, 3000]：按以下含义使用（估）：
##   sd(0)=150 / sd(1)=35 插剑判定环的横向 / 纵深半径；sd(2)=250 剑阵吸附与攻击范围；
##   sd(3)=20、sd(4..6)=3/6/9 未用；sd(7)=3000 剑阵持续（= hundredswordready 总长 3000ms）
## ani：hundredswordready（3000ms 全程霸体：第 3 帧 240ms 抛剑，第 11 帧 1180ms 剑落地）→
##      hundredswordmoveready1..5 + hundredswordmoveslash1..5（突进斩，ani 无攻击框，程序判定）→
##      hundredswordfinish（霸体，第 2~4 帧上斩大攻击框）
## atk：po/attackinfo/hundredswordhit（插剑/剑阵：硬直 ×5、无视重量）、attackinfo/hundredswordfinish（击倒，浮空 550）
## obj：po/hundredswordhit（单次大范围判定，第 1 帧攻击框 ±266px）—— 插地的 12 把剑每把一个，判定框横向缩到 SWORD_SCALE。
## 行为：抛剑（12 把在身边环形插地各造成一次伤害），随后在剑阵中突进斩 DASHES 次（每次对剑阵范围内对手造成剑阵伤害，
##       并把对手吸向剑阵中心），最后上斩终结。全程霸体（估：原版移动斩阶段 ani 无霸体标记）。
## 对照 剑魂展示.mp4（3:32~3:39）：
##   212.0s 施放 → 剑在头顶聚成一簇后向外散开 → 约 1.1s 落成剑阵：12 把沿地面椭圆插地（带落地发光），12 把悬在空中同一圈上方；
##   地面是完整的蓝色椭圆法阵（floor_circle 四向镜像）；214.9~218.8s 突进约 12 次（每次 ≈ moveready 250 + moveslash 60ms，
##   连击数逐次 +1），5 套持剑动作循环；每次突进炸掉一地一空两把剑（sworddisappear），剑用完后法阵淡出、上斩终结。
## 画面：突进手上依次换短剑 / 太刀 / 钝器 / 巨剑 / 光剑（技能特效表 weaponready/slash1~5）；
##       24 把剑为只显示的程序物件（buff_fx：swordspread → swordair 循环 + swordairglow；落地 swordland + swordlandglow），
##       剑的样式 sword%02d 按 00 / 01 / 02 / 03 / 05 轮换；剑阵法阵 po/hundredswordhit 单独生成一个只显示的物件。
##       12 个插剑判定物件只结算伤害、不显示。
## 估：SWORDS、SWORD_SCALE、插剑时间间隔、剑阵中心 CENTER_X、吸附比例 PULL、DASHES（录像数出约 12 次）、
##     剑阵画面尺寸 RING_RX / RING_RY / AIR_Z（录像量取）、剑聚拢点与飞行时间、每次突进消耗哪两把剑（取离突进终点最近的）。
## 突进和吸附都在 MOVE_MS 内插值完成，不在一帧内瞬移（画面上像闪现）。
## 突进 / 终结随武器攻速缩放（与其它技能一致）：全程约 7.4（录像，光剑）~ 8.5 秒（钝器）。

const SWORDS := 12
const SWORD_SCALE := 0.3     # 估：单把插地剑的判定宽度比例
const SWORD_GAP_MS := 30.0   # 估：相邻两把剑落地间隔
const CENTER_X := 100.0      # 估：剑阵中心在施放者前方的距离
const PULL := 0.5            # 估：每次剑阵命中把对手往中心拉近的比例
const THROW_FRAME := 3       # 抛剑帧（SM_BOONGSAN）
const LAND_FRAME := 11       # 剑落地帧
const MOVE_MS := 60.0        # 估：每次突进 / 吸附的耗时（= hundredswordmoveslash 一帧的长度）
const DASHES := 12           # 估：突进次数（录像约 12 次，5 套动作循环）
const RING_RX := 220.0       # 估：插地剑椭圆横向半径（录像量取，与法阵 floor_circle×0.95 相当）
const RING_RY := 60.0        # 估：纵深半径（录像约 55~60）
const AIR_Z := 130.0         # 估：空中 12 把剑的高度
const CLUSTER_Z := 170.0     # 估：抛出后在头顶聚拢的高度
const DROP_Z := 150.0        # swordland 第 0 帧比落地后高 150px：插地剑先飞到目标点上方 150，落地帧再落下
const CLUSTER_MS := 200.0    # 估：聚拢停留
const STYLES := ["00", "01", "02", "03", "05"]
const FX := "character/swordman/effect/animation/hundredsword/"

var center := Vector3.ZERO
var face0 := 1
var _moving: Array = []      # [{node, from, to}]：本次突进中插值移动的角色（施放者和被吸附的对手）
var _move_ms := 0.0
var _circle = null           # 剑阵法阵（只显示）
var _ground: Array = []      # 插地的剑（只显示）
var _air: Array = []         # 空中的剑（只显示）
var _dash := 0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	_dash = 0
	face0 = owner.facing
	center = owner.pos + Vector3(CENTER_X * owner.facing, 0, 0)
	play("hundredswordready", "none")
	owner.super_armor_ms = 99999.0
	_moving.clear()


func on_update(dt: float) -> void:
	if _moving.is_empty():
		return
	_move_ms += dt
	var k := clampf(_move_ms / MOVE_MS, 0.0, 1.0)
	for m in _moving:
		var c: DnfCharacter = m["node"]
		if not is_instance_valid(c):
			continue
		var p: Vector2 = (m["from"] as Vector2).lerp(m["to"], k)
		c.pos.x = p.x
		c.pos.y = p.y
	if k >= 1.0:
		_moving.clear()


func _move_to(c: DnfCharacter, to: Vector2) -> void:
	_moving.append({"node": c, "from": Vector2(c.pos.x, c.pos.y), "to": to})


func on_frame(i: int, _f: Dictionary) -> void:
	if phase != 0:
		return
	if i == THROW_FRAME:
		_throw_swords()
	if i == LAND_FRAME:
		for k in SWORDS:
			var ang := TAU * float(k) / float(SWORDS)
			var at := center + Vector3(cos(ang) * sd(0, 150.0), sin(ang) * sd(1, 35.0), 0)
			var off := Vector3((at.x - owner.pos.x) * owner.facing, at.y - owner.pos.y, 0)
			var p := spawn("po/hundredswordhit", off, {"pct": 0.0, "fixed": prop(0, 59.0), "life_ms": 300.0, "alpha": 0.0})
			owner.scale_object_boxes(p, SWORD_SCALE, 0.5, 1.0)
			p.ani.t_ms = -SWORD_GAP_MS * k   # 错开落地时间
			p.life_ms += SWORD_GAP_MS * k
		_show_circle()
		_land_swords()


func on_ani_end() -> void:
	if phase == 0:
		_move(1)
	elif phase >= 1 and phase <= DASHES:
		if vars.get("slashing", false):
			if phase < DASHES:
				_move(phase + 1)
			else:
				_finish_attack()
		else:
			_slash()
	else:
		finish()


## 第 n 次突进（1 起）：持剑动作按 5 套循环。
func _variant(n: int) -> int:
	return (n - 1) % 5 + 1


func _move(n: int) -> void:
	phase = n
	vars["slashing"] = false
	owner.cur_atk = null
	play("hundredswordmoveready%d" % _variant(n))


func _slash() -> void:
	vars["slashing"] = true
	play("hundredswordmoveslash%d" % _variant(phase))
	# 突进到剑阵另一侧（左右交替）
	var side := 1 if phase % 2 == 1 else -1
	_moving.clear()
	_move_ms = 0.0
	var goal := Vector2(center.x + side * face0 * sd(0, 150.0) * 0.6, center.y)
	_move_to(owner, goal)
	owner.facing = 1 if goal.x >= owner.pos.x else -1
	_use_swords(goal)
	var info := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/hundredswordhit")
	info.power(0.0, prop(1, 39.0))
	info.source = key
	for t in owner.world.enemies_of(owner):
		if t.is_invincible() or t.state == DnfCharacter.State.DEAD:
			continue
		var d: Vector3 = t.pos - center
		if absf(d.x) <= sd(2, 250.0) and absf(d.y) <= sd(2, 250.0) * 0.4:
			owner.world.apply_hit(owner, t, info)
			_move_to(t, Vector2(lerpf(t.pos.x, center.x, PULL), lerpf(t.pos.y, center.y, PULL)))
			t.vel.x = 0.0


func _finish_attack() -> void:
	phase = DASHES + 1
	_clear_swords()
	_hide_circle()
	owner.facing = 1 if center.x >= owner.pos.x else -1
	play("hundredswordfinish")
	set_attack("hundredswordfinish", 0.0, prop(2, 237.0))


func on_end(_interrupted: bool) -> void:
	owner.super_armor_ms = 0.0
	_moving.clear()
	_clear_swords()
	_hide_circle()


# ------------------------------------------------------------------ 剑阵画面（只显示，不结算）
## 剑阵法阵：剑阵中心生成只显示的 po/hundredswordhit（不结算伤害），主动画停在最后一帧，镜像补另一半。
func _show_circle() -> void:
	var off := Vector3((center.x - owner.pos.x) * owner.facing, center.y - owner.pos.y, 0)
	_circle = spawn("po/hundredswordhit", off, {"life_ms": 60000.0})
	_circle.info = null
	_circle.mirror_main = true


## 剑全部消失（终结 / 被打断）：法阵放大淡出后消失。
func _hide_circle() -> void:
	if _circle == null or not is_instance_valid(_circle) or _circle.dead:
		_circle = null
		return
	_circle.set_motion("po/animation/hundredswordhitdisappear1")
	_circle.info = null
	_circle.life_ms = _circle.t_ms + _circle.ani.total_ms()
	_circle = null


## 抛剑：24 把剑在头顶聚拢，停 CLUSTER_MS 后飞向各自位置，落地帧前到达。
## 插地的 12 把飞到目标点上方 DROP_Z，空中的 12 把飞到 AIR_Z（与插地剑错开半格）。
func _throw_swords() -> void:
	_ground.clear()
	_air.clear()
	var fly_ms := maxf(100.0, _land_ms() - _throw_ms() - CLUSTER_MS)
	for k in SWORDS * 2:
		var ground := k % 2 == 0
		var idx := k / 2
		var ang := TAU * (float(idx) + (0.0 if ground else 0.5)) / float(SWORDS)
		var to: Vector3 = center + Vector3(cos(ang) * RING_RX, sin(ang) * RING_RY, DROP_Z if ground else AIR_Z)
		var from: Vector3 = owner.pos + Vector3(cos(ang) * 30.0, sin(ang) * 8.0, CLUSTER_Z)
		var o := _sword_obj(from, STYLES[k % STYLES.size()])
		o.vars["from"] = from
		o.vars["to"] = to
		o.vars["fly_ms"] = fly_ms
		(_ground if ground else _air).append(o)


func _throw_ms() -> float:
	return _frame_start(THROW_FRAME)


func _land_ms() -> float:
	return _frame_start(LAND_FRAME)


func _frame_start(i: int) -> float:
	var t := 0.0
	for j in mini(i, owner.ani.frame_count()):
		t += owner.ani.delay_of(j)
	return t


func _sword_obj(at: Vector3, style: String) -> DnfPassiveObject:
	var me = self
	var off := Vector3((at.x - owner.pos.x) * owner.facing, at.y - owner.pos.y, at.z)
	var o := spawn("", off, {"life_ms": 60000.0, "on_update": func(ob, _dt): me._sword_update(ob)})
	o.vars["style"] = style
	o.set_buff_fx("sword", {
		"start": [{"ani": FX + "swordspread1.ani", "args": style}, {"ani": FX + "swordspread2.ani", "args": style}],
		"loop": [{"ani": FX + "swordair1.ani", "args": style}, {"ani": FX + "swordair2.ani", "args": style},
			{"ani": FX + "swordairglow.ani", "back": true}]})
	return o


## 飞行：聚拢停留后按 fly_ms 线性飞到目标。
func _sword_update(o) -> void:
	if not o.vars.has("to") or o.vars.get("landed", false):
		return
	var k := clampf((o.t_ms - CLUSTER_MS) / float(o.vars["fly_ms"]), 0.0, 1.0)
	o.pos = (o.vars["from"] as Vector3).lerp(o.vars["to"], k)


## 落地帧：插地的 12 把从上方 150 落下插入地面（swordland 自带下落），播落地发光。
func _land_swords() -> void:
	for o in _ground:
		if not is_instance_valid(o) or o.dead:
			continue
		o.vars["landed"] = true
		var to: Vector3 = o.vars["to"]
		o.pos = Vector3(to.x, to.y, 0.0)
		var st: String = o.vars["style"]
		o.set_buff_fx("sword", {"start": [{"ani": FX + "swordland1.ani", "args": st, "hold": true},
			{"ani": FX + "swordland2.ani", "args": st, "hold": true},
			{"ani": FX + "swordlandglow1.ani"}, {"ani": FX + "swordlandglow2.ani"}]})
	for o in _air:
		if is_instance_valid(o) and not o.dead:
			o.vars["landed"] = true
			o.pos = o.vars["to"]


## 每次突进消耗离突进终点最近的一把插地剑和一把空中剑（爆开消失）。
func _use_swords(goal: Vector2) -> void:
	for list in [_ground, _air]:
		var best = null
		var bd := INF
		for o in list:
			if not is_instance_valid(o) or o.dead:
				continue
			var d := Vector2(o.pos.x, o.pos.y).distance_squared_to(goal)
			if d < bd:
				bd = d
				best = o
		if best != null:
			list.erase(best)
			_burst(best)


func _burst(o) -> void:
	if owner.world != null:
		owner.world.play_fx(FX + "sworddisappear1.ani", o.pos, o.facing)
		owner.world.play_fx(FX + "sworddisappear2.ani", o.pos, o.facing)
	o.kill()


func _clear_swords() -> void:
	for list in [_ground, _air]:
		for o in list:
			if is_instance_valid(o) and not o.dead:
				_burst(o)
		list.clear()
