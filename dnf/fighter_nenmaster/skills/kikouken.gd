extends DnfSkill
## 16 螺旋念气场  指令：←↓→ + Z  决斗场 Lv13，CD 20s，MP 244.78，施放 700ms
## 数值：prop(0)=lv4 念气场大小比率 110%  prop(1)=lv0 魔法攻击力 108%（每段）  prop(2)=lv1×0.1 感电几率 56.6%
##   prop(3)=lv5×0.001 感电持续 7 秒  prop(4)=lv6 感电攻击力 49（固定）  prop(5)=lv2 感电 Lv65；[static data] 1200（含义不明）。
## 原版：双手推出旋转的念气场（passiveobject/character/fighter/energyfield.obj：14 帧×70ms，第 1~10 帧攻击框
##   [-80,-30,-63,220,60,126]，光属性魔法，推 50 浮空 100；[etc motion] 前景 energyfieldfront、收尾 energyfieldboom），
##   多段命中并按几率感电。
## 实现：chr [throw motion 2-x]（summon1 → summon2）施放，第 2 段起手时在身前生成念气场，按大小比率放大；
##   同一目标每 HIT_MS 可再命中一次（多段）。
## 估：HIT_MS、生成偏移 FRONT。

## 特效：throw_2-1（蓄气）期间手部聚气 energycharge（8×70 循环），切到 throw_2-2 推出时清掉。
const CHARGE_FX := "character/fighter/effect/animation/energycharge.ani"

const HIT_MS := 140.0
const FRONT := 20.0

var _spawned := false


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_spawned = false
	phase = 0
	owner.play_motion("throw_2-1", 0, "cast")
	owner.set_buff_fx("kikouken_charge", {"loop": [{"ani": CHARGE_FX}]})


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		owner.clear_buff_fx("kikouken_charge")
		owner.play_motion("throw_2-2", 0, "cast")
		if not _spawned:
			_spawned = true
			var p := spawn("energyfield", Vector3(FRONT, 0, 0), {"pct": prop(1, 108.0), "hit_interval_ms": HIT_MS,
				"on_hit": func(_o, target, _dmg): try_status(target, prop(2, 56.6), "lightning", prop(3, 7.0) * 1000.0,
					{"dmg": prop(4, 49.0), "lv": prop(5, 65.0)})})
			owner.scale_object_boxes(p, prop(0, 110.0) / 100.0)
		return
	finish()


func on_end(_interrupted: bool) -> void:
	owner.clear_buff_fx("kikouken_charge")
