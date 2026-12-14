extends DnfSkill
## 元素师技能基类（不设 class_name，技能脚本用 extends "res://dnf/mage_elementalist/mage_skill.gd"）。
##
## 施法类技能的通用流程（原版魔法师“读条 → 蓄气 → 释放”）：
##   P_CAST   读条：播放 chr [throw motion] X-1（cast_motion），时长 = skl [casting time] / 施放速度，
##            期间被打（非霸体）即被打断（DnfCharacter.take_hit 会 end_skill）。
##   P_CHARGE 蓄气：读条结束时仍按住技能键 Z（Key.SKILL）则继续蓄气，松开或到达上限立即释放；
##            上限 = charge_max_ms × mods.charge_rate（魔法记忆/魔法秀缩短）。
##            学了“移动施法”时蓄气中可以按 mods.move_on_cast 的比率移动（期间受伤增加，见职业脚本）。
##   P_RELEASE 释放：播放 X-2，在 release_frame 帧调用 on_release()，动作结束 after_release_end()（默认 finish）。
## charge = 0..1 蓄气比例；数值用 by_charge(最小, 最大) 在“未蓄气 ~ 达蓄气上限”之间插值（原版说明里的 a~b）。
##
## 另外提供：（命中后限定可取消的技能用内核 DnfSkill.cancel_into）、冷却缩减（mods.cool_rate）、
## 计时器对象（buff 计时/召唤物逻辑）、敌人查找、投射物换动画等小工具。

const K := DnfInput.Key
enum { P_CAST = 0, P_CHARGE = 1, P_RELEASE = 2, P_CUSTOM = 3 }

## 读条/释放动作（chr motion 名，不带 -1/-2）：throw_1 单手、throw_2 双手、throw_3 大施法、throw_4 眨眼
var cast_motion := "throw_1"
## 释放动作第几帧放出（0 = 立即）
var release_frame := 0
## 蓄气上限（ms，0 = 不可蓄气）
var charge_max_ms := 0.0
var charge := 0.0
## 元素属性（fire/water/light/dark），给“元素点燃”统计徽章用
var element := ""
var _released := false


# ------------------------------------------------------------------ 覆写点（子类）
## 释放瞬间：生成投射物等
func on_release() -> void:
	pass


## 释放动作结束
func after_release_end() -> void:
	finish()


## 每帧附加逻辑（on_update 已被基类占用，子类用这个）
func on_tick(_dt: float) -> void:
	pass


## P_CUSTOM 阶段 ani 结束（buff 类：未生效则先生效）
func on_custom_ani_end() -> void:
	if vars.has("buff_ms") and not vars.get("buffed", true):
		vars["buffed"] = true
		on_buff()
	finish()


## Buff 类技能生效瞬间（begin_buff 之后，读条时间到时调用）
func on_buff() -> void:
	pass


# ------------------------------------------------------------------ 通用逻辑
func start_cooldown(ms := -1.0) -> void:
	super.start_cooldown(ms)
	cooldown_ms *= float(owner.mods.get("cool_rate", 1.0))


func cast_time_ms() -> float:
	var v = data.get("casting_time_ms")
	var base := 0.0 if v == null else float(v)
	return base / maxf(0.1, owner.rate("cast"))


func eff_charge_max() -> float:
	return charge_max_ms * float(owner.mods.get("charge_rate", 1.0))


func by_charge(a: float, b: float) -> float:
	return lerpf(a, b, charge)


func full_charge() -> bool:
	return charge_max_ms > 0.0 and charge >= 0.999


## 开始读条（施法技能在 on_start 里调用）
func begin_cast() -> void:
	phase = P_CAST
	charge = 0.0
	_released = false
	vars["cast_ms"] = cast_time_ms()
	vars["charge_ms"] = 0.0
	if owner.is_grounded():
		owner.vel = Vector3.ZERO
	owner.play_motion(cast_motion + "-1", 0, "cast")


## Buff/召唤类：播放 buff（或指定）动作，读条时间到时 on_buff()，动作结束 finish()。
func begin_buff(motion := "buff") -> void:
	phase = P_CUSTOM
	vars["buff_ms"] = cast_time_ms()
	vars["buffed"] = false
	if owner.is_grounded():
		owner.vel = Vector3.ZERO
	owner.play_motion(motion, 0, "cast")


func release() -> void:
	phase = P_RELEASE
	owner.mods.erase("cast_moving")
	if owner.is_grounded():
		owner.vel.x = 0.0
		owner.vel.y = 0.0
	owner.play_motion(cast_motion + "-2", 0, "cast")
	if not _released and owner.ani.index >= release_frame:
		_do_release()


func _do_release() -> void:
	_released = true
	on_release()


func on_update(dt: float) -> void:
	match phase:
		P_CAST:
			if t_ms >= float(vars.get("cast_ms", 0.0)):
				if charge_max_ms > 0.0 and owner.inp.is_held(K.SKILL):
					phase = P_CHARGE
				else:
					release()
		P_CHARGE:
			vars["charge_ms"] = float(vars.get("charge_ms", 0.0)) + dt
			var m := eff_charge_max()
			charge = clampf(float(vars["charge_ms"]) / m, 0.0, 1.0) if m > 0.0 else 1.0
			_charge_move()
			if not owner.inp.is_held(K.SKILL) or charge >= 1.0:
				release()
		P_CUSTOM:
			if vars.has("buff_ms") and not vars.get("buffed", true) and t_ms >= float(vars["buff_ms"]):
				vars["buffed"] = true
				on_buff()
	on_tick(dt)


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == P_RELEASE and not _released and i >= release_frame:
		_do_release()


func on_ani_end() -> void:
	match phase:
		P_CAST, P_CHARGE:
			# 读条/蓄气动作比读条时间短：停在最后一帧
			owner.ani.set_frame(owner.ani.frame_count() - 1)
			owner.ani.paused = true
		P_RELEASE:
			if not _released:
				_do_release()
			after_release_end()
		_:
			on_custom_ani_end()


func on_end(_interrupted: bool) -> void:
	owner.mods.erase("cast_moving")


## 移动施法：蓄气中可移动（速度 × mods.move_on_cast）
func _charge_move() -> void:
	var r := float(owner.mods.get("move_on_cast", 0.0))
	if r <= 0.0 or not owner.is_grounded():
		return
	var ax: int = owner.inp.axis_x()
	var ay: int = owner.inp.axis_y()
	owner.vel.x = ax * DnfConst.WALK_X * owner.rate("move") * r
	owner.vel.y = ay * DnfConst.WALK_Y * owner.rate("move") * r
	if ax != 0 or ay != 0:
		owner.mods["cast_moving"] = true
	else:
		owner.mods.erase("cast_moving")


# ------------------------------------------------------------------ 工具
## 生成的对象归属本技能（技能结束后才生成的爆炸等也算本技能命中）
func spawn(obj_rel: String, offset := Vector3.ZERO, params := {}) -> DnfPassiveObject:
	var p := super.spawn(obj_rel, offset, params)
	p.skill = self
	return p


## 在世界坐标生成（不按朝向镜像 offset）
func spawn_at(obj_rel: String, at: Vector3, face: int, params := {}) -> DnfPassiveObject:
	var p := DnfPassiveObject.new()
	p.setup(owner, obj_rel, at, face, params)
	p.skill = self
	if p.info != null:
		p.info.source = key
	if owner.world:
		owner.world.add_object(p)
	return p


## 不可见、无攻击的计时器对象：每帧 upd(obj, dt)，结束 end(obj)。用于 buff 计时、召唤物/游标逻辑。
func timer(ms: float, upd: Callable = Callable(), end: Callable = Callable()) -> DnfPassiveObject:
	var p := spawn_at("po/decoy", owner.pos, owner.facing, {"life_ms": ms, "on_update": upd, "on_end": end})
	p.info = null
	p.visible = false
	p.follow_owner = true
	return p


## 限时修正 owner.mods[key]：mul=true 乘算（恢复时除回），否则加算
func timed_mod(ms: float, mkey: String, value: float, mul := false) -> void:
	var m: Dictionary = owner.mods
	if mul:
		m[mkey] = float(m.get(mkey, 1.0)) * value
	else:
		m[mkey] = float(m.get(mkey, 0.0)) + value
	timer(ms, Callable(), func(_o):
		if mul:
			m[mkey] = float(m.get(mkey, 1.0)) / value
		else:
			m[mkey] = float(m.get(mkey, 0.0)) - value)


func enemies() -> Array:
	return owner.world.enemies_of(owner) if owner.world else []


## 以 at 为原点的 box（[x,y,z,w,d,h]）碰到的第一个可被命中的敌人
func touching(at: Vector3, face: int, box: Array):
	var wb := DnfBox.list_to_world([box], at, face)
	for t in enemies():
		if t.is_invincible() or t.state == DnfCharacter.State.DEAD:
			continue
		if DnfBox.any_overlap(wb, t.world_dmg_boxes()):
			return t
	return null


## 距 from 最近的敌人（max_dist ≤ 0 不限）
func nearest_enemy(from: Vector3, max_dist := 0.0):
	var best = null
	var bd := INF
	for t in enemies():
		if t.state == DnfCharacter.State.DEAD:
			continue
		var d := Vector2(t.pos.x - from.x, (t.pos.y - from.y) * 2.0).length()
		if d < bd and (max_dist <= 0.0 or d <= max_dist):
			bd = d
			best = t
	return best


## 投射物换动画（原版 obj 的 [etc motion]），可同时按 scale 缩放攻击框
func set_obj_motion(o: DnfPassiveObject, rel: String, scale := 1.0) -> void:
	o.set_motion(rel)
	scale_obj_boxes(o, scale)


## 只显示的地面魔法阵（原版图只有左上 1/4 椭圆，程序四向镜像拼整圈，如天雷游标 thunderstrikearea、属性轰炸 elementalshowerarea）：
## 在世界坐标 at 生成两个朝向相反的空物件（左右镜像），各挂 原图 + vflip 两层贴地常驻循环。返回 [物件, 物件]，用 move_ring / kill_ring 控制。
## （不用 mirror 键：贴地层每帧被渲染层按物件朝向覆盖 facing，ground + mirror 组合不生效，所以拆成两个反向物件。）
func ground_ring(at: Vector3, ani_path: String, ms := 60000.0) -> Array:
	var objs: Array = []
	for f in [1, -1]:
		var o := spawn_at("", Vector3(at.x, at.y, 0.0), f, {"life_ms": ms})
		o.info = null
		o.set_buff_fx("ring", {"loop": [{"ani": ani_path, "ground": true}, {"ani": ani_path, "ground": true, "vflip": true}]})
		objs.append(o)
	return objs


func move_ring(objs: Array, at: Vector3) -> void:
	for o in objs:
		if is_instance_valid(o) and not o.dead:
			o.pos = Vector3(at.x, at.y, 0.0)


func kill_ring(objs: Array) -> void:
	for o in objs:
		if is_instance_valid(o) and not o.dead:
			o.kill()
	objs.clear()


## 按“大小比率”缩放投射物攻击框（横向/纵深以框中心缩放，高度从框底向上缩放）。
## 原版大小比率作用于整个对象（图像与判定框一起缩放）。ani 数据是缓存共享的，这里深拷贝后再改。
func scale_obj_boxes(o: DnfPassiveObject, s: float) -> void:
	if o != null and absf(s - 1.0) >= 0.01:
		o.scale_boxes(s)


## 智力 → 魔法攻击力百分比（估：DNF 魔攻 ≈ 基础 × (1 + 智力/250)，公平决斗场智力未知，按 10 智力 ≈ +1% 处理）
static func int_to_matk_pct(n: float) -> float:
	return n * 0.1


## 力量 → 物理攻击力百分比（估，同上）
static func str_to_patk_pct(n: float) -> float:
	return n * 0.1
