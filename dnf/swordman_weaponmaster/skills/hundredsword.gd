extends DnfSkill
## 86 极 · 鬼剑术 (暴风式)（觉醒，剑圣）  指令：↑↑↓↓ + Z    决斗场 Lv1  CD 145s  MP 980
## 数值（说明文字无 %% = 固定伤害，走内核固定伤害通道：固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）：
##   prop(0) = lv(0) 剑插入地面时的物理攻击力 59
##   prop(1) = lv(1) 剑阵物理攻击力 39
##   prop(2) = lv(2) 完结技能物理攻击力 237
## [static data] [150, 35, 250, 20, 3, 6, 9, 3000]：按以下含义使用（估）：
##   sd(0)=150 / sd(1)=35 插剑环的横向 / 纵深半径；sd(2)=250 剑阵吸附与攻击范围；
##   sd(4..6)=3/6/9 未用；sd(7)=3000 剑阵持续（= hundredswordready 总长 3000ms）
## ani：hundredswordready（3000ms 全程霸体：抛剑，第 11 帧 540ms 剑落地）→
##      hundredswordmoveready1..5 + hundredswordmoveslash1..5（持剑阵中五次突进斩，ani 无攻击框，程序判定）→
##      hundredswordfinish（霸体，第 2~4 帧上斩大攻击框）
## atk：po/attackinfo/hundredswordhit（插剑/剑阵：硬直 ×5、无视重量）、attackinfo/hundredswordfinish（击倒，浮空 550）
## obj：po/hundredswordhit（单次大范围判定，第 1 帧攻击框 ±266px）—— 插地的 12 把剑每把一个，判定框横向缩到 SWORD_SCALE。
## 行为：抛剑（12 把在身边环形插地各造成一次伤害），随后在剑阵中 5 次突进斩（每次对剑阵范围内对手造成剑阵伤害，
##       并把对手吸向剑阵中心），最后上斩终结。全程霸体（估：原版移动斩阶段 ani 无霸体标记）。
## 估：SWORDS、SWORD_SCALE、插剑时间间隔、剑阵中心 CENTER_X、吸附比例 PULL。
## 突进和吸附都在 MOVE_MS 内插值完成，不在一帧内瞬移（画面上像闪现）。

const SWORDS := 12
const SWORD_SCALE := 0.3     # 估：单把插地剑的判定宽度比例
const SWORD_GAP_MS := 30.0   # 估：相邻两把剑落地间隔
const CENTER_X := 100.0      # 估：剑阵中心在施放者前方的距离
const PULL := 0.5            # 估：每次剑阵命中把对手往中心拉近的比例
const LAND_FRAME := 11       # 剑落地帧
const MOVE_MS := 60.0        # 估：每次突进 / 吸附的耗时（= hundredswordmoveslash 一帧的长度）

var center := Vector3.ZERO
var face0 := 1
var _moving: Array = []      # [{node, from, to}]：本次突进中插值移动的角色（施放者和被吸附的对手）
var _move_ms := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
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
	if phase == 0 and i == LAND_FRAME:
		for k in SWORDS:
			var ang := TAU * float(k) / float(SWORDS)
			var at := center + Vector3(cos(ang) * sd(0, 150.0), sin(ang) * sd(1, 35.0), 0)
			var off := Vector3((at.x - owner.pos.x) * owner.facing, at.y - owner.pos.y, 0)
			var p := spawn("po/hundredswordhit", off, {"pct": 0.0, "fixed": prop(0, 59.0), "life_ms": 300.0})
			owner.scale_object_boxes(p, SWORD_SCALE, 0.5, 1.0)
			p.ani.t_ms = -SWORD_GAP_MS * k   # 错开落地时间
			p.life_ms += SWORD_GAP_MS * k


func on_ani_end() -> void:
	if phase == 0:
		_move(1)
	elif phase >= 1 and phase <= 5:
		if vars.get("slashing", false):
			if phase < 5:
				_move(phase + 1)
			else:
				_finish_attack()
		else:
			_slash()
	else:
		finish()


func _move(n: int) -> void:
	phase = n
	vars["slashing"] = false
	owner.cur_atk = null
	play("hundredswordmoveready%d" % n)


func _slash() -> void:
	vars["slashing"] = true
	play("hundredswordmoveslash%d" % phase)
	# 突进到剑阵另一侧（左右交替）
	var side := 1 if phase % 2 == 1 else -1
	_moving.clear()
	_move_ms = 0.0
	var goal := Vector2(center.x + side * face0 * sd(0, 150.0) * 0.6, center.y)
	_move_to(owner, goal)
	owner.facing = 1 if goal.x >= owner.pos.x else -1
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
	phase = 6
	owner.facing = 1 if center.x >= owner.pos.x else -1
	play("hundredswordfinish")
	set_attack("hundredswordfinish", 0.0, prop(2, 237.0))


func on_end(_interrupted: bool) -> void:
	owner.super_armor_ms = 0.0
	_moving.clear()
