extends "res://dnf/swordman_weaponmaster/skills/normalwave.gd"
## 20 地裂 · 波动剑（阿修罗）：沿用剑魂的实现；暗天波动眼开启时变异为“波动眼 · 刺轮”（waveeye.gd）。

const U := preload("res://dnf/swordman_asura/asura_util.gd")

var _eye = null


func on_start() -> void:
	_eye = U.eye(owner)
	if _eye != null:
		_eye.variant_start(self, "wheel")
		return
	super.on_start()


func on_update(dt: float) -> void:
	if _eye != null:
		_eye.variant_update(self, "wheel", dt)
		return
	super.on_update(dt)


func on_frame(i: int, f: Dictionary) -> void:
	if _eye != null:
		_eye.variant_frame(self, "wheel", i, f)
		return
	super.on_frame(i, f)
