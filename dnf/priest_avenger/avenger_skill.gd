extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 复仇者技能共用工具（不设 class_name；技能脚本 extends 本文件）。
## 继承驱魔师的 exorcist_skill.gd（make_info / info_from / front_enemy / enemies_in / fx_path 等，未改动驱魔师文件），
## 这里补：程序结算一次命中、按世界坐标生成并归属到本技能的物件。


## 程序结算一次命中（计入技能 on_hit）。
func hit_now(target, info: DnfAttackInfo) -> int:
	if owner.world == null or target == null or target.state == DnfCharacter.State.DEAD:
		return 0
	var dmg: int = owner.world.apply_hit(owner, target, info)
	owner.on_attack_hit(target, info, dmg)
	return dmg


## 在世界坐标 at 生成物件；命中归到本技能（技能结束后延迟生成也一样）。
func spawn_world(rel: String, at: Vector3, params := {}) -> DnfPassiveObject:
	var off := Vector3((at.x - owner.pos.x) * owner.facing, at.y - owner.pos.y, at.z - owner.pos.z)
	var p := spawn(rel, off, params)
	p.skill = self
	return p
