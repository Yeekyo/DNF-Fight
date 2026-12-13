extends DnfSkill
## 1 爆炎弹  指令：→→ + Space  决斗场 Lv20，CD 18s，MP 308.7，施放 500ms
## skl：“使一定数量子弹的属性变成火属性，且命中敌人时附加火焰爆炸攻击。”
## 数值（level row [10, 43, 21]，static [100, 900, 2, 50]）：prop(0)=lv0 装弹数 10；prop(1)=lv1 附加魔法攻击力 43%；
##   prop(2)=sd2 火焰爆炸次数上限 2；prop(3)=lv2 对植物 / 昆虫 / 建筑附加（决斗场无效，未用）；prop(4)=sd3 第二次爆炸攻击力比率 50%。
## 实现：buff 动作施放；装填后普攻 / 跳射子弹命中时在命中处生成 flamebulletfireexplosion.obj（common FireExplosion，
##   火属性魔法 prop(1)%），同一爆炸最多 prop(2) 段（间隔 120ms，估），第 2 段起 × prop(4)%。装填会清掉银弹 / 冰冻弹（估）。


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	owner.load_ammo("flame", int(prop(0, 10.0)), {"pct": prop(1, 43.0), "hits": int(prop(2, 2.0)), "second": prop(4, 50.0)})


func on_ani_end() -> void:
	finish()
