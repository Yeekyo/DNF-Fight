extends DnfSkill
## 69 幻影爆碎  指令：←→→ + Space  决斗场 Lv6，CD 12s，MP 95.94，施放 400ms
## 数值：prop(0)=lv0 每个雷分身爆炸的魔法攻击力 33（level property 类型 -2 = 固定伤害）；[static data] [120, 600]：
##   sd0=120 推测爆炸半径（px），sd1=600 未用。
## 原版：让场上自己的分身（分身 kensin 生成的幻影）全部引爆，每个分身对周围造成固定伤害。
##   男气功的 monster/fighter/animation/atillusionbomb 是后期 / 男性版爆炸图，女气功没有专属爆炸图。
## 实现：没有分身时也能施放（只播动作、不爆炸，估：原版是否禁用查不到依据）；buff motion，第 BOOM_AT ms 时每个分身以自身为中心做一次范围攻击
##   （借 roarstun 的攻击信息改成固定伤害 prop(0)、击倒，估），播放狮子吼冲击波作为爆炸画面（估），分身消失。
## 估：爆炸攻击信息与画面、半径 sd0。

const BOOM_AT := 200.0

var _done := false


func _clones() -> Array:
	var out: Array = []
	if owner.world == null:
		return out
	for p in owner.world.objects:
		if p.owner_char == owner and p.appearance_cid == owner.cid and not p.dead:
			out.append(p)
	return out


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_done = false
	owner.play_motion("buff", 0, "cast")


func on_update(_dt: float) -> void:
	if _done or t_ms < BOOM_AT:
		return
	_done = true
	var r := sd(0, 120.0)
	for c in _clones():
		var info := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/roarstun")
		info.power(0.0, prop(0, 33.0))
		info.reaction = "down"
		info.lift_up = 150.0
		info.source = key
		var b := spawn("roarstun", Vector3.ZERO, {"max_hits": 1})
		b.info = info
		b.pos = c.pos
		owner.scale_object_boxes(b, r / 90.0)
		c.kill()


func on_ani_end() -> void:
	finish()
