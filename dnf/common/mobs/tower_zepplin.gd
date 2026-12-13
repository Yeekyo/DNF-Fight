extends DnfMobBehavior
## 多尼尔（55007）：原版没有普通攻击（[attack kind] 唯一一招权重 0、无动作），由程序控制“浮空 → 移到目标头顶 → 下压”。
## 这里：浮在 [floating height]（170）高度追到目标头顶 → etc 4 ReadyToPress → etc 5 Press（[etc attack info] 0 ZepPress，
## 下压时降到地面）→ 回升。下压间隔 = [int data] 0（2000ms）+ [attack delay]。对齐容差、升降速度为估值。

const ALIGN_X := 24.0
const ALIGN_Y := 14.0
const RISE_SPEED := 340.0
var hover := 170.0


func setup(s: DnfSummon) -> void:
	var fh = s.mob.get("floating_height", 170)
	hover = float(fh[0] if fh is Array else fh)
	s.gravity_scale = 0.0
	s.pos.z = hover
	s.atk_gap_ms += int_data(s, 0, 2000.0)


func think(s: DnfSummon) -> bool:
	if seq_running():
		return true
	var t = s._pick_target()
	s.target = t
	if t == null:
		s._idle()
		return true
	var dx: float = t.pos.x - s.pos.x
	var dy: float = t.pos.y - s.pos.y
	if s.gap_left <= 0.0 and absf(dx) <= ALIGN_X and absf(dy) <= ALIGN_Y and s.pos.z >= hover - 5.0:
		run_seq(s, [{"m": "etc", "i": 4}, {"m": "etc", "i": 5, "etc_atk": 0}], t)
		return true
	s._move(signf(dx) if absf(dx) > ALIGN_X * 0.5 else 0.0, signf(dy) if absf(dy) > ALIGN_Y * 0.5 else 0.0)
	return true


func step(s: DnfSummon, dt: float) -> void:
	super.step(s, dt)
	s.vel.z = 0.0
	var pressing := seq_running() and _seq_i == 1
	var want := 0.0 if pressing else hover
	if s.state in [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.ATTACK]:
		s.pos.z = move_toward(s.pos.z, want, (RISE_SPEED * 3.0 if pressing else RISE_SPEED) * dt / 1000.0)
	s.gravity_scale = 0.0 if s.state != DnfCharacter.State.AIR else 1.0
