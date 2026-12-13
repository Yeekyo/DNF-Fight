extends DnfSkill
## 14 BBQ Barbeque  指令：↓↑ + Z   决斗场 Lv10  CD 8s
## 原版：向前方 1 名敌人膝撞使其浮空，再用格林机枪向上猛烈追射。膝撞攻击力与已学 [膝撞] 相同。
## 数值（level row [12, 14]，static data [10, 500, 1]）：
##   prop(0)=lv(1)=14   追射每发物理攻击力 %    prop(1)=lv(0)=12 固定伤害
##   prop(2)=sd(0)=10   发射子弹数
##   sd(1)=500 估：追射持续时间 ms（射速 = 500/10 = 50ms/发）
## 动作：aerialknee.[pvp].ani（用 aerialknee.gd 的 start_knee，数值取 [膝撞]）
##       → 命中则 subweaponuprapid1（取枪，×2 速，估）→ subweaponuprapid2（循环）追射，否则结束
## 子弹：subweaponbulletgatlingaerial.obj（[hit lift up]，穿刺力 1000 → 穿透），每发瞄准目标当前位置；
##       atk 没有浮空力，估：每发浮空力 LIFT 保持浮空。

const SPEED := 1300.0    # 估
const LIFT := 110.0      # 估
const MUZZLE := Vector3(30, 0, 80)  # 估

var _target = null


func on_start() -> void:
	_target = null
	var knee = owner.skill("aerialknee")
	if knee != null:
		knee.start_knee(self)
	else:
		play("aerialknee")
		set_attack("aerialknee", 158.0, 33.0)


func on_hit(t, info: DnfAttackInfo, _dmg: int) -> void:
	if phase == 0 and info.src.ends_with("aerialknee.atk"):
		_target = t


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 0 and i >= 3:
		owner.vel.x = 0.0
		if _target != null:
			_start_gun()


func _start_gun() -> void:
	phase = 1
	owner.cur_atk = null
	var a: DnfAni = play("subweaponuprapid1")
	a.speed *= 2.0


func on_ani_end() -> void:
	match phase:
		0:
			finish()
		1:
			phase = 2
			vars["fired"] = 0
			vars["next_ms"] = t_ms
			owner.play_ani("animation/subweaponuprapid2", "none")
		_:
			pass


func on_update(_dt: float) -> void:
	if phase != 2:
		return
	var n := int(sd(0, 10.0))
	if int(vars["fired"]) >= n:
		finish()
		return
	if t_ms < float(vars["next_ms"]):
		return
	vars["fired"] = int(vars["fired"]) + 1
	vars["next_ms"] = t_ms + sd(1, 500.0) / maxf(1.0, n)
	var dir := Vector3(1, 0, 1)
	if _target != null:
		var muzzle_w: Vector3 = owner.pos + Vector3(MUZZLE.x * owner.facing, MUZZLE.y, MUZZLE.z)
		var d: Vector3 = _target.pos + Vector3(0, 0, 40) - muzzle_w
		dir = Vector3(d.x * owner.facing, d.y, d.z)
		if dir.x < 5.0:
			dir.x = 5.0
	var b = owner.fire_bullet("po/subweaponbulletgatlingaerial", MUZZLE, dir,
		{"pct": prop(0), "fixed": prop(1), "speed": SPEED, "range": 500.0, "pierce": true, "source": key})
	if b.info != null:
		b.info.lift_up = LIFT
		b.info.hitstop_ms = 0.0


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
