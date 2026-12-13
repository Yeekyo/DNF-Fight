extends "res://dnf/priest_avenger/avenger_skill.gd"
## 117 黑暗之触  指令：↓↓ + Z  决斗场 Lv17，CD 20s（施放中不能追加恶魔之力）
## skl：从身后的影子中伸出黑暗触手抓住敌人，给予其暗属性魔法伤害。
## 数值：prop(0)=lv0 抓取魔法攻击力 149%；prop(1)=lv1 撕裂魔法攻击力 444%。
## ani：ripper（23 帧 1920ms；第 5~7、10~11、13 帧是触手伸出 / 抓取的攻击框（atk ripper，无视霸体），
##      第 19 帧 flag 7 = 撕裂（攻击框 174×102，位置在身前 159px））。obj ripperexplosion（撕裂的暗属性爆炸光效）。
## 实现：抓取伤害 prop(0) 平分到三段触手攻击窗口（估：原版只给总数值）；第 19 帧在攻击框中心生成 ripperexplosion，
##   用 atk ripperexplosion（击倒，推 300 浮空 250）结算 prop(1)。没有抓到人也照常爆炸（估）。

const WINDOWS := 3.0
const BLAST_X := 246.0   # 第 19 帧攻击框中心


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("ripper")
	set_attack("ripper", prop(0, 149.0) / WINDOWS)


func on_frame(i: int, f: Dictionary) -> void:
	if int(f.get("flag", 0)) == 7 or i == 19:
		if vars.get("blast", false):
			return
		vars["blast"] = true
		owner.cur_atk = null
		spawn("po/ripperexplosion", Vector3(BLAST_X, 0, 0), {"atk": "attackinfo/ripperexplosion", "pct": prop(1, 444.0),
			"max_hits": 1, "box": [-87, -51, 10, 174, 102, 167]})


func on_ani_end() -> void:
	finish()
