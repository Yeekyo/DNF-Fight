extends DnfSkill
## 49 抛投  指令：↑→ + Z  决斗场 Lv10，CD 8s，MP 197.39
## 数值（skl 说明文字是乱码，按占位符推断）：prop(0)=lv0 抛投物理攻击力 163（固定）  prop(1)=lv1 冲击波物理攻击力 187（固定）
##   prop(2)=lv2 106（第 3 种投掷方向的攻击力，未用）  prop(3)=lv3×0.001 1.466 秒（推测抛出后的硬直 / 滞空，未用）
##   prop(4..5)=sd12 / sd13 向上 / 向下投掷的比率 95 / 90%（未做方向投掷）。
## 原版：抓住敌人（animation/trythrowenemy 单帧 300ms 带攻击框）→ 举起（throwenemyhold 300ms）→ 向前抛出
##   （throwenemythrow 6 帧），敌人飞出落地时产生冲击波（passiveobject/character/fighter/throwenemysub.obj：
##   4 帧攻击框 ±66，击倒，推 50 浮空 100）。原版可按方向键改为向上 / 向下投掷，本作只做向前。
## 实现：同散打背摔的抓取流程；throwenemythrow 第 THROW_FRAME 帧 release_target（固定伤害 prop(0)，击倒、大推力），
##   LAND_MS 后在落点（身前 LAND_DX）生成冲击波（固定伤害 prop(1)，被抛的人也会吃到，原版冲击波就是砸在落点）。
## 估：HOLD 位置、THROW_FRAME、抛出推力 / 浮空、LAND_DX / LAND_MS。

const HOLD := [Vector3(35, 0, 30), Vector3(25, 0, 70), Vector3(10, 0, 110), Vector3(30, 0, 100), Vector3(55, 0, 70), Vector3(60, 0, 40)]
const THROW_FRAME := 3
const THROW_PUSH := 520.0
const THROW_LIFT := 380.0
const LAND_DX := 230.0
const LAND_MS := 450.0
## 特效：冲击波生成时在落点播 throwenemyfloor0（地震波圈，贴地）/ floor1 / floor2（碎石、尘土）三层。
const FX := "character/fighter/effect/animation/"

var _target = null


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


func on_start() -> void:
	_target = null
	phase = 0
	owner.vel = Vector3.ZERO
	play("trythrowenemy")


func on_update(_dt: float) -> void:
	if phase == 0:
		var t = owner.find_grab_target()
		if t != null and owner.grab(t):
			_target = t
			phase = 1
			play("throwenemyhold")
			owner.hold_target(t, HOLD[0])
	elif phase in [1, 2] and _target != null:
		owner.hold_target(_target, HOLD[mini(owner.ani.index + (0 if phase == 1 else 1), HOLD.size() - 1)])


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 2 and i == THROW_FRAME and _target != null:
		_throw()


func _throw() -> void:
	var t = _target
	_target = null
	var info := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/throwenemysub")
	info.power(0.0, prop(0, 163.0))
	info.reaction = "down"
	info.push_aside = THROW_PUSH
	info.lift_up = THROW_LIFT
	info.is_grab = true
	info.ignore_super_armor = true
	info.source = key
	owner.release_target(t, info)
	var o = owner
	var x: float = o.pos.x + LAND_DX * o.facing
	var y: float = o.pos.y
	var fixed := prop(1, 187.0)
	o.add_timer(LAND_MS, func():
		if o.world == null:
			return
		var w := spawn("throwenemysub", Vector3.ZERO, {"pct": 0.0, "fixed": fixed, "max_hits": 1})
		w.pos = Vector3(x, y, 0.0)
		o.world.play_fx(FX + "throwenemyfloor0.ani", w.pos, o.facing, {"ground": true})
		o.world.play_fx(FX + "throwenemyfloor1.ani", w.pos, o.facing, {})
		o.world.play_fx(FX + "throwenemyfloor2.ani", w.pos, o.facing, {}))


func on_ani_end() -> void:
	match phase:
		0:
			finish()
		1:
			phase = 2
			play("throwenemythrow")
		_:
			finish()
