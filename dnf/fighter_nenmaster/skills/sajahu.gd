extends DnfSkill
## 15 狮子吼  指令：↓↑ + Z  决斗场 Lv21，CD 20s，MP 215.65，施放 700ms（skl [casting time]）
## 数值（level property 三元组）：prop(0)=lv0 攻击范围比率 134%  prop(1)=lv3 魔法攻击力 387%
##   prop(2)=lv1×0.1 眩晕几率 70.3%  prop(3)=lv4×0.001 眩晕持续 3.548 秒  prop(4)=lv2 眩晕 Lv76；[static data] 800（含义不明，未用）。
## 原版：原地大吼，脚下冲击波（passiveobject/character/fighter/roarstun.obj：[bottom] 贴地，13 帧×55ms，
##   第 3~12 帧攻击框 ±90×129，attackinfo/roarstun 魔法、推 10）范围内敌人受伤并按几率眩晕。
## 实现：chr [buff motion] 起手，ROAR_AT 时生成 roarstun（攻击框按范围比率放大，同一目标只吃一次），命中按几率眩晕。
## 估：ROAR_AT（吼出时刻，取 buff 动作 8×80ms 的第 3 帧）；skl 不引用专用身体动作，用 buff motion。

const ROAR_AT := 240.0
## 特效：大号“喝”字 roarstun1 / roarstun2（首帧 100ms 空，随后 150/70/15ms），起手时跟随本体播放两层。
const ROAR_FX := "character/fighter/effect/animation/"

var _done := false


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_done = false
	owner.play_motion("buff", 0, "cast")
	owner.fx_once({"ani": ROAR_FX + "roarstun1.ani"})
	owner.fx_once({"ani": ROAR_FX + "roarstun2.ani"})


func on_update(_dt: float) -> void:
	if not _done and t_ms >= ROAR_AT:
		_done = true
		var r := prop(0, 134.0) / 100.0
		var p := spawn("roarstun", Vector3.ZERO, {"pct": prop(1, 387.0), "max_hits": 1,
			"on_hit": func(_o, target, _dmg): try_status(target, prop(2, 70.3), "stun", prop(3, 3.548) * 1000.0, {"lv": prop(4, 76.0)})})
		owner.scale_object_boxes(p, r)


func on_ani_end() -> void:
	finish()
