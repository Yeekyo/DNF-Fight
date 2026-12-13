extends DnfSkill
## 27 RX-78 追击者 Robot RX-78 LandRunner  指令：↓(按住) + Z   决斗场 Lv15  CD 2.5s  施放时间 300ms
## 原版：放出诱导型自爆机器人，追踪敌人后自爆，对周围造成火属性魔法伤害。
## 数值（level row [33, 234, 7000, 23]，static data [300, 105]）：
##   prop(0)=lv(0)=33   机器人等级（只影响机器人自身属性，未使用）
##   prop(1)=lv(2)×0.001=7.0  持续时间（秒，到时自爆）
##   prop(2)=lv(1)=234  魔法攻击力 %     prop(3)=lv(3)=23 固定伤害
##   sd(0)=300 估：机器人移动速度 px/s；sd(1)=105 未确认
## 动作：setrobot.ani（150ms）—— 先以 ×0.5 速播放作为 300ms 施放时间，再正常播放一遍放下机器人。
## 机器人本体是怪物（pvf 里没有 RX-78 的 obj），这里用 rx78explosion.obj 生成一个“无攻击框”的追踪对象
## （动作借用 setrobot.ani，没有攻击框），接触敌人（距离 ≤ CONTACT）或到时后原地切换为
## fireexplosion.ani（400ms，130×80×100 攻击框）+ rx78explosion.atk（火属性魔法 [damage] 推 50 浮 100）。
## 估：CONTACT、机器人速度。

const CONTACT := 45.0   # 估
const EXPLOSION_ANI := "ext/passiveobject/common/animation/fireexplosion"


func on_start() -> void:
	var a: DnfAni = play("setrobot", "cast")
	a.speed *= a.total_ms() / maxf(1.0, cool_cast_ms())


func cool_cast_ms() -> float:
	var v = data.get("casting_time_ms")
	return 300.0 if v == null else float(v)


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("setrobot", "cast")
		var r = spawn("rx78explosion", Vector3(40, 0, 0), {
			"motion": "animation/setrobot", "life_ms": prop(1, 7.0) * 1000.0 + 500.0,
			"pct": prop(2), "fixed": prop(3), "on_update": _robot_update})
		r.vars["exploded"] = false
	else:
		finish()


func _robot_update(o, dt: float) -> void:
	if o.vars.get("exploded", false):
		return
	var t = null
	for e in o.world.enemies_of(o):
		if t == null or o.pos.distance_to(e.pos) < o.pos.distance_to(t.pos):
			t = e
	var timeout: bool = o.t_ms >= prop(1, 7.0) * 1000.0
	if t != null and not timeout:
		var d: Vector3 = t.pos - o.pos
		d.z = 0.0
		if d.length() <= CONTACT:
			_explode(o)
			return
		var step: Vector3 = d.normalized() * sd(0, 300.0) * dt / 1000.0
		o.pos += step
		o.facing = 1 if d.x >= 0.0 else -1
	elif timeout:
		_explode(o)


func _explode(o) -> void:
	o.vars["exploded"] = true
	o.ani = DnfAni.new(DnfData.ani(o.cid, EXPLOSION_ANI), EXPLOSION_ANI)
	o.vel = Vector3.ZERO
	o.life_ms = o.t_ms + o.ani.total_ms()
