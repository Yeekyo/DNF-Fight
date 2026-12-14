extends DnfSkill
## 3 擒月炎  指令：←↓→ + Z    决斗场 Lv10  CD 6s
## 数值：prop(0) = lv(0) 摆拳物理攻击力 81%   prop(1) = lv(1) 爆炸魔法攻击力 162%   prop(2) = lv(2) 爆炸范围比率 114%
##       prop(3) = lv(3) 每个异常状态附加攻击力 0%   prop(4) = lv(4)×0.1 灼伤几率 66.3%   prop(5) = lv(5) 灼伤 Lv35
##       prop(6) = lv(6)×0.001 灼伤 6.29 秒
## ani：animation/grabexplosion（14 帧：0 起手 150ms；1~3 摆拳攻击框；4~8 抓住引火（第 8 帧 10000ms 程序保持）；9~13 收招）
## atk：attackinfo/grabexplosion（摆拳）；obj po/grabexplosion（火焰爆炸 fireexplosion）；效果 grabexplosion1~3
## 行为：摆拳（第 1~3 帧）碰到可抓取的敌人就抓住（内核 grab），摆拳伤害直接结算；保持 HOLD_MS 后引爆手中火药：
##       被抓的目标受爆炸伤害（魔法 prop(1)，每个异常状态 +prop(3)%）并按几率灼伤，同时在其位置生成爆炸打周围的敌人。
##       没抓到则跳到收招。
## 估：引爆前保持 HOLD_MS、被抓目标的位置 HOLD_OFFSET。

const U := preload("res://dnf/fighter_streetfighter/sf_util.gd")
const HOLD_MS := 300.0
const HOLD_OFFSET := Vector3(45, 0, 20)

var _t = null
var _held_at := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_t = null
	phase = 0
	play("grabexplosion")


func on_update(_dt: float) -> void:
	var i: int = owner.ani.index
	if phase == 0 and i >= 1 and i <= 3:
		var t = owner.find_grab_target()
		if t != null and owner.grab(t):
			_t = t
			phase = 1
			owner.hold_target(t, HOLD_OFFSET)
			var info := U.make_info(owner, "attackinfo/grabexplosion", key, prop(0, 81.0))
			info.reaction = "none"
			info.is_grab = true
			owner.world.apply_hit(owner, t, info)
			owner.ani.set_frame(5)
			_held_at = t_ms
			owner.fx_once({"ani": U.FX + "grabexplosion1.ani"})
			owner.fx_once({"ani": U.FX + "grabexplosion2.ani"})   # 与 grabexplosion1 成对（同时长的火焰层）
	elif phase == 0 and i >= 4:
		phase = 3
		owner.ani.set_frame(9)
	elif phase == 1:
		if _t != null:
			owner.hold_target(_t, HOLD_OFFSET)
		if i == 8 and t_ms - _held_at >= HOLD_MS:
			_explode()
			owner.ani.set_frame(9)


func _explode() -> void:
	phase = 2
	var t = _t
	_t = null
	if t == null:
		return
	var pct: float = prop(1, 162.0) + prop(3, 0.0) * float(t.status.effects.size())
	var info := U.make_info(owner, "po/attackinfo/grabexplosion", key, pct)
	info.is_grab = true
	info.ignore_super_armor = true
	owner.release_target(t, info)
	try_status(t, prop(4, 66.3), "burn", prop(6, 6.29) * 1000.0, {"level": prop(5, 35.0)})
	owner.fx_once({"ani": U.FX + "grabexplosion3.ani"})
	var s := prop(2, 114.0) / 100.0
	var e := U.spawn_at(self, "po/grabexplosion", Vector3(t.pos.x, t.pos.y, 0), {"pct": pct, "max_hits": 1})
	owner.scale_object_boxes(e, s, s, s)
	e.hit_count[t.get_instance_id()] = 1


func on_ani_end() -> void:
	finish()
