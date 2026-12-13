extends DnfSkill
## 175 跃翔（全职业通用）  指令：↑ , Space    Buff：prop(0) 持续时间（秒）
## [static data][0]=200：推测为跳跃力增加量（原版跳跃力 ≈430，这里按 +sd(0)/10 % 处理，估）。

var remain_ms := 0.0


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE]


func on_start() -> void:
	owner.play_motion("buff", 0, "cast")
	remain_ms = prop(0, 9.0) * 1000.0
	owner.mods["jump_power_pct"] = sd(0, 200.0) / 10.0


func on_owner_state(_state: int, dt: float) -> void:
	if remain_ms > 0.0:
		remain_ms -= dt
		if remain_ms <= 0.0:
			owner.mods.erase("jump_power_pct")
