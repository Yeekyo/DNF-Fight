extends DnfSkill
## 8 分身  指令：→ + Space  决斗场 Lv10，CD 15s，施放时间 200ms
## 数值：prop(0)=lv(1)×0.001 持续时间（5 秒）  prop(1)=lv(0) 分身数量（10，疑似直接取了等级列，原版实际只出 1~2 个）
## lv(2)=120 含义不明；[static data] sd(0)=500 推测分身可承受伤害（估，用作分身 HP）。
## ani：skl 没有专用动作，用 chr 的 buff motion（animation/buff）。
## 原版：在身边生成分身，敌人的投射物/攻击会被分身吸收，时间到或受到一定伤害后消失。
## 实现：在身前上下各生成一个分身（半透明的自己，待机动作），持续 prop(0) 秒；分身可被敌人攻击，HP = sd(0)
##       （约等于挡下一次攻击），同时挡下敌方投射物。分身数量 prop(1)=10 不可信，按 2 个处理（估）。
## 估：分身位置 CLONES。


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


const CLONES := [Vector3(45, -18, 0), Vector3(45, 18, 0)]  # 估：相对施放者（朝右）的位置


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	var w: Array = owner.chr_base("width", [40, 10])
	for off in CLONES:
		owner.spawn_object("", off, {"motion": owner.motion("waiting"), "life_ms": prop(0, 5.0) * 1000.0,
			"hp": sd(0, 500.0), "body_box": [-int(w[0]) / 2, -6, 0, int(w[0]), 12, 95],
			"blocks_projectiles": true, "appearance_cid": owner.cid, "alpha": 0.55})
