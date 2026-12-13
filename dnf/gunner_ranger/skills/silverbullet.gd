extends DnfSkill
## 30 银弹 Silver Bullet  指令：→ + Space   决斗场 Lv15  CD 10s  施放时间 300ms
## 数值（level row [10, 44, 23]）：
##   prop(0)=lv(0)=10  银弹装弹数（之后 10 发普攻/跳射子弹）
##   prop(1)=lv(1)=44  附加魔法攻击力 %（光属性，命中时追加一次 [none] 反应的魔法伤害）
##   prop(2)=lv(2)=23  对不死族/恶魔/精灵的附加 %（决斗场对人无效，未使用）
## 动作：buff.ani（600ms，按施放速度播放）。效果写在 owner.mods.silver_bullets / silver_pct，
## 由 gunner_ranger.gd 的 _load_silver() 在开枪时消耗。不直接造成伤害（冒烟 hits=0 正常）。


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.play_motion("buff", 0, "cast")
	owner.mods["silver_bullets"] = int(prop(0, 10.0))
	owner.mods["silver_pct"] = prop(1, 44.0)
