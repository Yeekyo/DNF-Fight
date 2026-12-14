extends "res://dnf/mage_witch/witch_skill.gd"
## 103 反重力装置  ↑↓↓ + Z   决斗场 Lv15，CD 20s，读条 500ms（暗影夜猫系列）
## 原版：在地面设置反向重力的魔道机械，使范围内敌人浮空并给予暗属性魔法伤害，落地时再给予一次魔法伤害；
##   失败时敌人不会浮空、伤害较小；大成功时攻击力增加，敌人落地时还生成冲击波攻击周围敌人。
## 数值（level property，都是固定伤害）：失败 lv(0)（411）/ 成功 lv(1)（514）/ 大成功 lv(2)（771）；机械爆炸 lv(3)（154）；
##   落地 lv(4)（206）；失败 / 成功 / 大成功率 sd(0~2)×0.1%（40 / 45 / 15）。
## 动作：animation/antigravitystarter（5 帧 820ms，最后一帧 500ms 放置）；机械 po/antigravitystarter（pluto 1.8 秒，
##   叠加 pluto-eye / pluto-light / pluto-spark、贴地法阵 magiccircle）；落地伤害 po/antigravitybodyhitnone；
##   大成功冲击波 po/antigravitystartersub（环形扩散 270px）；机械爆炸 po/antigravitynoneexplosion（带 .ptl 粒子）。
## 估：机械位置（身前 120）、反重力范围（120×40）、启动延迟 sd(6)ms（600）、浮空力度。
## 画面：法阵光柱 magiccircle-aura-down<N>（身后）+ up<N>（身前），前 1200ms 空帧；N = 1/2/3 对应 失败 / 成功 / 大成功
##   （估：1 最弱且只有左半张图，程序左右镜像补齐；2 / 3 是完整一圈，3 带闪电最强）。

const DIST := 120.0       # 估
const RX := 120.0         # 估
const RY := 40.0
const LIFT := 650.0       # 估
const ANI := "passiveobject/character/mage/animation/antigravity/"

var _placed := false


func setup() -> void:
	element = "dark"


func on_start() -> void:
	_placed = false
	phase = P_CUSTOM   # 自定义流程（不走 mage_skill 的读条 / 释放）
	owner.vel = Vector3.ZERO
	play("animation/antigravitystarter", "cast")


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 4 and not _placed:
		_placed = true
		_place()


func on_ani_end() -> void:
	if not _placed:
		_placed = true
		_place()
	finish()


func _place() -> void:
	var res := roll_result()
	var m := spawn("po/antigravitystarter", Vector3(DIST, 0, 0), {"life_ms": 1800.0})
	m.info = null
	m.set_buff_fx("machine", {"loop": [{"ani": ANI + "magiccircle.ani", "ground": true}, {"ani": ANI + "pluto-eye.ani"},
		{"ani": ANI + "pluto-light.ani"}, {"ani": ANI + "pluto-spark.ani"}]})
	_aura(m, res)
	var at := m.pos
	var dmg: float = pick(res, lv(0, 411.0), lv(1, 514.0), lv(2, 771.0))
	owner.status.add_timer(sd(6, 600.0), func() -> void: _trigger(at, res, dmg))
	m.on_end_cb = func(o) -> void:
		var e := spawn("po/antigravitynoneexplosion", Vector3.ZERO, {"pct": 0.0, "fixed": lv(3, 154.0), "max_hits": 1})
		e.pos = o.pos


func _aura(m: DnfPassiveObject, res: String) -> void:
	var n: int = pick(res, 1, 2, 3)
	var es: Array = [{"ani": ANI + "magiccircle-aura-down%d.ani" % n, "back": true}, {"ani": ANI + "magiccircle-aura-up%d.ani" % n}]
	if n == 1:   # 只有左半张：镜像补右半
		es += [{"ani": ANI + "magiccircle-aura-down1.ani", "back": true, "mirror": true},
			{"ani": ANI + "magiccircle-aura-up1.ani", "mirror": true}]
	m.set_buff_fx("aura", {"start": es})


func _trigger(at: Vector3, res: String, dmg: float) -> void:
	if owner.world == null:
		return
	for t in enemies_in(at, RX, RY):
		var info := make_info("", 0.0, dmg, "dark")
		if res == FAIL:
			info.reaction = "damage"
		else:
			info.reaction = "down"
			info.lift_up = LIFT
			info.push_aside = 0.0
		var d: int = owner.world.apply_hit(owner, t, info)
		if d > 0 and res != FAIL:
			_watch_landing(t, res, 0)


## 被浮空的目标落地时：落地伤害（大成功时再加冲击波）。每 50ms 检查一次，最多 3 秒。
func _watch_landing(t, res: String, n: int) -> void:
	owner.status.add_timer(50.0, func() -> void:
		if not is_instance_valid(t) or t.hp <= 0.0 or owner.world == null:
			return
		if t.is_airborne() and n < 60:
			_watch_landing(t, res, n + 1)
			return
		if n < 2:   # 还没离地就已经在地上（霸体 / 无法浮空）：不算落地
			return
		var h := spawn("po/antigravitybodyhitnone", Vector3.ZERO, {"pct": 0.0, "fixed": lv(4, 206.0), "max_hits": 1})
		h.pos = Vector3(t.pos.x, t.pos.y, 0.0)
		if res == GREAT:
			var w := spawn("po/antigravitystartersub", Vector3.ZERO, {"pct": 0.0, "fixed": lv(4, 206.0), "max_hits": 1})
			w.pos = Vector3(t.pos.x, t.pos.y, 0.0))
