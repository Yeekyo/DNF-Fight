extends DnfSkill
## 阿修罗“波动剑”系技能的共用施放流程（爆炎 / 冰刃 / 邪光斩 / 地裂）：
##   animation/wave（第 0 帧为施放保持帧 = [casting time]，之后挥剑砸地，第 7 帧 65534）→ WAVE_FRAME 调 _release() 生成剑气。
##   波动眼（觉醒）开启时，变异为对应的波动眼技能（_eye_kind()），由 waveeye.gd 负责动作、判定与冷却。
## 子类覆写 _release()；需要蓄气等时覆写 _on_cast_hold(dt)（返回 true 继续保持施放帧）。

const U := preload("res://dnf/swordman_asura/asura_util.gd")
const WAVE_FRAME := 3   # 估：剑气出现帧（与剑魂地裂 · 波动剑一致）

var _eye = null


## 波动眼变异种类："claw" 天照 / "wing" 光翼 / "spear" 闪枪 / "wheel" 刺轮；"" = 不变异。
func _eye_kind() -> String:
	return ""


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["released"] = false
	_eye = U.eye(owner) if _eye_kind() != "" else null
	if _eye != null:
		_eye.variant_start(self, _eye_kind())
		return
	play("wave", "cast")


func on_update(dt: float) -> void:
	if _eye != null:
		_eye.variant_update(self, _eye_kind(), dt)
		return
	if owner.ani.index == 0 and t_ms >= float(data.get("casting_time_ms", 300.0)) and not _on_cast_hold(dt):
		owner.ani.set_frame(1)


func _on_cast_hold(_dt: float) -> bool:
	return false


func on_frame(i: int, f: Dictionary) -> void:
	if _eye != null:
		_eye.variant_frame(self, _eye_kind(), i, f)
		return
	if i == WAVE_FRAME and not vars.get("released", false):
		vars["released"] = true
		_release()


func _release() -> void:
	pass


func on_ani_end() -> void:
	if _eye != null and _eye.variant_next(self, _eye_kind()):
		return
	finish()
