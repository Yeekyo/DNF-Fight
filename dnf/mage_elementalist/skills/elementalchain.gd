extends "res://dnf/mage_elementalist/mage_skill.gd"
## 29 元素点燃  指令：↑↓ + Space   决斗场 Lv13，CD 60s，读条 700ms
## 数值：prop(0) 持续时间 60s；prop(1)~prop(4) 1~4 个徽章时智力增加 35/70/105/139；prop(5) 各徽章点燃时间 13.053s。
##       [static data] = [0]。
## ani：chr [buff motion]。
## 原版：效果期间交替使用不同属性的魔法技能时点亮对应属性的徽章（火/冰/光/暗），按徽章数增加智力。
## 实现：监听 owner.skill_started，技能脚本的 element（mage_skill.gd）点亮徽章，每个徽章 prop(5) 秒后熄灭；
##       智力按 int_to_matk_pct（估）折算为 mods.mag_atk_pct，用计时器对象每帧刷新。
## 不造成伤害，smoke hits=0 正常。

var until_ms := -1.0
var badges := {}       # element -> 熄灭时间（world.now_ms）
var applied := 0.0     # 当前已加到 mods.mag_atk_pct 的值
var _connected := false
## 特效（character/mage/effect/animation/elementalchain）：施放时脚下 start；效果期间 4 个属性徽章
## （图 mark%d%d，第 1 位 = 属性 0 火 1 冰 2 光 3 暗）先 markappear 再 markstay 循环；点亮的属性换成 markactivate
## （原版第 3 帧 60000ms 保持 = 效果期间常亮），同时闪一下 lastelement{属性}0/1。徽章横排在脚下（位置估）。
const FX_DIR := "character/mage/effect/animation/elementalchain/"
const ELEMENTS := ["fire", "water", "light", "dark"]
const MARK_DX := [-30.0, -10.0, 10.0, 30.0]   # 估
var _lit := {}


func on_start() -> void:
	if not _connected:
		owner.skill_started.connect(_on_skill_started)
		_connected = true
	begin_buff()


func on_buff() -> void:
	var ms := prop(0, 60.0) * 1000.0
	until_ms = owner.world.now_ms + ms if owner.world else ms
	badges.clear()
	_lit.clear()
	owner.fx_once({"ani": FX_DIR + "start.ani", "ground": true})
	for i in ELEMENTS.size():
		_mark(i, false, true)
	timer(ms, func(_o, _dt): _refresh(), func(_o): _clear())


func _on_skill_started(s) -> void:
	if owner.world == null or owner.world.now_ms > until_ms:
		return
	var e = s.get("element")
	if e is String and e != "":
		badges[e] = owner.world.now_ms + prop(5, 13.0) * 1000.0
		var i := ELEMENTS.find(e)
		if i >= 0:
			owner.fx_once({"ani": FX_DIR + "lastelement%d0.ani" % i, "dx": MARK_DX[i]})
			owner.fx_once({"ani": FX_DIR + "lastelement%d1.ani" % i, "dx": MARK_DX[i]})
		_refresh()


func _refresh() -> void:
	var now: float = owner.world.now_ms if owner.world else 0.0
	for e in badges.keys():
		if float(badges[e]) < now:
			badges.erase(e)
	if until_ms >= 0.0:
		for i in ELEMENTS.size():
			var on := badges.has(ELEMENTS[i])
			if on != bool(_lit.get(i, false)):
				_lit[i] = on
				_mark(i, on, false)
	var n := mini(badges.size(), 4)
	var want := int_to_matk_pct(prop(n)) if n > 0 else 0.0
	if want != applied:
		owner.mods["mag_atk_pct"] = float(owner.mods.get("mag_atk_pct", 0.0)) - applied + want
		applied = want


func _clear() -> void:
	badges.clear()
	until_ms = -1.0
	_lit.clear()
	for i in ELEMENTS.size():
		owner.clear_buff_fx("ec_mark%d" % i)
	_refresh()


## 第 i 个属性徽章：lit = 点亮（markactivate 常亮），否则 markstay 循环；appear = 先播出现动画。
func _mark(i: int, lit: bool, appear: bool) -> void:
	var args := "%d0" % i
	var base := {"args": args, "dx": MARK_DX[i]}
	var spec := {}
	if lit:
		spec["loop"] = [base.merged({"ani": FX_DIR + "markactivate1.ani"})]
	else:
		spec["loop"] = [base.merged({"ani": FX_DIR + "markstay1.ani"})]
		if appear:
			spec["start"] = [base.merged({"ani": FX_DIR + "markappear1.ani"})]
	owner.set_buff_fx("ec_mark%d" % i, spec)
