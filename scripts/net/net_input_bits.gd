class_name NetInputBits
extends RefCounted
## 联机按键的 u16 编码（docs/联机设计.md §9）：
##   bit 0~3  方向：左 / 右 / 上 / 下
##   bit 4~7  攻击 X / 跳跃 C / 技能键 Z / 特殊键 Space
##   bit 8~11 本帧新按下的快捷栏格号（1~12，0 = 无）；同一帧按下多个格子只取编号最小的（估，一帧内几乎不会发生）
## 暂停键不发送：暂停菜单只在本机打开，不影响对方。

const LEFT := 1
const RIGHT := 2
const UP := 4
const DOWN := 8
const ATTACK := 16
const JUMP := 32
const SKILL := 64
const BUFF := 128
const SLOT_SHIFT := 8

const KEY_BITS := [
	[DnfInput.Key.LEFT, LEFT], [DnfInput.Key.RIGHT, RIGHT], [DnfInput.Key.UP, UP], [DnfInput.Key.DOWN, DOWN],
	[DnfInput.Key.ATTACK, ATTACK], [DnfInput.Key.JUMP, JUMP], [DnfInput.Key.SKILL, SKILL], [DnfInput.Key.BUFF, BUFF],
]


## Inputs.read() 的结果 + 本帧新按下的格号（0 = 无）→ u16。
static func encode(st: Dictionary, slot: int) -> int:
	var held: Dictionary = st.get("held", {})
	var b := 0
	if int(st.get("x", 0)) < 0: b |= LEFT
	if int(st.get("x", 0)) > 0: b |= RIGHT
	if int(st.get("y", 0)) < 0: b |= UP
	if int(st.get("y", 0)) > 0: b |= DOWN
	if held.has("atk"): b |= ATTACK
	if held.has("jump"): b |= JUMP
	if held.has("special"): b |= SKILL
	if held.has("awk"): b |= BUFF
	return b | ((clampi(slot, 0, 12) & 0xf) << SLOT_SHIFT)


static func slot_of(bits: int) -> int:
	return (bits >> SLOT_SHIFT) & 0xf


## 把一帧按键作用到角色：方向 / 按钮按住状态 + 快捷栏格（slots = 该玩家自己的快捷栏配置）。
static func apply(c: DnfCharacter, bits: int, slots: Array) -> void:
	for kb in KEY_BITS:
		c.inp.set_key(kb[0], (bits & int(kb[1])) != 0)
	var k := slot_of(bits)
	if k > 0 and k <= slots.size():
		var s: DnfSkill = c.skill(String(slots[k - 1]))
		if s != null:
			c.inp.cast_slot(s.id)

