extends DnfSkill
## 25 刀魂之卡赞  指令：→ + Space    决斗场 Lv8  CD 20s  施放时间 300ms
## 数值：prop(0) = lv(1)×0.001 持续时间 20 秒   prop(1) = lv(0) 增加力量 75   prop(2) = lv(2) 增加智力 75
## [static data] sd(0)=250 / sd(1)=250：召唤领域范围（横向 / 纵深半径 px，估）
## ani：summon2（召唤动作，第 9 帧 65534）  obj：po/khazan（卡赞本体 khazan1 循环 + 领域动画，无攻击）
## 行为：在身前召唤卡赞（原地不动），自己处于领域内时获得力量/智力加成；再次施放时旧卡赞消失。
## 本实现没有力量/智力属性：按 DNF 公式 攻击力 ∝ (1 + 力量/250)，假设公平决斗场基础力量/智力 ≈ BASE_STAT，
## 换算为 phys_atk_pct / mag_atk_pct 加成（估）。不造成伤害（smoke hits=0 属正常）。
## 估：BASE_STAT、召唤位置 OFFSET_X。

const BASE_STAT := 1000.0   # 估：公平决斗场基础力量/智力
const OFFSET_X := 60.0      # 估

var khazan_obj: DnfPassiveObject = null
var buff_on := false
const FX_DIR := "passiveobject/character/swordman/animation/"
var buff_pct := Vector2.ZERO


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if f.get("flag", -1) == 65534 or i == 9:
		if vars.get("summoned", false):
			return
		vars["summoned"] = true
		_summon()


func _summon() -> void:
	if khazan_obj != null and is_instance_valid(khazan_obj) and not khazan_obj.dead:
		khazan_obj.kill()
	var life := prop(0, 20.0) * 1000.0
	khazan_obj = spawn("po/khazan", Vector3(OFFSET_X, 0, 0), {
		"motion": "po/animation/khazan1", "life_ms": life,
		"on_update": _khazan_update, "on_end": _khazan_end})
	khazan_obj.info = null  # 卡赞本体没有攻击
	# 原版 po/khazan 的 [etc motion]：khazan2 = 本体发光层（加色）；KhazanArea* = 召唤领域（出现 1/2 → 常驻循环 → 消失）
	khazan_obj.set_buff_fx("khazan", {
		"start": [{"ani": FX_DIR + "khazanareaappear1.ani", "ground": true}, {"ani": FX_DIR + "khazanareaappear2.ani", "ground": true}],
		"loop": [{"ani": FX_DIR + "khazan2.ani"}, {"ani": FX_DIR + "khazanareastay.ani", "ground": true}]})


func _khazan_update(o, _dt: float) -> void:
	var d: Vector3 = owner.pos - o.pos
	var inside := absf(d.x) <= sd(0, 250.0) and absf(d.y) <= sd(1, 250.0) * 0.5
	_set_buff(inside)


func _khazan_end(o) -> void:
	_set_buff(false)
	if o.world != null:   # 物件随即消失，领域消失动画放在世界层原地播
		o.world.play_fx(FX_DIR + "khazanareadisappear.ani", o.pos, o.facing, {"ground": true})


func _set_buff(on: bool) -> void:
	if on == buff_on:
		return
	buff_on = on
	var sg := 1.0 if on else -1.0
	if on:
		var base := 1.0 + BASE_STAT / 250.0
		buff_pct = Vector2(prop(1, 75.0) / 250.0 / base * 100.0, prop(2, 75.0) / 250.0 / base * 100.0)
	owner.mods["phys_atk_pct"] = float(owner.mods.get("phys_atk_pct", 0.0)) + sg * buff_pct.x
	owner.mods["mag_atk_pct"] = float(owner.mods.get("mag_atk_pct", 0.0)) + sg * buff_pct.y
