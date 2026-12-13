extends DnfSkill
## 84 鬼神·残影凯贾  指令：↓→ + Space    决斗场 Lv10  CD 30s  MP 185
## 数值：prop(0) = lv(0) 物理伤害减少 30%   prop(1) = lv(1) 魔法伤害减少 15%   prop(2) = lv(2)×0.1 回避率 +5%
##       prop(3) = lv(3)×0.001 持续 30 秒   prop(4) = lv(4) 吸收伤害次数上限 22 次   prop(5) = lv(5) [鬼影闪]附加伤害 135%
## [static data] sd(0)=500（用途不明，未用）
## 特效：character/swordman/effect/animation/keiga/（凯贾环绕在自身周围；1/2 = down 层画在身后，3/4 = up 层画在身前；
##       appear → loop 循环 → 到时 disappear / 次数用尽 break）
## 行为：召唤动作 summon2 第 9 帧凯贾出现；之后每次受到攻击按攻击类型减伤，计一次吸收，次数用尽或到时消失。
##       凯贾在场时鬼影闪附加 prop(5)% 伤害（ghoststepslash.gd 读取 bonus_pct()）。
## 未实现：回避率（内核没有命中 / 回避判定，prop(2) 不用）。
## 估：被格挡 / 伤害为 0 的攻击不计吸收次数。

## 注意：DnfStatus.add_timer 用同一个 key 重新登记时会先立刻执行旧回调，所以总是先登记定时器、再施加效果。
const FX := "character/swordman/effect/animation/keiga/"

var on := false
var _left := 0
var _ms := 0.0


func setup() -> void:
	pre_hit_always = true


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["summoned"] = false
	play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("summoned", false):
		vars["summoned"] = true
		_begin()


func _begin() -> void:
	_ms = prop(3, 30.0) * 1000.0
	owner.status.add_timer(_ms, func(): stop(), "keiga_end")
	on = true
	_left = int(prop(4, 22.0))
	owner.set_buff_fx("keiga", {
		"start": [{"ani": FX + "appear1.ani", "back": true}, {"ani": FX + "appear2.ani", "back": true},
			{"ani": FX + "appear3.ani"}, {"ani": FX + "appear4.ani"}],
		"loop": [{"ani": FX + "loop1.ani", "back": true}, {"ani": FX + "loop2.ani", "back": true},
			{"ani": FX + "loop3.ani"}, {"ani": FX + "loop4.ani"}],
		"end": [{"ani": FX + "disappear1.ani", "back": true}, {"ani": FX + "disappear2.ani", "back": true},
			{"ani": FX + "disappear3.ani"}, {"ani": FX + "disappear4.ani"}]})


## 凯贾消失（到时 / 吸收次数用尽 / 被怖拉修吞噬）。
func stop(broken := false) -> void:
	if not on:
		return
	on = false
	owner.clear_buff_fx("keiga")
	if broken:
		for n in [1, 2, 3, 4]:
			owner.fx_once({"ani": FX + "break%d.ani" % n, "back": n <= 2})


func bonus_pct() -> float:
	return prop(5, 135.0) if on else 0.0


func on_owner_pre_hit(hit: Dictionary) -> void:
	if not on or hit["blocked"] or int(hit["dmg"]) <= 0:
		return
	var info: DnfAttackInfo = hit["info"]
	var pct := prop(1, 15.0) if info != null and info.attack_type == "magic" else prop(0, 30.0)
	hit["dmg"] = int(float(hit["dmg"]) * (1.0 - pct / 100.0))
	_left -= 1
	if _left <= 0:
		stop(true)


func on_ani_end() -> void:
	finish()
