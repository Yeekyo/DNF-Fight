extends DnfSkill
## 76 闪击地雷  指令：↓↓ + Z  决斗场 Lv30，CD 8s，MP 205.51
## skl：“在地面安装闪击地雷，使碰撞到闪击地雷的敌人进入眩晕状态并受到无属性物理伤害。”
## 数值（level row [287, 284, 864, 81, 2660]，static [200, 3500, 140, 300, 200]）：prop(0)=lv0 物理攻击力 287%；
##   prop(1)=lv1 眩晕范围 284px；prop(2)=lv2×0.1 眩晕几率 86.4%；prop(3)=lv3 眩晕 Lv81；prop(4)=lv4×0.001 眩晕 2.66 秒；
##   prop(5)=sd1×0.001 地雷存在时间上限 3.5 秒。
## obj：flashmine.obj（waitbody 16 帧安装，etc waitlight 等待闪光；爆炸 exphit 有攻击框 + expbody / explight / expeffect 画面；
##   [attack info] FlashMineWait.atk，[etc attack info] FlashMineStun.atk：物理、[none]）。
## 实现：throw2 动作第 2 帧在身前 PLACE_X 安装；安装动画播完后进入待机（waitlight1 循环），敌人进入 TRIGGER_R 内即爆炸：
##   exphit + FlashMineStun.atk（prop(0)%），框按 prop(1) ÷ 284 缩放（估：原框宽 400 对应说明的 284px），命中按几率眩晕。
##   存在超过 prop(5) 未触发则消失。

const PLACE_X := 50.0     # 估
const TRIGGER_R := 45.0   # 估：触发半径（横向）
const TRIGGER_D := 25.0   # 估：触发纵深


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("throw2")


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 2 and not vars.get("placed", false):
		vars["placed"] = true
		var m := spawn("flashmine", Vector3(PLACE_X, 0, 0), {"life_ms": prop(5, 3.5) * 1000.0, "on_update": _mine_update})
		m.pos.z = 0.0
		m.info = null


func on_ani_end() -> void:
	finish()


func _mine_update(o, _dt: float) -> void:
	if o.vars.get("exploded", false):
		return
	if not o.vars.get("armed", false):
		if o.ani.finished:
			o.vars["armed"] = true
			# 等待：本体停在安装完的最后一帧 + 指示灯 waitlight2 循环闪烁（原版成对图层；之前切到 waitlight1，
			# 它只有最后一帧有图，等待期间地雷本体整个看不见）。只改画面，判定不变（等待阶段本来就没有攻击框）
			o.set_buff_fx("led", {"loop": [{"ani": "passiveobject/character/gunner/animation/flashmine/waitlight2.ani"}]})
		return
	for t in o.world.enemies_of(owner):
		if t.state != DnfCharacter.State.DEAD and absf(t.pos.x - o.pos.x) <= TRIGGER_R and absf(t.pos.y - o.pos.y) <= TRIGGER_D \
				and t.pos.z < 40.0:
			_explode(o)
			return


func _explode(o) -> void:
	o.vars["exploded"] = true
	o.clear_buff_fx("led")
	o.set_motion("po/animation/flashmine/exphit", "po/attackinfo/flashminestun")
	o.info.power(prop(0, 287.0))
	o.info.source = key
	var s := prop(1, 284.0) / 284.0
	o.scale_boxes(s, s, 1.0, false)
	o.life_ms = o.t_ms + o.ani.total_ms() + 50.0
	for fx in ["expbody", "explight", "expeffect"]:
		o.world.play_fx("passiveobject/character/gunner/animation/flashmine/%s.ani" % fx, o.pos, o.facing)
	var me = self
	o.on_hit_cb = func(_o, t, _d): me.try_status(t, me.prop(2, 86.4), "stun", me.prop(4, 2.66) * 1000.0)
