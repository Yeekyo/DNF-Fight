extends "res://dnf/mage_elementalist/mage_skill.gd"
## 25 契约召唤：赫德尔  指令：↑ + Z   决斗场 Lv6，CD 30s，读条 400ms
## 数值：prop(0) 赫德尔 Lv16；prop(1) 存在时间 20s；prop(2) 召唤数量上限 1；prop(3)~prop(9) 各招式冷却
##       （棒 2.056s / Buff 61.7s / 重击 4.112s / 投石 2.467s / 3 连投 8.2s / 扩散投 14.4s / 爆弹 41.1s）；
##       prop(10)~prop(21) 各招式物理攻击力 %+固定（棒 17+17、重击 25+25、投石 15+15、3 连投 12+12、扩散投 11+11、爆弹 51+51）。
## 原版：召唤哥布林赫德尔（怪物，monster/ 下的 AI）协助战斗。
## 实现（简化）：召唤物用不可见计时器对象代表，站在施放者前方 HODOR_X，存在 prop(1) 秒；
##       只实现“投掷石头”：每 prop(6) 秒向 STONE_RANGE 内最近的敌人扔一块石头（物理，prop(14)%+prop(15)）。
##       石头借用 po/decoy 的 35×24×45 判定框，攻击信息在脚本里构造（反应/推力为估值）。
## 未实现：赫德尔本体（可被攻击、移动 AI）、棒攻击/重击/3 连投/扩散投/爆弹/Buff。
## 召唤类，smoke hits=0 正常（石头在技能结束后才扔出）。

const HODOR_X := 60.0       # 估
const STONE_RANGE := 350.0  # 估
const STONE_SPEED := 450.0  # 估


func setup() -> void:
	cast_motion = "throw_4"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var me = self
	var at: Vector3 = owner.pos + Vector3(HODOR_X * owner.facing, 0, 0)
	var h := spawn_at("po/decoy", at, owner.facing, {"life_ms": prop(1, 20.0) * 1000.0,
		"on_update": func(o, dt): me._hodor(o, dt)})
	h.info = null
	h.vars["cd"] = 500.0


func _hodor(o, dt: float) -> void:
	o.vars["cd"] = float(o.vars["cd"]) - dt
	if float(o.vars["cd"]) > 0.0:
		return
	var t = nearest_enemy(o.pos, STONE_RANGE)
	if t == null:
		return
	o.vars["cd"] = prop(6, 2.5) * 1000.0
	var dir := Vector3(t.pos.x - o.pos.x, t.pos.y - o.pos.y, 0)
	var d := dir.length()
	if d < 1.0:
		return
	var face := 1 if dir.x >= 0.0 else -1
	var stone := spawn_at("po/decoy", o.pos + Vector3(0, 0, 30), face, {
		"vel": Vector3(dir.x / d * STONE_SPEED * face, dir.y / d * STONE_SPEED, 0), "life_ms": d / STONE_SPEED * 1000.0 + 300.0,
		"pierce": false})
	var info := DnfAttackInfo.from_dict({"attack_type": "physic", "reaction": "damage", "push_aside": 80, "lift_up": 0})
	info.power(prop(14, 15.0), prop(15, 15.0))
	info.source = key
	stone.info = info
