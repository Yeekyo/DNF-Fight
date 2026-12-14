extends DnfSkill
## 87 霹雳肘击  指令：→↓ + Z  决斗场 Lv20，CD 12s，MP 151.88
## 数值：prop(0)=lv0 攻击力 372%（武器物攻）  prop(1)=lv1 冲击波攻击力 223（固定）  prop(2)=lv2 冲击波范围比率 81%
##   prop(3)=sd4 30、prop(4)=sd5 15（说明里没有对应文字，未用）；[static data] [600, 300, 800, 500, 30, 15]。
## 原版：抓住敌人（animation/holduptry 单帧 400ms 攻击框，attackinfo/holduptry 不造成伤害）→ 架住
##   （holduphold 3×100ms）→ 肘击（holduphit 4 帧，attackinfo/holduphit：击倒、浮空 300 推 400），
##   同时爆出冲击波（passiveobject/character/fighter/holdupsub.obj：6 帧，第 0~3 帧攻击框 [-61,-30,-93,265,60,185]，击倒）。
## 实现：同散打背摔的抓取流程；holduphit 第 HIT_FRAME 帧 release_target（prop(0)%，无视霸体），
##   在被打者位置生成冲击波（固定 prop(1)，范围按 prop(2) 缩放，被肘击的人不再吃冲击波）。
## 估：HOLD 位置、HIT_FRAME。

const HOLD := Vector3(40, 0, 5)
const HIT_FRAME := 1

## 特效：抓住时跟随本体播 holdup/hit1；架住 / 肘击的 hit2 / hit3 由 skill_fx 挂在 holduphold / holduphit 身体动作上。
const GRAB_FX := "character/fighter/effect/animation/holdup/hit1.ani"

var _target = null


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


func on_start() -> void:
	_target = null
	phase = 0
	owner.vel = Vector3.ZERO
	play("holduptry")


func on_update(_dt: float) -> void:
	if phase == 0:
		var t = owner.find_grab_target()
		if t != null and owner.grab(t):
			_target = t
			phase = 1
			play("holduphold")
			owner.fx_once({"ani": GRAB_FX})
	if _target != null:
		owner.hold_target(_target, HOLD)


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 2 and i == HIT_FRAME and _target != null:
		var t = _target
		_target = null
		var info := DnfAttackInfo.from_file(owner.cid, "attackinfo/holduphit")
		info.power(prop(0, 372.0), 0.0)
		info.is_grab = true
		info.ignore_super_armor = true
		info.source = key
		owner.release_target(t, info)
		var wave := spawn("holdupsub", HOLD, {"pct": 0.0, "fixed": prop(1, 223.0), "max_hits": 1})
		owner.scale_object_boxes(wave, prop(2, 81.0) / 100.0)
		wave.hit_count[t.get_instance_id()] = 1


func on_ani_end() -> void:
	match phase:
		0:
			finish()
		1:
			phase = 2
			play("holduphit")
		_:
			finish()
