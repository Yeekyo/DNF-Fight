extends "res://dnf/priest_crusader/crusader_skill.gd"
## 23 光之复仇  指令：→↓ + Space   决斗场 Lv15，CD 40s，MP 45，施放 0.5 秒
## 数值：prop(0)=sd(0) 有效范围 900px（1v1 只对自己）；prop(1)=lv(0)×0.001 持续 16.842 秒；prop(2)=lv(1) 魔防 +1444；
##       受到魔攻时：prop(3)=lv(3) 闪电魔法攻击力 134（固定）、prop(4)=lv(4)×0.1 感电几率 19.7%、prop(5)=lv(6)×0.001 感电 5 秒、
##       prop(6)=lv(7) 感电攻击力 45、prop(7)=lv(5) 感电 Lv49、prop(8)=sd(2)×0.1 闪电出现几率 80%；
##       直接攻击时：prop(9)=lv(8) 闪电魔法攻击力 189（固定）、prop(10)=sd(3)×0.1 出现几率 15%。
## 原版说明：受到魔攻伤害时有几率向敌人所在位置落下光属性闪电；“直接攻击时”= 自己的攻击命中时有几率追加闪电。
## 实现：pre_hit_always 钩子记录魔法受击 → 按几率在攻击者位置落雷（程序结算，光属性魔法固定伤害，几率感电）；
##       自己命中敌人（职业脚本 on_attack_hit 转发 on_owner_hit）按几率在目标位置落雷。闪电本身的命中不再触发。
## 光效：character/priest/effect/animation/revengeoflight/cast、cast1~3（施放）、buffstart1/2（生效）、buffloop（循环）；
##       闪电 spark1~4 + sparkdiamond（world.play_fx，落在目标位置）。估：闪电攻击信息（无 atk 文件，用光属性魔法、轻微击退）。

const BOLT := {"attack_type": "magic", "element": "light", "reaction": "damage", "push_aside": 50, "lift_up": 0,
	"hit_info": "blow"}

var _until := -1.0


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]
	pre_hit_always = true


func on_start() -> void:
	begin_buff([{"ani": fx_path("revengeoflight/cast")}, {"ani": fx_path("revengeoflight/cast1")},
		{"ani": fx_path("revengeoflight/cast2")}, {"ani": fx_path("revengeoflight/cast3"), "back": true}])


func on_ani_end() -> void:
	var ms := prop(1, 16.842) * 1000.0
	_until = owner.now_ms() + ms
	var o = owner
	o.status.add_timer(ms, func(): o.clear_buff_fx("revengeoflight"), "revengeoflight_fx")
	stat_buff("revengeoflight", ms, {"magical defense": prop(2, 1444.0)})
	o.set_buff_fx("revengeoflight", {"start": [{"ani": fx_path("revengeoflight/buffstart2")},
		{"ani": fx_path("revengeoflight/buffstart1"), "back": true}], "loop": [{"ani": fx_path("revengeoflight/buffloop")}]})
	finish()


func is_on() -> bool:
	return owner.now_ms() < _until


func on_owner_pre_hit(hit: Dictionary) -> void:
	if not is_on() or hit["blocked"]:
		return
	var info: DnfAttackInfo = hit["info"]
	var att = hit["attacker"]
	if info.attack_type != "magic" or att == null or att == owner or not (att is DnfCharacter):
		return
	if owner.world.roll(prop(8, 80.0)):
		_bolt(att, prop(3, 134.0), true)


## 自己的攻击命中（职业脚本转发）。
func on_owner_hit(target, info: DnfAttackInfo) -> void:
	if not is_on() or info.source == key or not (target is DnfCharacter):
		return
	if owner.world.roll(prop(10, 15.0)):
		_bolt(target, prop(9, 189.0), false)


func _bolt(t, fixed: float, shock: bool) -> void:
	var w = owner.world
	var at: Vector3 = Vector3(t.pos.x, t.pos.y, 0.0)
	for i in 4:
		w.play_fx(fx_path("revengeoflight/spark%d" % (i + 1)), at, owner.facing)
	w.play_fx(fx_path("revengeoflight/sparkdiamond"), at, owner.facing)
	var a := info_from(BOLT, 0.0, fixed)
	strike(t, a)
	if shock:
		try_status(t, prop(4, 19.7), "lightning", prop(5, 5.0) * 1000.0, {"dmg": prop(6, 45.0), "level": prop(7, 49.0)})
