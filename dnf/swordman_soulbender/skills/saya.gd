extends DnfSkill
## 36 鬼神·冰霜萨亚  指令：→→ + Space    决斗场 Lv25  CD 30s  MP 131
## 数值：prop(0) = lv(1)×0.001 持续时间 10 秒   prop(1) = sd(3)×0.001 伤害间隔 2 秒   prop(2) = lv(0) 魔法攻击力 104%
##       prop(3) = lv(2)×0.1 冰冻几率 47.6%   prop(4) = lv(4)×0.001 冰冻持续 2.546 秒   prop(5) = lv(3) 冰冻 Lv79
## [static data] sd(0)=450 / sd(1)=250：召唤领域横向 / 纵深范围（与卡赞同一套字段，估为半径）
## obj：po/saya（无 basic motion；[etc motion] saya1 / saya2 本体两层循环、sayaareaappear1/2 → sayaareastay 领域、sayaareadisappear 收起）
## atk：po/attackinfo/saya（水属性魔法，reaction none：领域伤害不打断动作）
## 行为：召唤动作 summon2 第 9 帧（[SET FLAG] 65534）在身前召唤萨亚（原地不动）；领域内的敌人每 prop(1) 秒受一次伤害，
##       按几率冰冻。再次施放时旧萨亚消失。
## 估：召唤位置 OFFSET_X、领域纵深按 sd(1) 全宽、判定高度 AREA_H。

const U := preload("res://dnf/swordman_soulbender/ghost_util.gd")
const OFFSET_X := 60.0      # 估
const AREA_H := 160.0       # 估：领域判定高度（空中目标超过此高度不受伤害）

var obj: DnfPassiveObject = null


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
	var rx := sd(0, 450.0)
	var ry := sd(1, 250.0)
	var me = self
	obj = spawn("po/saya", Vector3(OFFSET_X, 0, 0), {
		"motion": "po/animation/saya1", "life_ms": prop(0, 10.0) * 1000.0,
		"atk": "po/attackinfo/saya", "pct": prop(2, 104.0),
		"box": [-rx, -ry * 0.5, 0, rx * 2.0, ry, AREA_H],
		"hit_interval_ms": prop(1, 2.0) * 1000.0,
		"on_hit": func(_o, t, _d): me._freeze(t),
		"on_end": func(o): me._end(o)})
	obj.set_buff_fx("saya", {
		"start": [{"ani": U.PO_FX + "sayaareaappear1.ani", "ground": true}, {"ani": U.PO_FX + "sayaareaappear2.ani", "ground": true}],
		"loop": [{"ani": U.PO_FX + "saya2.ani", "back": true}, {"ani": U.PO_FX + "sayaareastay.ani", "ground": true}]})


func _freeze(t) -> void:
	try_status(t, prop(3, 47.6), "freeze", prop(4, 2.546) * 1000.0, {"level": prop(5, 79.0)})


func _end(o) -> void:
	if o.world != null:
		o.world.play_fx(U.PO_FX + "sayaareadisappear.ani", o.pos, o.facing, {"ground": true})


func on_ani_end() -> void:
	finish()
