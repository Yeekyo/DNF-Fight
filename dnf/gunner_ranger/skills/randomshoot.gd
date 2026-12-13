extends DnfSkill
## 9 乱射  指令：→←→ + X（X 连按增加发数）   决斗场 Lv16  CD 25s
## 数值（level row [64, 12, 20]，static data [250, 10, 300, 100, 230, 115, 20, 225]）：
##   prop(0)=lv(0)=64   每发子弹攻击力 %（武器物攻）
##   prop(1)=lv(1)=12 ~ prop(2)=lv(2)=20  发射次数（基础 12 发，连按 X 每次 +1，最多 20）
##   sd(0)=250 估：乱射半径 px（判定框 = 自身两侧各 250、纵深 ±40、高 0~120）；其余 static data 未确认
## 动作：randomshoot.ani（19 帧，全程霸体；第 3/8/13/18 帧是 15000ms 保持帧 = 四个射击姿势，
##       每个姿势里由程序连续开枪，开完本姿势的份额再进入下一段）
## 子弹：即时范围判定（owner.area_hit），攻击信息用 BulletRevolver.atk（[damage] 浮 150）。
## 估：SHOT_INTERVAL_MS、判定框大小。

const SHOT_INTERVAL_MS := 55.0   # 估
const HOLDS := [3, 8, 13, 18]

var _info: DnfAttackInfo


func on_start() -> void:
	play("randomshoot")
	vars["total"] = int(prop(1, 12.0))
	vars["fired"] = 0
	vars["pose"] = 0
	vars["next_ms"] = 0.0
	_info = DnfAttackInfo.from_file(owner.cid, "po/attackinfo/bulletrevolver")
	_info.power(prop(0))
	_info.source = key
	_info.hitstop_ms = 0.0


func on_update(_dt: float) -> void:
	if owner.inp.pressed(DnfInput.Key.ATTACK):
		owner.inp.consume(DnfInput.Key.ATTACK)
		vars["total"] = mini(int(vars["total"]) + 1, int(prop(2, 20.0)))
	var a: DnfAni = owner.ani
	var pose := HOLDS.find(a.index)
	if pose < 0:
		return
	var total := int(vars["total"])
	var quota := int(ceil(float(total) * float(pose + 1) / HOLDS.size()))  # 到本姿势为止应开的累计发数
	if int(vars["fired"]) < quota:
		if t_ms >= float(vars["next_ms"]):
			vars["fired"] = int(vars["fired"]) + 1
			vars["next_ms"] = t_ms + SHOT_INTERVAL_MS
			var r := sd(0, 250.0)
			owner.area_hit([-r, -40, 0, r * 2.0, 80, 120], _info)
	elif t_ms >= float(vars["next_ms"]):
		if pose == HOLDS.size() - 1:
			finish()
		else:
			a.set_frame(a.index + 1)
