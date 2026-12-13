extends "res://dnf/mage_elementalist/mage_skill.gd"
## 56 冰墙（skl 名乱码“쪩闲”，英文 Chilling Fence）  指令：↓↓ + Z   决斗场 Lv10，CD 15s，读条 869.57ms（冰属性）
## 数值（level property 文字是 big5 乱码，按顺序）：prop(0) 魔法攻击力 %（lv0=185）；prop(1) 持续时间 s（lv1×0.001=5.241）；
##       prop(2) 冰墙 HP（lv2=3903）；prop(3) 移动速度减少率 %（31.4）；prop(4) 攻击速度减少率 %（31.4）。
##       [static data] = [800, 150, 300, 180, 150]（含义未标注）。
## obj：po/wallofice（[etc motion] Front1/2/3、Side1/2、Back1/2；*1 = 升起（前 3~4 帧攻击框，用 .[pvp] 版），
##      *2 = 第 8 帧 delay=99999 保持帧（存在期间），Front3 = 碎裂）；atk 取 po/walloficemgr 的 po/attackinfo/wallofice（冰属性，推 200）。
##      walloficeex / walloficemgrex / animation/walloficeex* 是后期版本（冰墙强化），不用。
## 原版：在自身四周升起冰墙，把墙内外的敌人弹开并造成冰属性伤害；冰墙阻挡敌人，进入冰墙范围的敌人减速。
## 实现：前/后/上/下四面墙，升起时造成一次伤害；保持 prop(1) 秒后碎裂。
## 每面墙 HP = prop(2)，可被敌人打碎；挡住敌方投射物和敌人移动；命中的敌人减速 SLOW_MS（估）。
## 估：墙到施放者的距离 FRONT_X / SIDE_Y。

const FRONT_X := 100.0  # 估
const SLOW_MS := 2000.0     # 估：冰墙命中后的减速持续时间（skl 未给出）
const SIDE_Y := 55.0    # 估


func setup() -> void:
	cast_motion = "throw_3"
	release_frame = 1
	element = "water"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var dur := prop(1, 5.0) * 1000.0
	_wall(Vector3(FRONT_X, 0, 0), owner.facing, ["walloficefront1", "walloficefront2", "walloficefront3"], dur)
	_wall(Vector3(-FRONT_X, 0, 0), -owner.facing, ["walloficefront1", "walloficefront2", "walloficefront3"], dur)
	_wall(Vector3(0, -SIDE_Y, 0), owner.facing, ["walloficeback1", "walloficeback2", ""], dur)
	_wall(Vector3(0, SIDE_Y, 0), owner.facing, ["walloficeside1", "walloficeside2", ""], dur)


func _wall(off: Vector3, face: int, seq: Array, dur: float) -> void:
	var me = self
	var at: Vector3 = owner.pos + Vector3(off.x * owner.facing, off.y, 0)
	var p := spawn_at("po/wallofice", at, face, {
		"motion": "po/animation/" + seq[0], "atk": "po/attackinfo/wallofice", "pct": prop(0), "life_ms": dur + 700.0,
		"hp": prop(2, 3903.0), "blocks_projectiles": true, "blocks_movement": true,
		"body_box": [-12, -60, 0, 24, 120, 110] if off.y == 0.0 else [-FRONT_X, -10, 0, FRONT_X * 2.0, 20, 110],
		"on_hit": func(_o, t, _d):
			me.try_status(t, 100.0, "slow", SLOW_MS, {"move": me.prop(3, 31.4), "attack": me.prop(4, 31.4)}),
		"on_update": func(o, _dt):
			var st: int = o.vars.get("st", 0)
			if st == 0 and o.ani.finished:
				o.vars["st"] = 1
				me.set_obj_motion(o, "po/animation/" + seq[1])
			elif st == 1:
				var h: int = o.ani.find_hold_frame(0, 5000)
				if o.ani.index == h:
					o.ani.hold()
				if o.t_ms >= dur:
					o.vars["st"] = 2
					if seq[2] != "":
						me.set_obj_motion(o, "po/animation/" + seq[2])
					elif h >= 0:
						o.ani.set_frame(h + 1),
	})
	p.vars["st"] = 0
