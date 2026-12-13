extends "res://dnf/mage_witch/witch_skill.gd"
## 43 挑衅人偶：舒露露  → + Space   决斗场 Lv20，CD 20s，读条 400ms
## 原版：向前抛出人偶舒露露（monster 60010 = monster/mage/provocationdoll.mob，召唤怪物）挑衅敌人，吸引周围敌人攻击它，
##   并降低范围内敌人的魔防。魔道学者学了 改造舒露露（被动 improvedshururu，Lv25）后：舒露露出现后向前移动，
##   消失时火属性魔法爆炸；再按一次技能指令直接爆炸；有失败 / 成功 / 大成功。
## 数值：舒露露 Lv lv(3)；吸引范围 lv(1)px（495）；魔防 −lv(2)（6842，最多降到 0）；持续 lv(0)ms（10 秒）。
##   改造舒露露：成功爆炸 lv(0)（279，固定）/ 大成功 lv(1)（390）；失败率 / 成功率 / 大成功率取其 sd(0~2)×0.1%（20 / 60 / 20）。
## 画面：人偶生成器 po/provocationdollcreater（南瓜，结果对应 pumpkin<failed|success|great>1）；舒露露动作
##   provocationdoll<normal|failed|great>1（mob 数据 animation/mage/animation/）；区域光环 / 法阵 effect/provocationdoll*；
##   被降魔防的敌人身上 provocationdollbuff1 / 2；爆炸 po/shururufireexplosion（失败 po/shururunoneexplosion，都带 .ptl 粒子）。
## 实现：舒露露是召唤体（DnfSummon，不出手，可被打），一个不可见的计时器物件每帧推动它前进、维护魔防光环；
##   决斗场没有“吸引仇恨”的对象（AI 只追玩家），嘲讽不做。
## 估：舒露露 HP（召唤者 HP × 0.35 × .mob HP 50%）、前进速度 MOVE（60px/s）、失败时爆炸伤害取改造舒露露 lv(2)（100）、
##   爆炸范围（shururu*explosion 自带攻击框）。

const MOVE := 60.0       # 估
const HP_RATIO := 0.35   # 估
const FXD := "character/mage/effect/animation/"

var _doll: DnfSummon = null


func setup() -> void:
	cast_motion = "throw_1"
	release_frame = 2


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	if _doll != null and is_instance_valid(_doll) and not _doll.removed:
		_doll.expire(false)
	var imp: DnfSkill = owner.skill("improvedshururu")
	var res := SUCCESS
	if imp != null:
		var f := imp.sd(0, 200.0) * 0.1
		var s := imp.sd(1, 600.0) * 0.1
		var r: float = owner.world.rng.randf_range(0.0, f + s + imp.sd(2, 200.0) * 0.1)
		res = FAIL if r < f else (SUCCESS if r < f + s else GREAT)
		_after_result(res)
	var at: Vector3 = owner.pos + Vector3(owner.facing * sd(0, 400.0) / 2.0, 0, 0)
	at.z = 0.0
	var pk := spawn("po/provocationdollcreater", Vector3.ZERO, {
		"motion": "po/animation/provocationdollpumpkin%s1" % pick(res, "failed", "success", "great")})
	pk.pos = at
	pk.info = null
	var ms := lv(0, 10000.0)
	var d := DnfSummon.spawn(owner.world, "provocationdoll", owner, at, {"life_ms": ms, "hp_ratio": HP_RATIO,
		"level": int(lv(3, 70.0)), "brain": "turret", "attacks": []})
	d.tags["skill"] = key
	d.play_ani("animation/mage/animation/provocationdoll%s1" % pick(res, "failed", "normal", "great"), "none")
	d.ani.loop = true
	d.set_buff_fx("doll_area", {
		"start": [{"ani": FXD + "provocationdollareastart.ani", "ground": true}],
		"loop": [{"ani": FXD + "provocationdollarealoop.ani", "ground": true},
			{"ani": FXD + "provocationdollsymbol1loop.ani", "ground": true}, {"ani": FXD + "provocationdollsymbol2loop.ani", "ground": true}]})
	_doll = d
	var me = self
	var debuffed := {}
	var moving := imp != null
	timer(ms + 100.0, func(o, dt) -> void:
		if not is_instance_valid(d) or d.removed or d.hp <= 0.0:
			o.kill()   # 人偶被打爆 / 被引爆：计时器提前结束（结束回调里爆炸 + 恢复魔防）
			return
		if moving:
			d.pos.x += d.facing * MOVE * dt / 1000.0
		me._aura(d, debuffed),
		func(_o) -> void: me._end_doll(d, debuffed, res, imp))


## 范围内的敌人魔防 −lv(2)，离开范围或人偶消失时恢复。
func _aura(d: DnfSummon, debuffed: Dictionary) -> void:
	var rng := lv(1, 495.0)
	for t in enemies():
		var id: int = t.get_instance_id()
		var inside: bool = Vector2(t.pos.x - d.pos.x, (t.pos.y - d.pos.y) * 2.0).length() <= rng
		if inside and not debuffed.has(id):
			t.stats = t.stats.duplicate()
			var cur := float(t.stats.get("magical defense", 0.0))
			var cut := clampf(lv(2, 6842.0), 0.0, maxf(0.0, cur))   # 决斗场数值 6842 大于对手魔防：最多降到 0（估，负防御会变成增伤）
			debuffed[id] = [t, cut]
			t.stats["magical defense"] = cur - cut
			t.set_buff_fx("provocation_doll", {"loop": [{"ani": FXD + "provocationdollbuff1.ani"},
				{"ani": FXD + "provocationdollbuff2.ani", "back": true}]})
		elif not inside and debuffed.has(id):
			_restore(debuffed[id])
			debuffed.erase(id)


func _restore(entry: Array) -> void:
	var t = entry[0]
	if is_instance_valid(t):
		t.stats["magical defense"] = float(t.stats.get("magical defense", 0.0)) + float(entry[1])
		t.clear_buff_fx("provocation_doll")


## 人偶消失（时间到 / 被打爆 / 再按指令引爆）：恢复魔防，改造舒露露爆炸一次。
func _end_doll(d: DnfSummon, debuffed: Dictionary, res: String, imp: DnfSkill) -> void:
	if is_instance_valid(d) and not bool(d.tags.get("boomed", false)):
		d.tags["boomed"] = true
		_boom(d, res, imp)
	var left := debuffed.values()
	debuffed.clear()
	owner.status.add_timer(150.0, func() -> void:   # 爆炸物件下一次命中结算后再恢复魔防（爆炸吃得到减益）
		for e in left:
			_restore(e))
	if is_instance_valid(d) and not d.removed:
		d.expire(false)


func _boom(d: DnfSummon, res: String, imp: DnfSkill) -> void:
	if imp == null or owner.world == null:
		return
	var obj := "po/shururunoneexplosion" if res == FAIL else "po/shururufireexplosion"
	var e := spawn(obj, Vector3.ZERO, {"pct": 0.0, "fixed": pick(res, imp.lv(2, 100.0), imp.lv(0, 279.0), imp.lv(1, 390.0)), "max_hits": 1})
	e.pos = Vector3(d.pos.x, d.pos.y, 0.0)


## 改造舒露露：人偶在场时再输入一次指令，直接爆炸。
func on_owner_state(_state: int, _dt: float) -> void:
	if _doll == null or not is_instance_valid(_doll) or _doll.removed or not owner.has_skill("improvedshururu"):
		return
	if owner.inp.match_command(steps, owner.facing):
		owner.inp.consume(K.BUFF)
		var d := _doll
		_doll = null
		d.expire(false)   # 计时器物件下一帧发现人偶消失，结束回调里引爆
