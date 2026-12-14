extends DnfSkill
## 60 砖袭  指令：↑→ + Z    决斗场 Lv26  CD 10s
## 数值：prop(0) = lv(0) 砖块攻击力 194%（武器物攻）   prop(1) = lv(1)×0.1 砖块眩晕几率 100%   prop(2) = lv(3)×0.001 眩晕 2.578 秒
##       prop(3) = lv(2) 眩晕 Lv77   prop(4) = lv(4) 砖块碎片魔法攻击力 173（固定伤害）   prop(5) = lv(5)×0.1 碎片眩晕几率 60%
##       prop(6) = lv(6) 碎片眩晕 Lv77   prop(7) = lv(7)×0.001 碎片眩晕 2.062 秒
## ani：animation/blockbuster（7 帧 460ms，第 3~4 帧攻击框 前方 8~116px）；atk attackinfo/blockbuster（物理）
## obj：po/blockbustersub（砖块碎片：第 1 帧 ±100px 范围；atk blockbustersub）
## 特效：手里的砖 blockbusterblock1 / block2 与砸击光 blockbusterglow 跟身体走（delay 与身体前 5 帧一致，skill_fx 挂第 0 帧）；
##   砸中碎裂时在碎裂点播扬尘 po/blockbusterdust，并飞出几块碎砖（po/blockbusterpiece + pieceglow，循环小图，
##   原版由程序抛出）：用无图、无攻击的 blockbustersub 物件做载体，带重力飞散，buff_fx 循环画碎块。
## 估：碎块数量 / 初速度 PIECES、碎裂高度 BREAK_Z、碎块存在时间 PIECE_MS。
## 行为：用砖块砸前方敌人（按几率眩晕），砸中后砖块在目标处碎裂，碎片打周围敌人（按几率眩晕；被砸的目标不再吃碎片）。

const U := preload("res://dnf/fighter_streetfighter/sf_util.gd")
const PO_FX := "passiveobject/character/fighter/animation/"
const BREAK_Z := 50.0
const PIECE_MS := 500.0
## 碎块初速度（x 相对朝向，px/s）
const PIECES := [Vector3(160, 0, 260), Vector3(90, 20, 340), Vector3(-60, -10, 300), Vector3(220, -15, 180)]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["broken"] = false
	play("blockbuster")
	set_attack("attackinfo/blockbuster", prop(0, 194.0))


func on_hit(target, info: DnfAttackInfo, _dmg: int) -> void:
	if info.attack_type == "magic":   # 碎片
		try_status(target, prop(5, 60.0), "stun", prop(7, 2.062) * 1000.0, {"level": prop(6, 77.0)})
		return
	try_status(target, prop(1, 100.0), "stun", prop(2, 2.578) * 1000.0, {"level": prop(3, 77.0)})
	if vars.get("broken", false):
		return
	vars["broken"] = true
	var at := Vector3(target.pos.x, target.pos.y, 0)
	_shatter(at)
	var s := U.spawn_at(self, "po/blockbustersub", at, {"pct": 0.0, "fixed": prop(4, 173.0), "max_hits": 1})
	s.hit_count[target.get_instance_id()] = 1


## 砖块碎裂：扬尘 + 飞散的碎块。
func _shatter(at: Vector3) -> void:
	owner.world.play_fx(PO_FX + "blockbusterdust.ani", at, owner.facing, {})
	for v in PIECES:
		var p := U.spawn_at(self, "po/blockbustersub", at + Vector3(0, 0, BREAK_Z),
			{"vel": v, "gravity": 1.0, "life_ms": PIECE_MS, "pierce": true})
		p.info = null   # 只是画面
		p.set_buff_fx("piece", {"loop": [{"ani": PO_FX + "blockbusterpiece.ani"}, {"ani": PO_FX + "blockbusterpieceglow.ani"}]})


func on_ani_end() -> void:
	finish()
