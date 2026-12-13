extends DnfSkill
## 32 波动爆发  指令：↑↑ + Z    决斗场 Lv8  CD 25s（技能说明：CD 随等级缩短）
## 数值：prop(0) = lv(0) 魔法攻击力 103（固定伤害）   [static data] sd(0) = 800（含义不明，估为爆发高度上限，未用）
## obj：po/releasewave（单段 400ms，5 帧全程攻击框：以自身为中心横 168、纵深 100、高 234）
## atk：po/attackinfo/releasewave（无属性魔法，击倒，推 400 浮空 400）
## 行为：施放动作 summon2（chr [buff motion]）第 9 帧（[SET FLAG] 65534）体内波动爆发，周围的敌人被炸飞；
##       原版“使周围的敌人朝施放者的正前方飞出”：身后的敌人也往施放者朝向推（RELEASE_DIR）。原版身体光效 releasewave1/2。
## 估：攻击框横向放大 SCALE_X（原版图像以身体为中心，168px 偏小）。

const U := preload("res://dnf/swordman_asura/asura_util.gd")
const SCALE_X := 1.6


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["done"] = false
	play(owner.motion("buff") if owner.motion("buff") != "" else "animation/summon2", "cast")
	owner.fx_once({"ani": U.FX + "releasewave1.ani", "back": true})


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("done", false):
		vars["done"] = true
		owner.fx_once({"ani": U.FX + "releasewave2.ani"})
		var me = self
		var p := spawn("po/releasewave", Vector3.ZERO, {"pct": 0.0, "fixed": prop(0, 103.0), "max_hits": 1,
			"on_hit": func(_o, t, _d): me._fling(t)})
		owner.scale_object_boxes(p, SCALE_X, 1.0, 1.0)


## 内核按攻击者位置决定推飞方向（身后的敌人会往后飞）；原版是一律朝施放者正前方飞出。
func _fling(t) -> void:
	t.vel.x = absf(t.vel.x) * owner.facing
	t.facing = -owner.facing


func on_ani_end() -> void:
	finish()
