extends "res://dnf/mage_elementalist/mage_skill.gd"
## 43 挑衅人偶：舒露露  指令：→ + Space   决斗场 Lv6，CD 20s，读条 400ms
## 数值：prop(0) 舒露露 Lv28；prop(1) 吸引范围 395px；prop(2) 减少魔防 1118；prop(3) 持续时间 10s。[static data] = [400]。
## ani：animation/zrr_ani/doll_3（人偶图层，500ms，无判定）；obj：po/provocationdollcreater（生成器动画，生成器漏掉，已写入 data_extra.txt）。
## 原版：向前方抛出人偶舒露露（实际是召唤怪物），吸引周围敌人攻击它，范围内敌人魔防降低。
## 实现：throw motion 1 抛出；人偶落点处放置对象（无攻击），持续 prop(3) 秒；落点 prop(1) 范围内的敌人魔防 -prop(2)
##       （复制敌人 stats 后修改，人偶消失时恢复）。
## 人偶可被敌人攻击，HP = DOLL_HP（估，原版舒露露是 Lv28 召唤怪物），打爆后提前消失。
## 未实现：嘲讽（AI 概念，M5 让 AI 优先攻击人偶）。
## 估：落点距离 = sd(0)/2 = 200px（sd(0)=400 推测为抛出距离上限）。
## 不造成伤害，smoke hits=0 正常。


const DOLL_HP := 4000.0   # 估：舒露露可承受的伤害


func setup() -> void:
	cast_motion = "throw_1"
	release_frame = 2


## 特效（character/mage/effect/animation/provocationdoll*）：人偶物件贴地挂区域光环（areastart → arealoop）和法阵标记
## （symbol1/2 → symbol1loop/2loop）；范围内被降魔防的敌人身上挂 buff1（前，加色）+ buff2（后，暗烟）直到人偶消失。
const FX_DIR := "character/mage/effect/animation/"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var me = self
	var ms := prop(3, 10.0) * 1000.0
	var p := spawn("po/provocationdollcreater", Vector3(sd(0, 400.0) / 2.0, 0, 0), {"life_ms": ms,
		"hp": DOLL_HP, "body_box": [-20, -8, 0, 40, 16, 70],
		"on_end": func(o): me._restore(o)})
	p.info = null
	p.set_buff_fx("doll_area", {
		"start": [{"ani": FX_DIR + "provocationdollareastart.ani", "ground": true},
			{"ani": FX_DIR + "provocationdollsymbol1.ani", "ground": true}, {"ani": FX_DIR + "provocationdollsymbol2.ani", "ground": true}],
		"loop": [{"ani": FX_DIR + "provocationdollarealoop.ani", "ground": true},
			{"ani": FX_DIR + "provocationdollsymbol1loop.ani", "ground": true}, {"ani": FX_DIR + "provocationdollsymbol2loop.ani", "ground": true}]})
	var hit := []
	for t in enemies():
		if Vector2(t.pos.x - p.pos.x, (t.pos.y - p.pos.y) * 2.0).length() <= prop(1, 395.0):
			t.stats = t.stats.duplicate()
			t.stats["magical defense"] = float(t.stats.get("magical defense", 0.0)) - prop(2)
			t.set_buff_fx("provocation_doll", {"loop": [{"ani": FX_DIR + "provocationdollbuff1.ani"},
				{"ani": FX_DIR + "provocationdollbuff2.ani", "back": true}]})
			hit.append(t)
	p.vars["targets"] = hit


func _restore(o) -> void:
	for t in o.vars.get("targets", []):
		if is_instance_valid(t):
			t.stats["magical defense"] = float(t.stats.get("magical defense", 0.0)) + prop(2)
			t.clear_buff_fx("provocation_doll")
