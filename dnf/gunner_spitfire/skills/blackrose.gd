extends DnfSkill
## 70 黑玫瑰特种战队（觉醒）  指令：↑↑↓↓ + Z  决斗场 Lv1，CD 150s，MP 1000
## skl：“召唤出由四名女枪手组成的黑玫瑰特种战队给予自身强大的火力支援，效果持续一定时间。”
## 数值（level row [20000, 44, 11, 26, 66, 255, 263, 51, 2079, …]）：prop(0)=lv0×0.001 持续 20 秒；
##   [散弹兵罗占娜] prop(1)=lv1 物理 44（固定）、prop(2)=lv6×0.1 眩晕几率 26.3%、prop(3)=lv7 眩晕 Lv51、prop(4)=lv8×0.001 眩晕 2.079 秒；
##   [突击兵阿娜卡] prop(5)=lv2 物理 11；[突击兵欧比娅] prop(6)=lv3 物理 26；[榴弹兵艾米妲] prop(7)=lv5 爆炸范围 255px、prop(8)=lv4 魔法 66。
##   说明里没有 %，都是固定伤害（fixed_part 通道）。
## obj：blackroseshotgun / blackroserifle1 / blackroserifle2 / blackrosegrenade（无 basic motion；etc：appear 720ms → stay → attack → move →
##      disappear），子弹 blackrosebulletshotgun（前方 173 宽攻击框）/ blackrosebulletrifle（rifle1 单帧框）/ blackrosebulletgrenade
##      （飞行 → bomb1 爆炸 4 帧）。blackrosemanager.obj 只有名字（管理器由程序实现）。
## 实现：blackrose.ani（召唤动作，霸体）施放时在身边召出四人（站位 SLOTS，估），跟随自己移动；出场动画后，各自在射程内
##   有敌人时按间隔攻击最近的敌人（射程 / 间隔为估：参考 [static data] 700 / 800 / 1000 / 3000 等，原版写在程序里），
##   20 秒后播消失动画离场。召唤动作第 12 帧（2710ms 的保持帧）之前结束技能。
## 估：站位、射程、攻击间隔、子弹速度、榴弹投掷轨迹。

const SOLDIERS := [
	{"obj": "po/blackroseshotgun", "name": "shotgun", "slot": Vector3(-55, -28, 0), "range": 260.0, "every": 1300.0},
	{"obj": "po/blackroserifle1", "name": "rifle1", "slot": Vector3(-55, 28, 0), "range": 520.0, "every": 450.0},
	{"obj": "po/blackroserifle2", "name": "rifle2", "slot": Vector3(-105, -14, 0), "range": 520.0, "every": 600.0},
	{"obj": "po/blackrosegrenade", "name": "grenade", "slot": Vector3(-105, 14, 0), "range": 420.0, "every": 3000.0},
]
const RIFLE_SPEED := 1100.0
const GRENADE_VZ := 380.0
const GRENADE_BASE := 120.0   # 估：榴弹爆炸框基准宽
const FOLLOW := 0.12


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.cur_atk = null
	play("animation/blackrose", "cast")
	owner.super_armor_ms = 1200.0
	_summon()


func on_frame(i: int, _f: Dictionary) -> void:
	owner.cur_atk = null   # 召唤动作本身的攻击框不结算（伤害全部来自队员）
	if i >= 12:
		finish()


func on_ani_end() -> void:
	finish()


func _summon() -> void:
	var life := prop(0, 20.0) * 1000.0
	for d in SOLDIERS:
		var s := spawn(d["obj"], d["slot"], {"motion": _m(d, 0), "life_ms": life + 1200.0})
		s.info = null
		s.vars["d"] = d
		s.vars["next"] = 900.0
		s.vars["end"] = life
		var me = self
		s.on_update_cb = func(o, dt): me._soldier(o, dt)


## 队员的 [etc motion]：0 appear 1 stay 2 attack 3 move 4 disappear
func _m(d: Dictionary, idx: int) -> String:
	var m: Array = DnfData.obj(owner.cid, d["obj"]).get("motions", {}).get("etc motion", [])
	return String(m[idx]) if idx < m.size() else ""


func _soldier(o, dt: float) -> void:
	var d: Dictionary = o.vars["d"]
	var me_o = owner
	# 跟随：站位随朝向镜像
	var slot: Vector3 = d["slot"]
	var want: Vector3 = me_o.pos + Vector3(slot.x * me_o.facing, slot.y, 0)
	o.pos = o.pos.lerp(Vector3(want.x, want.y, 0), FOLLOW)
	if o.vars.get("leaving", false):
		return
	if o.t_ms >= float(o.vars["end"]):
		o.vars["leaving"] = true
		o.set_motion(_m(d, 4))
		o.life_ms = o.t_ms + maxf(300.0, o.ani.total_ms())
		return
	var cur := String(o.ani.rel) if o.ani != null else ""
	if o.ani.finished and cur != _m(d, 1):
		o.set_motion(_m(d, 1))
		o.ani.loop = true
	o.vars["next"] = float(o.vars["next"]) - dt
	if float(o.vars["next"]) > 0.0:
		return
	var t = _nearest(o, float(d["range"]))
	if t == null:
		o.vars["next"] = 200.0
		return
	o.facing = 1 if t.pos.x >= o.pos.x else -1
	o.vars["next"] = float(d["every"])
	o.set_motion(_m(d, 2))
	_fire(o, d, t)


func _nearest(o, rng: float):
	var best = null
	var bd := INF
	for t in owner.world.enemies_of(owner):
		if t.state == DnfCharacter.State.DEAD:
			continue
		var dd: float = Vector2(t.pos.x - o.pos.x, (t.pos.y - o.pos.y) * 2.0).length()
		if dd <= rng and dd < bd:
			bd = dd
			best = t
	return best


func _fire(o, d: Dictionary, t) -> void:
	var muzzle: Vector3 = o.pos + Vector3(30 * o.facing, 0, 70)
	match String(d["name"]):
		"shotgun":
			var b := spawn("po/blackrosebulletshotgun", Vector3.ZERO, {"pct": 0.0, "fixed": prop(1, 44.0), "max_hits": 1})
			_place(b, muzzle, o.facing)
			b.info.power(0.0, prop(1, 44.0))
			var me = self
			b.on_hit_cb = func(_b, tt, _d): me.try_status(tt, me.prop(2, 26.3), "stun", me.prop(4, 2.079) * 1000.0)
		"rifle1", "rifle2":
			var fixed := prop(5, 11.0) if d["name"] == "rifle1" else prop(6, 26.0)
			var b := spawn("po/blackrosebulletrifle", Vector3.ZERO, {"pct": 0.0, "fixed": fixed, "pierce": false,
				"life_ms": float(d["range"]) / RIFLE_SPEED * 1000.0})
			_place(b, muzzle, o.facing)
			b.info.power(0.0, fixed)
			var aim: Vector3 = t.pos + Vector3(0, 0, 60)
			b.vel = (aim - muzzle).normalized() * RIFLE_SPEED
			b.ani.loop = true
		"grenade":
			var g := spawn("po/blackrosebulletgrenade", Vector3.ZERO, {"gravity": 1.0, "life_ms": 3000.0})
			_place(g, muzzle, o.facing)
			g.info = null
			var t_fly := 2.0 * GRENADE_VZ / DnfConst.GRAVITY
			g.vel = Vector3((t.pos.x - muzzle.x) / t_fly, (t.pos.y - muzzle.y) / t_fly, GRENADE_VZ)
			var me = self
			g.on_update_cb = func(gg, _dt): me._grenade_land(gg)


func _place(b, at: Vector3, face: int) -> void:
	b.pos = at
	b.facing = face
	if b.info != null:
		b.info.source = key


func _grenade_land(g) -> void:
	if g.vars.get("bomb", false) or g.pos.z > 0.0 or g.t_ms < 60.0:
		return
	g.vars["bomb"] = true
	g.pos.z = 0.0
	g.vel = Vector3.ZERO
	g.gravity = 0.0
	g.set_motion("po/animation/blackrosebulletgrenadebomb1", "po/attackinfo/blackrosebulletgrenade")
	g.info.power(0.0, prop(8, 66.0))
	g.info.source = key
	var s := prop(7, 255.0) / GRENADE_BASE
	g.scale_boxes(s, s, 1.0)
	g.life_ms = g.t_ms + g.ani.total_ms()
