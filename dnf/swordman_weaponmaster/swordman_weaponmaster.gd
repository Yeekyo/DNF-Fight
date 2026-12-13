extends DnfCharacter
## 剑魂（鬼剑士 growtype 1）职业脚本。武器类型可选（需求 R-5）：sswd 短剑 / katana 太刀（默认）/ lswd 巨剑 / club 钝器 / beamswd 光剑。
## 普攻 / 跑攻 / 跳攻用内核默认实现（chr：attack1..3 三段、dashattack、jumpattack）。
## 原来放在这里的职业机制已移入内核：
##   - 格挡：guard.gd 的受击前钩子 on_owner_pre_hit；
##   - 被背击记录：DnfCharacter.last_back_hit_ms（逆转反击用）；
##   - 后跳只能派生后跳斩：backstep.cancel_into（backstepcutter.gd 设置）；
##   - 投射物攻击框缩放、保持帧：DnfCharacter.scale_object_boxes / play_hold_frame。
## 武器类型：
##   - 攻击框：身体动作没有攻击框，取该武器图层动作合并出的 atk_w（DnfAni.weapon）；外观：classes 的 weapon_appearance（渲染层替换武器图层）。
##   - 攻速 / 施放速度、命中类型 / 打击停顿 / 击退倍率、技能系数：全职业统一由 DnfCharacter._apply_weapon / weapon_hit / weapon_skill_rates
##     按 character.json weapons 处理（原版 chr [weapon hit info] / [weapon skill info] 与武器 .equ 众数，build_assets.weapon_table）。
##   - 精通：5 个武器精通（shortswordmastery / blademastery / heavyswordmastery / bluntmastery / lightswordmastery）只在对应武器时生效，
##     技能脚本用 mastery(key) 取“当前武器生效的精通”；跳攻等内核动作的武器效果在本脚本处理。

const WEAPONS := ["sswd", "katana", "lswd", "club", "beamswd"]
const WEAPON_NAMES := {"sswd": "短剑", "katana": "太刀", "lswd": "巨剑", "club": "钝器", "beamswd": "光剑"}
const MASTERY := {"sswd": "shortswordmastery", "katana": "blademastery", "lswd": "heavyswordmastery",
	"club": "bluntmastery", "beamswd": "lightswordmastery"}
const BLUNT_WAVE := "po/bluntmasterysub"


func setup(class_id: String, w, team_id: int) -> void:
	if not weapon_type in WEAPONS:
		weapon_type = "katana"
	super.setup(class_id, w, team_id)   # 攻速 / 施放速度：DnfCharacter._apply_weapon 按 character.json weapons 统一处理（全职业）


## 当前武器生效的精通技能（key 与当前武器不符或没学会时返回 null）。
func mastery(key: String) -> DnfSkill:
	return skill(key) if MASTERY.get(weapon_type, "") == key else null


## 钝器精通：跳跃攻击浮空力 +prop(10)（100）。
func start_jump_attack() -> void:
	super.start_jump_attack()
	var bm := mastery("bluntmastery")
	if bm != null and cur_atk != null:
		cur_atk.lift_up += bm.prop(10, 100.0)


## 钝器精通：跳跃攻击命中时在落点生成钝器冲击波（bluntmasterysub，物理攻击力 prop(11) = 18（原版说明无 %，固定伤害，走内核固定伤害通道：固定值 × 攻击力 / FIXED_ATK_DIV））。
func on_attack_hit(target, info: DnfAttackInfo, dmg: int, from_object = null) -> void:
	super.on_attack_hit(target, info, dmg, from_object)
	if from_object == null and state == State.JUMP_ATTACK and info == cur_atk and not vars_wave_used:
		var bm := mastery("bluntmastery")
		if bm != null:
			vars_wave_used = true
			blunt_wave(Vector3(target.pos.x - pos.x, 0, 0) * Vector3(facing, 1, 1), bm.prop(11, 18.0))


var vars_wave_used := false   # 每次跳攻只出一次冲击波


func _on_land() -> void:
	vars_wave_used = false
	super._on_land()


## 在相对位置 offset（朝向坐标）生成钝器冲击波，物理攻击力 pct%。
func blunt_wave(offset: Vector3, fixed: float) -> DnfPassiveObject:
	var p := spawn_object(BLUNT_WAVE, Vector3(offset.x, offset.y, 0), {"pct": 0.0, "fixed": fixed})
	if p.info != null:
		p.info.source = "bluntmastery"
	return p
