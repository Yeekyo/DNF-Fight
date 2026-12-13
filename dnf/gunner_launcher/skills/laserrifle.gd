extends "res://dnf/gunner_launcher/launcher_skill.gd"
## 39 激光炮  指令：→→ + Z   决斗场 Lv25，CD 5.5s，MP 218
## 数值：prop(0)=lv(1) 物理攻击力 313% + prop(1)=lv(0) 261；sd = [300, 900, 100]。
## 动作：subweaponfrontonce1（取出）→ subweaponfrontonce2（发射后收起），武器图层 effect/subweapon/laserrifleeffect/frontonce*
##       （skill_fx 按 key 过滤）。
## obj：passiveobject/character/gunner/subweaponbulletlaser.obj（镭射本体，[etc motion] laserfire：9 帧 630ms，
##      第 2~6 帧攻击，第 3 帧起判定框长 10170px = 贯穿全屏），atk subweaponbulletlaser。
## 实现：出手时在枪口生成镭射（laserfire），同一目标只吃一次。估：枪口位置 MUZZLE。蓄气版（chargedlaser*）是后期强化，未用。

const MUZZLE := Vector3(70, 0, 70)   # 估


func on_start() -> void:
	begin_once()


func on_ani_end() -> void:
	if not once_ani_end():
		finish()


func on_fire() -> void:
	var beam := spawn("po/subweaponbulletlaser", MUZZLE, {"motion": "po/animation/laserrifle/laserfire", "pct": prop(0, 313.0),
		"fixed": prop(1, 261.0), "max_hits": 1})
	_draw_beam(beam)


## 光束画面：laserfire 只画枪口起始段（图在原点左侧收尾）；原版程序把中段 lasertile（图宽 100，从原点向前）
## 沿光束一节节平铺，末端接 laserend，三段同时长（9 帧 630ms）。判定长 10170 贯穿全屏，画面铺满一屏即可。
const BEAM_FX := "passiveobject/character/gunner/animation/laserrifle/"
const BEAM_TILE_W := 100.0
const BEAM_TILES := 9


func _draw_beam(beam) -> void:
	if beam == null or owner.world == null:
		return
	for k in BEAM_TILES:
		owner.world.play_fx(BEAM_FX + "lasertile.ani", beam.pos + Vector3(BEAM_TILE_W * k * owner.facing, 0, 0), owner.facing)
	owner.world.play_fx(BEAM_FX + "laserend.ani", beam.pos + Vector3(BEAM_TILE_W * BEAM_TILES * owner.facing, 0, 0), owner.facing)
