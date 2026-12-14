extends DnfSkill
## 14 伏虎霸王拳  指令：→↓ + Z    决斗场 Lv15  CD 12s（只能对倒地的敌人使用）
## 数值：prop(0) = lv(0) 每拳攻击力 66%（武器物攻）   prop(1) = lv(2) 冲击波范围比率 148%   prop(2) = lv(1) 冲击波攻击力 66（固定伤害）
## [static data] [7, 500, 0]：sd(0) 攻击次数 7
## 狂·霸王拳（74，被动 Lv4）：目标处于异常状态时攻击次数 crazymount sd(0)=8，每拳 +prop(0)=lv(0)=4%，
##   每个异常状态再 +prop(2)=lv(3)=5%；最后冲击波 +prop(1)=lv(2)=79（固定）、范围 +prop(4)=lv(5)=170%（加算到比率）。
## ani：mounttry（单帧 400ms，攻击框 = 扑向倒地敌人的判定）→ mount（300ms 骑上）→ mountleft / mountright 交替出拳（各 200ms）
##      → mountend（800ms，第 2 帧捶地；特效 mountend 由 skill_fx 挂第 0 帧）。
##      狂·霸王拳换一套身体动作：crazymountstart（730ms）→ crazymountleft / crazymountright → crazymountend（第 2 帧捶地），
##      特效 crazymountstart / crazymountend 与身体同帧（skill_fx 挂第 0 帧）；每拳在目标处播 crazymountdown（地面冲击）
##      + crazymountlleft / crazymountright（拳击闪光）。
## obj：po/mountsub（冲击波，atk mountsub）
## 行为：内核的抓取不允许抓倒地目标，这里改为：mounttry 攻击框碰到倒地的敌人就骑上去（自己移到目标身上），
##       逐拳直接结算（reaction 改为 none，不把人打起来），骑乘期间延长目标的倒地时间；最后捶地放冲击波。没碰到则收招。
## 估：骑乘时的相对位置 RIDE_X、倒地延长 KEEP_DOWN_MS。

const U := preload("res://dnf/fighter_streetfighter/sf_util.gd")
const RIDE_X := 12.0
const KEEP_DOWN_MS := 600.0

var _t = null
var _hits := 0
var _total := 7
var _crazy := false


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	_t = null
	_hits = 0
	play("mounttry")


func on_update(_dt: float) -> void:
	if phase == 0:
		for t in owner.world.enemies_of(owner):
			if t.state == DnfCharacter.State.DOWN and owner.atk_touches(t):
				_ride(t)
				return
	elif _t != null and is_instance_valid(_t):
		_t.down_ms = maxf(_t.down_ms, KEEP_DOWN_MS)
		owner.pos.x = _t.pos.x - RIDE_X * owner.facing
		owner.pos.y = _t.pos.y


func _ride(t) -> void:
	_t = t
	phase = 1
	var cm = owner.skill("crazymount")
	_crazy = cm != null and not t.status.effects.is_empty()
	_total = int(cm.sd(0, 8.0)) if _crazy else int(sd(0, 7.0))
	play("crazymountstart" if _crazy else "mount")


func on_ani_end() -> void:
	match phase:
		0:
			finish()
		1, 2:
			if _hits >= _total or _t == null or _t.state == DnfCharacter.State.DEAD:
				phase = 3
				play("crazymountend" if _crazy else "mountend")
				return
			phase = 2
			var side := "left" if _hits % 2 == 0 else "right"
			play(("crazymount" if _crazy else "mount") + side)
			if _crazy and _t != null:
				var at: Vector3 = Vector3(_t.pos.x, _t.pos.y, 0)
				owner.world.play_fx(U.FX + "crazymountdown.ani", at, owner.facing, {})
				owner.world.play_fx(U.FX + ("crazymountlleft.ani" if side == "left" else "crazymountright.ani"), at, owner.facing, {})
			_punch()
		3:
			finish()


func _punch() -> void:
	_hits += 1
	var pct := prop(0, 66.0)
	if _crazy:
		var cm = owner.skill("crazymount")
		pct += float(cm.prop(0, 4.0)) + float(cm.prop(2, 5.0)) * float(_t.status.effects.size())
	var info := U.make_info(owner, "attackinfo/mount", key, pct)
	info.reaction = "none"
	owner.world.apply_hit(owner, _t, info)


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 3 and i == 2 and _t != null:
		var s := prop(1, 148.0)
		var fixed := prop(2, 66.0)
		if _crazy:
			var cm = owner.skill("crazymount")
			s += float(cm.prop(4, 170.0))
			fixed += float(cm.prop(1, 79.0))
		var w := U.spawn_at(self, "po/mountsub", Vector3(_t.pos.x, _t.pos.y, 0), {"pct": 0.0, "fixed": fixed, "max_hits": 1})
		owner.scale_object_boxes(w, s / 100.0, s / 100.0, 1.0)
		_t = null
