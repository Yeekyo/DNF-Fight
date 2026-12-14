class_name DnfAttackInfo
extends RefCounted
## 原版 .atk（AttackInfo）的运行时对象。PVF 字段 → 属性：
##   [attack type] physic/magic           → attack_type
##   [elemental property]                 → element（none/fire/water/light/dark）
##   [damage reaction] damage/down/none   → reaction（站立硬直 / 击倒（浮空后倒地）/ 无硬直）
##   [attack direction] hit horizon/down/lift up → direction（受击动作方向，lift_up 会把地面目标挑起）
##   [push aside] / [lift up]             → 水平推力 / 浮空力
##   [damage bonus]                       → 普攻等的额外百分比（-15 表示 85%）
##   [ignore weight] / [ignore super armor] / [bounce] / [force hit stun time] / [stuck]（命中修正）…
## 技能代码在运行时填入 power_pct / power_fixed（来自 skl [level info] 的决斗场数值），
## 原版也是程序在运行时覆盖 atk 的威力，.atk 本身不带技能百分比。

var src := ""
var attack_type := "physic"
var element := "none"
var reaction := "damage"
var direction := "horizon"
var hit_info := ""
var blood := -1              # 攻击自身 [hit info] 的出血标记：-1 未写（沿用武器）/ 0 [no blood] / 1 [blood]
var hit_params: Array = []   # 攻击自身 [hit info] 的两个数值：[打击停顿 ms（-1 = 沿用武器）, 含义未确认（倾向打击强度）]，与 chr [weapon hit info] 前两项同义
var hit_direction := ""
var push_aside := 0.0
var lift_up := 0.0
var damage_bonus := 0.0
var weapon_damage_apply := false
var ignore_weight := false
var ignore_super_armor := false
var bounce := false
var force_hit_stun_ms := -1.0
var stuck_ms := 0.0          # 命中时目标额外定身 ms（技能脚本设置；原版 .atk 没有这一项）
## 原版 .atk [stuck]（生成数据里叫 stuck_time）：命中修正，% 单位，负 = 更准（抓取 / 必中类 −1000，见 DnfConst 命中 / 回避段）。
## 以前误当成定身时间（数据里全是负数，从未生效），现在只参与 MISS 判定（DnfWorld.miss_chance）。
var stuck := 0.0
var hit_wav := ""
var status := {}            # 异常状态参数原样保存：burn/freeze/stun/lightning/...

# ---- 运行时（技能设置） ----
var power_pct := 100.0      # 攻击力百分比
var power_fixed := 0.0      # 固定伤害
var source := ""            # 来源（技能 key / "attack1" …）
var is_grab := false        # 抓取类：无视霸体、不能打浮空/倒地
var can_hit_down := true    # 能否追击倒地目标
var can_hit_air := true
var hitstop_ms := DnfConst.HITSTOP_MS
var extra := {}             # 技能自定义


static func from_dict(d: Dictionary) -> DnfAttackInfo:
	var a := DnfAttackInfo.new()
	a.src = str(d.get("src", ""))
	a.attack_type = str(d.get("attack_type", "physic"))
	a.element = str(d.get("element", "none"))
	a.reaction = str(d.get("reaction", "damage"))
	a.direction = str(d.get("direction", "horizon"))
	a.hit_info = str(d.get("hit_info", ""))
	a.hit_direction = str(d.get("hit_direction", ""))
	for bk in ["blood", "no_blood"]:
		if d.has(bk):
			a.blood = 1 if bk == "blood" else 0
			var hv = d[bk]
			a.hit_params = (hv as Array).map(func(x): return float(x)) if hv is Array else []
	a.push_aside = float(d.get("push_aside", 0))
	a.lift_up = float(d.get("lift_up", 0))
	a.damage_bonus = float(d.get("damage_bonus", 0))
	a.weapon_damage_apply = int(d.get("weapon_damage_apply", 0)) != 0
	a.ignore_weight = int(d.get("ignore_weight", 0)) != 0
	a.ignore_super_armor = int(d.get("ignore_super_armor", 0)) != 0
	a.bounce = int(d.get("bounce", 0)) != 0
	if d.has("force_hit_stun_time"):
		a.force_hit_stun_ms = float(d["force_hit_stun_time"])
	a.stuck = float(d.get("stuck_time", 0.0))
	a.hit_wav = str(d.get("hit_wav", ""))
	for k in ["stun", "burn", "blind", "lightning", "poison", "freeze", "slow", "hold", "curse", "sleep", "bleeding", "weakness"]:
		if d.has(k):
			a.status[k] = d[k]
	a.power_pct = 100.0 + a.damage_bonus
	return a


static func from_file(cid: String, rel: String) -> DnfAttackInfo:
	var d := DnfData.atk(cid, rel)
	if d.is_empty():
		push_warning("DnfAttackInfo: missing atk %s/%s" % [cid, rel])
	var a := from_dict(d)
	a.source = rel.get_file()
	return a


func copy() -> DnfAttackInfo:
	var a := DnfAttackInfo.new()
	for p in get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v = get(p["name"])
			a.set(p["name"], v.duplicate(true) if v is Dictionary or v is Array else v)
	return a


## 链式设置威力：info.power(554) / info.power(88, 9)
func power(pct: float, fixed := 0.0) -> DnfAttackInfo:
	power_pct = pct
	power_fixed = fixed
	return self


func knock(push: float, lift: float) -> DnfAttackInfo:
	push_aside = push
	lift_up = lift
	return self


## 只有 [damage reaction] down 会把地面目标打成浮空；[hit lift up] 只是受击动作方向。
func launches_ground_target() -> bool:
	return reaction == "down"
