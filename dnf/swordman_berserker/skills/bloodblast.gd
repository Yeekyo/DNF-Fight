extends DnfSkill
## 24 怒气爆发  指令：↓↑ + Z    决斗场 Lv17  CD 16s  MP 299
## 数值：prop(0) = lv(0) 物理攻击力 60（固定）   prop(1) = lv(2) 冲击波物理攻击力 85（固定）   lv(1)=417 用途不明（未用）
## [static data] sd(0)=4 / sd(1)=450 / sd(2)=450 / sd(3)=700 / sd(4)=1：用途不明（未用）
## 原版说明：向自身周围的敌人爆发怒气，使周围的敌人受到物理伤害并浮空。
## 原版物件 skl 里没有引用（名字为“怒气爆发 主要 / 隐藏”，见 data_extra.txt）：
##   po/blastbloodpresub（隐藏）：脚下冲击环（b-01 / b-02-d，400ms），第 100~300ms 打击，atk 浮空 400
##   po/blastblood（主要）：地面红色符文法阵 → 1.2s 起血柱（叠加层见 data/obj_overlays.json），
##                         blastblood1 第 1.0~1.3s 打击（宽 80~120、高 330），atk 倒地
##   另有 po/blastbloodsub（隐藏，1.12s 起更宽的框）未用：与主要物件同时命中会重复结算，用途不明。
## 录像（狂战士.mp4 17.5s / 45.5s）：脚下先闪冲击环，法阵留在施放点（角色可以离开），约 1.1 秒后法阵处喷出血柱。
## 施放动作用 chr [buff motion]（summon2，第 9 帧爆发；原版没有专用身体动作）。
## 实现：爆发时在脚下生成 presub（物理攻击力 prop(0)）和 blastblood（冲击波 prop(1)），各对每个目标命中一次。
##       血之狂暴中攻击力 +10%、冷却 −1.5 秒（职业脚本）。
## 估：presub = “物理攻击力”、血柱 = “冲击波”的对应关系；施放动作与爆发帧；MAIN_DY。

## 伤害单位：原版标为固定伤害（类型 -2），走内核固定伤害通道（固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）。

## 主要物件的判定框纵深在 −77~−23（中心 −50）、法阵图中心也在脚底上方约 36px，而录像里法阵以角色脚下为中心：
## 原版生成时应带纵深偏移（程序里），按法阵居中于脚下取 45。
const MAIN_DY := 45.0
## 主动画 blastblood1 的 .als 叠了 blood1~8（8 根火柱）+ floor_over（地面血气）+ blast_blood_light（白 / 橙色竖直光线）。
## 这套图层要配私服补丁包 A(怒气爆发).NPK 的图（游戏按文件名先加载到的生效，补丁优先）：补丁版 blood-front 的图偏移是 273
## （常规包是 53），正好抵消 blood1~8 的 pos −347，火柱以原点为中心；补丁版 blood-d1 法阵有完整 4 帧。按原版 als 播放，不做删改。


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["done"] = false
	play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("done", false):
		vars["done"] = true
		_blast()


func _blast() -> void:
	spawn("po/blastbloodpresub", Vector3.ZERO, {"pct": 0.0, "fixed": prop(0, 60.0), "max_hits": 1})
	spawn("po/blastblood", Vector3(0, MAIN_DY, 0), {"pct": 0.0, "fixed": prop(1, 85.0), "max_hits": 1})



func on_ani_end() -> void:
	finish()
