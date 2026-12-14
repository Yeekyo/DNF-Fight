extends DnfSkill
## 10 远程格挡 Gun Guard  无指令（快捷栏）  Lv10  CD 0.25s（skl 只有通用段，无 [pvp]）
## 数值（level row [82, 67]）：prop(0)=82 物攻吸收率 %   prop(1)=67 魔攻吸收率 %
## 动作：bulletguard.ani（60ms 举枪 + 440ms 格挡）。
## 格挡中（释放瞬间起）被投射物从正面击中时（按投射物位置判方向）：伤害 × (1 - 吸收率)，且不产生硬直
## （受击前钩子 on_owner_pre_hit）。
## 不造成伤害（冒烟 hits=0 正常）。
## 估：格挡持续时间就是 ani 长度；“正面”判定 = 攻击者不在背后。
## 特效：格挡成功时在投射物位置播 effect/bulletguardeffect（弹开闪光 5×80ms）。

const FX_GUARD := "character/gunner/effect/animation/bulletguardeffect.ani"


func on_start() -> void:
	play("bulletguard", "none")
	vars["phys_absorb"] = prop(0, 82.0)
	vars["mag_absorb"] = prop(1, 67.0)
	vars["guarding"] = true


func on_owner_pre_hit(hit: Dictionary) -> void:
	var info: DnfAttackInfo = hit["info"]
	if not bool(vars.get("guarding", false)) or hit["object"] == null or info.is_grab or hit["back"]:
		return
	var absorb := float(vars.get("mag_absorb" if info.attack_type == "magic" else "phys_absorb", 0.0))
	hit["dmg"] = int(hit["dmg"] * (1.0 - absorb / 100.0))
	var g := info.copy()
	g.reaction = "none"
	hit["info"] = g
	hit["guard"] = true
	var obj = hit["object"]
	if owner.world != null and is_instance_valid(obj):
		owner.world.play_fx(FX_GUARD, obj.pos, owner.facing)
