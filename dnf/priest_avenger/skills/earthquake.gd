extends "res://dnf/priest_avenger/avenger_skill.gd"
## 118 裂地捶  指令：→↑ + Z  决斗场 Lv30，CD 7s
## skl：将恶魔的气息聚集到拳头后，用力捶击地面击起乱石。数值：prop(0)=lv0 石柱魔法攻击力 135%。sd：[90]（估：石柱间距 90px）。
## ani：earthquake（6 帧 480ms，第 4 帧 flag 1 = 捶地）。obj earthquakerock（石柱，第 1 帧 99×45 攻击框，atk earthquakerock 击倒 推 300 浮空 250）。
## 实现：捶地后从身前 FIRST_X 起每隔 sd0 依次冒出 ROCKS 根石柱（间隔 ROCK_GAP_MS），所有石柱共用命中记录，
##   每个目标只吃一次（估：避免击飞后被后面的石柱重复打到）。

const ROCKS := 5           # 估
const FIRST_X := 70.0      # 估
const ROCK_GAP_MS := 60.0  # 估

func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("earthquake")


func on_frame(_i: int, f: Dictionary) -> void:
	if int(f.get("flag", 0)) != 1 or vars.get("done", false):
		return
	vars["done"] = true
	var o = owner
	var base: Vector3 = o.pos
	var face: int = o.facing
	var shared := {}
	for k in ROCKS:
		var at := base + Vector3((FIRST_X + sd(0, 90.0) * k) * face, 0, 0)
		o.status.add_timer(ROCK_GAP_MS * k, func():
			var r := spawn_world("po/earthquakerock", at, {"pct": prop(0, 135.0), "max_hits": 1})
			r.facing = face
			r.hit_count = shared)


func on_ani_end() -> void:
	finish()
