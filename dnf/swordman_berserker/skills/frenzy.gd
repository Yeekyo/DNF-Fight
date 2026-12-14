extends DnfSkill
## 76 血之狂暴  指令：↓↑ + Space    决斗场 Lv18  CD 5s  MP 18.7
## 数值：prop(0) = lv(0) 施放时消减 HP 28   prop(1) = lv(1) 每 10 秒消减 HP 84（间隔 sd(1)=10000ms）
##       prop(2) = lv(3)×0.1 命中 +2.4%   prop(3) = lv(4) 硬直 +67   prop(4) = lv(5)×0.1 出血几率 18%   prop(5) = lv(6) 出血 Lv70
##       prop(6) = lv(7)×0.001 出血持续 3 秒   prop(7) = lv(8) 出血攻击力 74（每跳固定伤害）
##       prop(8) / prop(9) = lv(9) / lv(10)×0.001 [嗜魂之手] 攻击力 +10% / 冷却 −1 秒
##       prop(10) / prop(11) = lv(11) / lv(12)×0.001 [怒气爆发] 攻击力 +10% / 冷却 −1.5 秒
##       prop(12) / prop(13) = lv(13) / lv(14)×0.001 [十字斩] 攻击力 +10% / 冷却 −0.5 秒
## 原版说明：施放后每隔一段时间消减 HP 增加命中和硬直，部分技能增加攻击力并减少冷却，普通攻击变成二刀流攻击。
## ani：frenzy1~4（二刀流普攻 4 段，第 2~4 帧等攻击框）  atk：attackinfo/frenzy1~4（[pvp] damage bonus −40 等）
## 特效：character/swordman/effect/animation/frenzy/cast（施放血光）、buff（持续血气，跟随身体）
## 实现：开关式（再次施放关闭）。普攻动作 / 攻击信息 / 段数在职业脚本 swordman_berserker.gd 里按 on 切换为 frenzy1~4；
##       普攻命中按 prop(4)% 几率出血；技能加成由职业脚本的 skill_bonus() / 冷却钩子读取。
##       命中：开启期间 mods.hit_pct +prop(2)（2.4%，内部 buff "_frenzy_hit"，关闭时移除；进入 DnfWorld.miss_chance）。
## 未实现：硬直 +prop(3)（内核没有对应数值）。
## 估：施放动作用 buff（summon2 第 9 帧生效）、关闭时不消减 HP。

const FX := "character/swordman/effect/animation/frenzy/"
## 全身变红：原版效果层（setEffectLayer）纯色覆盖。颜色 / 强度从 技能展示.mp4 量取（估）：
## 头发 (224,210,180)→(236,155,126)、皮肤 (179,137,108)→(204,92,61)、裤子 (93,106,116)→(163,80,61)，
## 与 mix(原色, (255,30,0), 0.35) 吻合；乘色（暗部发黑）和颜色减淡（不压绿蓝）都对不上。
const RED_LAYER := {"mode": 0, "color": Color8(255, 30, 0), "alpha": 0.35}
const BONUS := {"grabblastblood": [8, 9], "bloodblast": [10, 11], "gorecross": [12, 13]}

const HIT_BUFF_MS := 1.0e9   # 命中加成跟随开关（关闭时移除），时长取极大值；下划线 key 不在 HUD 单列

var on := false
var _gen := 0      # 每次开启 +1；扣血定时器只认当前代号（避免同 key 重新登记时触发旧回调）


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["done"] = false
	play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("done", false):
		vars["done"] = true
		if on:
			_off()
		else:
			_on()


func _on() -> void:
	on = true
	_gen += 1
	owner.hp = maxf(1.0, owner.hp - prop(0, 28.0))
	owner.fx_once({"ani": FX + "cast.ani"})
	owner.set_buff_fx("frenzy", {"loop": [{"ani": FX + "buff.ani"}]})
	owner.effect_layer = RED_LAYER
	owner.status.add_buff("_frenzy_hit", HIT_BUFF_MS, {"hit_pct": prop(2, 2.4)})
	_schedule()


func _schedule() -> void:
	var me = self
	var g := _gen
	owner.status.add_timer(sd(1, 10000.0), func(): me._drain(g), "frenzy_drain_%d" % g)


func _drain(g: int) -> void:
	if not on or g != _gen:
		return
	owner.hp = maxf(1.0, owner.hp - prop(1, 84.0))
	_schedule()


func _off() -> void:
	on = false
	owner.status.remove_buff("_frenzy_hit")
	owner.clear_buff_fx("frenzy")
	owner.effect_layer = {}


## 血之狂暴中对技能 key 的攻击力加成（%）与冷却缩减（ms）。
func skill_bonus(k: String) -> Vector2:
	if not on or not BONUS.has(k):
		return Vector2.ZERO
	var b: Array = BONUS[k]
	return Vector2(prop(b[0], 10.0), prop(b[1], 1.0) * 1000.0)


## 二刀流普攻命中：按几率出血。魔狱血刹吸收血气中 100%（原版为“特殊出血”，未实现专用状态，按普通出血处理）。
func on_basic_hit(target) -> void:
	if on:
		var absorbing: bool = owner.has_method("hellbenter_absorbing") and owner.hellbenter_absorbing()
		var params := {"dmg": prop(7, 74.0), "level": prop(5, 70.0)}
		# 魔狱血刹吸收血气中：100% 出血并附加特殊出血标记（见 hellbenter.gd mark_special）
		if try_status(target, 100.0 if absorbing else prop(4, 18.0), "bleeding", prop(6, 3.0) * 1000.0, params) and absorbing:
			owner.skill("hellbenter").mark_special(target)


func on_ani_end() -> void:
	finish()
