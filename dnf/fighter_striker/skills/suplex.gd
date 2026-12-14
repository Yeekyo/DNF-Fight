extends DnfSkill
## 9 背摔  指令：→(按住) + Z  决斗场 Lv25，CD 6s（投技）
## 数值：prop(0)=lv(2) 物理攻击力%（178%）  prop(1)=lv(0) 固定值（+178）  prop(2)=lv(1) 冲击波物理攻击力（192，固定伤害）
## [static data] [300, 500]：含义不明（推测抓取判定持续 300ms / 冲击波范围，未用）。
## 流程：
##   1) animation/trysuplex（.[pvp] 版，单帧 300ms，带攻击框）期间，攻击框碰到可抓取的敌人 → owner.grab()；
##      抓取判定不走 cur_atk（避免抓空也结算伤害），用攻击框 × 受击框手动判定。没抓到则动作结束收招。
##   2) animation/suplex（5 帧 200/100/100/100/300ms）：把目标从身前举过头顶摔到身后（每帧的举起位置为估值）。
##   3) 第 4 帧摔地：release_target 结算 attackinfo/suplex（改为击倒 + 小浮空，投技无视霸体），
##      同时在落点生成 po/suplexsub 冲击波（固定伤害 prop(2)，被摔的目标不会再吃冲击波）。
##   4) 学了雷霆背摔（thundersuplex，仅气功师）时，摔地后在目标处落下闪电（见 dnf/fighter_nenmaster/skills/thundersuplex.gd）。

const U := preload("res://dnf/fighter_striker/striker_util.gd")
## 估：suplex 每帧被抓目标相对自己的位置（x 前为正, y, z）
const HOLD := [Vector3(35, 0, 10), Vector3(20, 0, 60), Vector3(0, 0, 105), Vector3(-35, 0, 70), Vector3(-55, 0, 0)]
const SLAM_LIFT := 80.0  # 估：摔地后的小弹起

var _target = null


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH,
		DnfCharacter.State.ATTACK]


func on_start() -> void:
	_target = null
	owner.vel = Vector3.ZERO
	play("trysuplex")


func on_update(_dt: float) -> void:
	if phase == 0:
		var t = U.find_grab_target(owner)
		if t != null and owner.grab(t):
			_target = t
			phase = 1
			play("suplex")
			owner.hold_target(t, HOLD[0])
	elif phase == 1 and _target != null:
		owner.hold_target(_target, HOLD[mini(owner.ani.index, HOLD.size() - 1)])


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 1 and i == 4 and _target != null:
		_slam()


func _slam() -> void:
	phase = 2
	var t = _target
	_target = null
	owner.hold_target(t, HOLD[4])
	var info := U.make_info(owner, "attackinfo/suplex", key, prop(0, 178.0), prop(1, 178.0))
	info.reaction = "down"
	info.lift_up = SLAM_LIFT
	info.is_grab = true
	info.ignore_super_armor = true
	owner.release_target(t, info)
	var wave := spawn("suplexsub", Vector3(HOLD[4].x, 0, 0), {"pct": 0.0, "fixed": prop(2, 192.0), "max_hits": 1})
	wave.hit_count[t.get_instance_id()] = 1  # 被摔的目标不再吃冲击波
	var ts = owner.skill("thundersuplex")
	if ts != null and ts.has_method("strike"):
		ts.strike(t)


func on_ani_end() -> void:
	finish()
