extends DnfSkill
## 41 鬼神·侵蚀普戾蒙  指令：↓↓ + Space    决斗场 Lv8  CD 20s  MP 126
## 数值：prop(0) = lv(1)×0.001 持续时间 20 秒   prop(1) = lv(0) 减少异常状态抗性 27   prop(2) = lv(2) 减少魔防 1403
## [static data] sd(0)=300 / sd(1)=250：召唤领域横向 / 纵深范围（估为半径）
## obj：po/bremen（[etc motion] bremen1 / bremen2 本体两层循环、bremenareaappear1/2 → bremenareastay 领域、bremenareadisappear 收起）
## 行为：召唤动作 summon2 第 9 帧在身前召唤普戾蒙；领域内的敌人魔防降低（进出领域时实时加减），不造成伤害。
##       再次施放时旧普戾蒙消失（原版说明）。
## 未实现：异常状态抗性（内核没有抗性数值，prop(1) 不用）。
## 估：召唤位置 OFFSET_X、椭圆领域。smoke hits=0 正常。

const U := preload("res://dnf/swordman_soulbender/ghost_util.gd")
const OFFSET_X := 60.0      # 估

var obj: DnfPassiveObject = null
var _inside := {}           # target id -> target


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["summoned"] = false
	play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("summoned", false):
		vars["summoned"] = true
		_summon()


func _summon() -> void:
	if U.alive(obj):
		obj.kill()
	var me = self
	obj = spawn("po/bremen", Vector3(OFFSET_X, 0, 0), {
		"motion": "po/animation/bremen1", "life_ms": prop(0, 20.0) * 1000.0,
		"on_update": func(o, _dt): me._update_area(o),
		"on_end": func(o): me._end(o)})
	obj.info = null
	obj.set_buff_fx("bremen", {
		"start": [{"ani": U.PO_FX + "bremenareaappear1.ani", "ground": true}, {"ani": U.PO_FX + "bremenareaappear2.ani", "ground": true}],
		"loop": [{"ani": U.PO_FX + "bremen2.ani", "back": true}, {"ani": U.PO_FX + "bremenareastay.ani", "ground": true}]})


func _update_area(o) -> void:
	var now := {}
	for t in U.enemies_in(owner, o.pos, sd(0, 300.0), sd(1, 250.0) * 0.5):
		now[t.get_instance_id()] = t
	for id in now:
		if not _inside.has(id):
			_debuff(now[id], 1.0)
	for id in _inside.keys():
		if not now.has(id):
			_debuff(_inside[id], -1.0)
	_inside = now


func _debuff(t, sign: float) -> void:
	if not is_instance_valid(t):
		return
	t.stats = t.stats.duplicate()
	t.stats["magical defense"] = float(t.stats.get("magical defense", 0.0)) - sign * prop(2, 1403.0)


func _end(o) -> void:
	for id in _inside:
		_debuff(_inside[id], -1.0)
	_inside.clear()
	if o.world != null:
		o.world.play_fx(U.PO_FX + "bremenareadisappear.ani", o.pos, o.facing, {"ground": true})


func on_ani_end() -> void:
	finish()
