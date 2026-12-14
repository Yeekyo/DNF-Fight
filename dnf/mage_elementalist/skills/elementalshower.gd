extends "res://dnf/mage_elementalist/mage_skill.gd"
## 74 属性轰炸（觉醒，大魔导师）  指令：↑↑↓↓ + Z   决斗场 Lv1，CD 150s，MP 1000，读条 1.5s
## 数值：prop(0) 元素结晶魔法攻击力 4%；prop(1) 爆炸魔法攻击力 18%；prop(2) 最终元素结晶 11%；prop(3) 最终爆炸 44%；
##       prop(4) 元素结晶数量 40；最终元素结晶数量 = sd(10) = 5；prop(6) 砸落间隔 0.25s；
##       prop(7) 魔法阵 X 轴移动速度 250%；prop(8) 魔法阵 Y 轴移动速度 120%。（决斗场数值，百分比偏低是 [pvp] 段原值）
##       [static data] 前段 = [0, 2500, 0, 0, 0, 400, 200, 400, 10, 800, 5, 130, 130, 160, ...]，后段是“技能 id, 组”成对表（用途不明）。
## obj：po/elementalshower{fire,water,light,dark}（basic motion = XxxDrop.ani：第 0 帧 delay=10000 下落保持帧（高 221 攻击框），
##      落地后第 1 帧冲击、第 2 帧 1000ms 停留、第 3 帧 [SET FLAG]1 → 爆炸 XxxExp.ani（[etc motion]，攻击框）；
##      atk 下落 po/attackinfo/elementalshowerXxxdrop、爆炸 elementalshowerXxxexp（生成器漏掉，已写入 data_extra.txt））。
## 原版：读条后施放者原地引导，脚下出现魔法阵（方向键移动），四种属性的元素结晶不断从天而降砸向魔法阵范围，
##       落地一段时间后爆炸造成二次伤害；最后落下更强的最终结晶。
## 实现：引导时间 = sd(1)=2500ms（估），每 prop(6) 秒一波、每波四属性各 1 颗 → 2500/250×4 = 40 颗 = prop(4)，与数据吻合；
##       然后落下 sd(10)=5 颗最终结晶。整个技能霸体（估）。
## 估：魔法阵初始位置（前方 CIRCLE_X）、魔法阵范围半宽/半高 = sd(5)/2、sd(6)/2、结晶下落高度 sd(7)=400、下落速度 sd(9)=800。

const ELEMS := ["fire", "water", "light", "dark"]
const CIRCLE_X := 100.0  # 估
const END_WAIT_MS := 1700.0  # 最终结晶落地+停留+爆炸的大致时间（0.5+1.1+0.1）
## 画面：引导期间在魔法阵位置常驻 elementalshowerarea（与天雷游标同图，左上 1/4 椭圆，四向镜像拼整圈，贴地），技能结束时撤掉。
const AREA_FX := "character/mage/effect/animation/elementalshowerarea.ani"

var _ring: Array = []


func setup() -> void:
	cast_motion = "throw_3"
	release_frame = 0


func on_start() -> void:
	owner.super_armor_ms = 1e9
	begin_cast()


func on_release() -> void:
	phase = P_CUSTOM
	vars["circle"] = owner.pos + Vector3(CIRCLE_X * owner.facing, 0, 0)
	vars["ch_ms"] = 0.0
	vars["wave_ms"] = 0.0
	vars["final"] = -1.0
	_ring = ground_ring(vars["circle"], AREA_FX)


func on_custom_ani_end() -> void:
	owner.ani.set_frame(owner.ani.frame_count() - 1)
	owner.ani.paused = true


func on_tick(dt: float) -> void:
	if phase != P_CUSTOM:
		return
	var s := dt / 1000.0
	var c: Vector3 = vars["circle"]
	c.x += owner.inp.axis_x() * DnfConst.WALK_X * prop(7, 250.0) / 100.0 * s
	c.y += owner.inp.axis_y() * DnfConst.WALK_Y * prop(8, 120.0) / 100.0 * s
	if owner.world:
		var r: Rect2 = owner.world.stage_rect
		c.x = clampf(c.x, r.position.x, r.end.x)
		c.y = clampf(c.y, r.position.y, r.end.y)
	vars["circle"] = c
	move_ring(_ring, c)
	vars["ch_ms"] = float(vars["ch_ms"]) + dt
	if float(vars["final"]) < 0.0:
		vars["wave_ms"] = float(vars["wave_ms"]) - dt
		if float(vars["wave_ms"]) <= 0.0:
			vars["wave_ms"] = prop(6, 0.25) * 1000.0
			for e in ELEMS:
				_drop(e, c, prop(0), prop(1))
		if float(vars["ch_ms"]) >= sd(1, 2500.0):
			vars["final"] = 0.0
			for k in int(sd(10, 5.0)):
				_drop(ELEMS[k % 4], c, prop(2), prop(3))
	else:
		vars["final"] = float(vars["final"]) + dt
		if float(vars["final"]) >= END_WAIT_MS:
			finish()


func _drop(e: String, c: Vector3, drop_pct: float, exp_pct: float) -> void:
	var hw := sd(5, 400.0) / 2.0
	var hd := sd(6, 200.0) / 2.0
	var at := c + Vector3(rng().randf_range(-hw, hw), rng().randf_range(-hd, hd) * 0.5, sd(7, 400.0))
	var me = self
	var p := spawn_at("po/elementalshower" + e, at, owner.facing, {
		"vel": Vector3(0, 0, -sd(9, 800.0)), "life_ms": 5000.0, "pct": drop_pct,
		"on_update": func(o, _dt): me._crystal(o, e, exp_pct),
	})
	p.vars["st"] = 0


func _crystal(o, e: String, exp_pct: float) -> void:
	match int(o.vars["st"]):
		0:
			o.ani.hold()
			if o.pos.z <= 0.0:
				o.pos.z = 0.0
				o.vel = Vector3.ZERO
				o.ani.set_frame(1)
				o.vars["st"] = 1
		1:
			if o.ani.finished or o.ani.flag() == 1:
				o.vars["st"] = 2
				set_obj_motion(o, "po/animation/elementalshower/%sexp" % e)
				var info := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/elementalshower%sexp" % e)
				info.power(exp_pct)
				info.source = key
				o.info = info
				o.hit_count.clear()
				o.life_ms = o.t_ms + o.ani.total_ms()


func on_end(interrupted: bool) -> void:
	super.on_end(interrupted)
	owner.super_armor_ms = 0.0
	kill_ring(_ring)
