extends "res://dnf/mage_elementalist/mage_skill.gd"
## 55 天雷  指令：↑↓↑ + Z   决斗场 Lv22，CD 15s，读条 800ms（蓄气型，光属性）
## 数值（a~b = 未蓄气~满蓄气）：prop(0)~prop(1) 魔法攻击力 129~259%（每道闪电）；prop(2)~prop(3) 闪电次数上限 3~4；
##       prop(4) 满蓄气眩晕几率 100%；prop(5) 眩晕持续 2.724s；prop(6) 眩晕 Lv78；
##       游标移动距离 = sd(4) = 600px；游标最大维持时间 = sd(8)×0.001 = 2s。
##       [static data] = [800, 800, 1000, 0, 600, 500, 240, 200, 2000, 4, 100]。
## obj：po/thunderstrike（ThunderStrike.ani 9 帧，第 0~5 帧多个纵向攻击框，播完即消失；atk thunderstrike 光属性）。
## 原版：读条后出现游标，方向键移动游标，按 X 在游标处落下闪电，次数用完或时间到结束；
##       蓄气后闪电更强，满蓄气闪电次数 +1 且附带眩晕。
## 实现：施放者保持施法姿势控制游标；满蓄气时命中按几率眩晕（内核异常状态 stun）。
## 估：蓄气上限 = sd(2)=1s；游标初始位置 = 前方 CURSOR_X；游标速度 CURSOR_SPEED；两道闪电最小间隔 = sd(7)=200ms；
##     游标时间到仍有剩余次数时，按最小间隔在游标处自动落下剩余闪电（原版可能直接结束，估）。

const CURSOR_X := 100.0       # 估
const CURSOR_SPEED := 400.0   # 估：px/s
const FX := "character/mage/effect/animation/"
## 画面：游标期间在游标处常驻 thunderstrikearea（左上 1/4 椭圆，四向镜像拼整圈，贴地）；
##       每落一道闪电在手上播 thunderstrikeblast（电光爆散，与读条手上的 thunderstrikecast 同图）。

var _ring: Array = []


func setup() -> void:
	cast_motion = "throw_3"
	release_frame = 0
	charge_max_ms = sd(2, 1000.0)
	element = "light"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	phase = P_CUSTOM
	vars["cursor"] = owner.pos + Vector3(CURSOR_X * owner.facing, 0, 0)
	vars["left"] = int(prop(3, 4.0)) if full_charge() else int(prop(2, 3.0))
	vars["cur_ms"] = 0.0
	vars["next_ms"] = 0.0
	owner.inp.consume(K.ATTACK)
	_ring = ground_ring(vars["cursor"], FX + "thunderstrikearea.ani")


func on_custom_ani_end() -> void:
	owner.ani.set_frame(owner.ani.frame_count() - 1)
	owner.ani.paused = true


func on_tick(dt: float) -> void:
	if phase != P_CUSTOM:
		return
	vars["cur_ms"] = float(vars["cur_ms"]) + dt
	vars["next_ms"] = float(vars["next_ms"]) - dt
	var c: Vector3 = vars["cursor"]
	var s := dt / 1000.0
	var lim := sd(4, 600.0)
	c.x = clampf(c.x + owner.inp.axis_x() * CURSOR_SPEED * s, owner.pos.x - lim, owner.pos.x + lim)
	c.y = c.y + owner.inp.axis_y() * CURSOR_SPEED * 0.5 * s
	if owner.world:
		c.x = clampf(c.x, owner.world.stage_rect.position.x, owner.world.stage_rect.end.x)
		c.y = clampf(c.y, owner.world.stage_rect.position.y, owner.world.stage_rect.end.y)
	vars["cursor"] = c
	move_ring(_ring, c)
	var timeout := float(vars["cur_ms"]) >= sd(8, 2000.0)
	var want := false
	if owner.inp.pressed(K.ATTACK):
		owner.inp.consume(K.ATTACK)
		want = true
	if (want or timeout) and float(vars["next_ms"]) <= 0.0 and int(vars["left"]) > 0:
		_bolt(c)
	if int(vars["left"]) <= 0:
		finish()


func _bolt(at: Vector3) -> void:
	vars["left"] = int(vars["left"]) - 1
	vars["next_ms"] = sd(7, 200.0)
	var stun := full_charge()
	owner.fx_once({"ani": FX + "thunderstrikeblast.ani"})
	spawn_at("po/thunderstrike", Vector3(at.x, at.y, 0), owner.facing, {"pct": by_charge(prop(0), prop(1)),
		"on_hit": func(_o, t, _d):
			if stun:
				try_status(t, prop(4, 100.0), "stun", prop(5, 2.7) * 1000.0)})


func on_end(interrupted: bool) -> void:
	super.on_end(interrupted)
	kill_ring(_ring)
