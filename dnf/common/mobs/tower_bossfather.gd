extends DnfMobBehavior
## GBL 教大祭司（55024）：HP 低于 70% 后每 BARRIER_CD_MS 施放一次防御屏障：etc 2 Cast → etc 3 DefenseBarrier，
## 之后 BARRIER_MS 内受到的伤害 × BARRIER_PCT%（原版屏障数值在程序里，全部估值）。

const BARRIER_CD_MS := 15000.0
const BARRIER_MS := 6000.0
const BARRIER_PCT := 40.0
var _cd := 0.0
var _left := 0.0


func think(s: DnfSummon) -> bool:
	if seq_running():
		return true
	if _cd <= 0.0 and s.hp < s.hp_max * 0.7:
		_cd = BARRIER_CD_MS
		run_seq(s, [{"m": "etc", "i": 2}, {"m": "etc", "i": 3}], null)
		_left = BARRIER_MS
		s.tags["dmg_taken_pct"] = BARRIER_PCT
		return true
	return false


func step(s: DnfSummon, dt: float) -> void:
	super.step(s, dt)
	_cd -= dt
	if _left > 0.0:
		_left -= dt
		if _left <= 0.0:
			s.tags.erase("dmg_taken_pct")
