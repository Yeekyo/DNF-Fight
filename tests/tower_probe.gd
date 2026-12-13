extends Node
## 死亡之塔调参探针：高手 AI 代打玩家，逐层打印用时 / 剩余 HP / 击败数，用来调 tower.json 的楼层系数与等级曲线。
## godot --headless --fixed-fps 60 --path game res://tests/tower_probe.tscn -- <cid> [起始层=1] [最多层数=4] [AI 档=master] [玩家等级=60]
## 不写战绩（结束时恢复 user://records.json）。

var cid := "swordman_weaponmaster"
var start := 1
var max_floors := 4
var tier := "master"
var level := 60
var _ai: AiController = null
var _backup = null
var _last_floor := 0
var _floors_done := 0
var _dead_logged := false


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: cid = a[0]
	if a.size() > 1: start = int(a[1])
	if a.size() > 2: max_floors = int(a[2])
	if a.size() > 3: tier = a[3]
	if a.size() > 4: level = int(a[4])
	if FileAccess.file_exists(Records.PATH):
		_backup = FileAccess.get_file_as_string(Records.PATH)
	Game.root = self
	Data.tower["loading_ms"] = 100
	Data.tower["dialog_ms"] = 100
	Game.match_cfg.merge({"mode": "tower", "p1": cid, "p1_level": level, "p1_weapon": "", "tower_start": start}, true)
	Game.goto("tower_battle")
	print("== 死亡之塔探针 %s Lv%d，AI %s，从 %d 层起最多 %d 层" % [cid, level, tier, start, max_floors])


func _physics_process(_d: float) -> void:
	var b = Game.current
	if b == null or not "tphase" in b:
		if Game.current != null and Game.current.get_script().resource_path.ends_with("result.gd"):
			_done()
		return
	if b.me == null:
		return
	b.player_sources[0] = []   # 玩家由 AI 操作
	if _ai == null or _ai.me != b.me:
		var p: Dictionary = Data.difficulty[tier].duplicate()
		p["brain"] = "generic"
		_ai = AiController.create(b.me, b.players[1], p, 1, Res.path("pvf"))
		b.ais.append(_ai)
	if not _ai in b.ais:
		b.ais.append(_ai)
	if is_instance_valid(b.players[1]) and b.players[1] != b.me:
		_ai.foe = b.players[1]
	if b.floor_no != _last_floor:
		_last_floor = b.floor_no
	if b.tphase == "clear" and b.run.next_open(b.floor_no) >= 0:
		if _floors_done == 0 or b.run.cleared.size() > _floors_done:
			_floors_done = b.run.cleared.size()
			print("  %2d 层通关  用时 %5.1f 秒  HP %3d%%  MP %3d%%  累计击败 APC %d / 怪物 %d" % [b.floor_no, b.floor_t / 1000.0,
				int(b.me.hp / b.me.hp_max * 100.0), int(b.me.mp / b.me.mp_max * 100.0), int(b.run.kills["apc"]), int(b.run.kills["monster"])])
		if _floors_done >= max_floors:
			b._finish("quit")
			return
		b.me.pos.x = minf(b.me.pos.x + 6.0, b.exit_x())   # 自动走向出口
	if b.tphase == "dead" and not _dead_logged:
		_dead_logged = true
		print("  %2d 层倒下  用时 %5.1f 秒  本层剩余 %d  累计击败 APC %d / 怪物 %d" % [b.floor_no, b.floor_t / 1000.0,
			b.remaining_count(), int(b.run.kills["apc"]), int(b.run.kills["monster"])])
	if b.tphase == "fight" and b.floor_t > 180000.0:
		print("  %2d 层超过 180 秒未通关，停止" % b.floor_no)
		for c in b.alive_enemies():
			print("    剩余 %s  HP %d/%d  pos (%.0f, %.0f, %.0f)  状态 %s  玩家 (%.0f, %.0f)" % [c.display_name, int(c.hp), int(c.hp_max),
				c.pos.x, c.pos.y, c.pos.z, c.state_name(), b.me.pos.x, b.me.pos.y])
		b._finish("quit")


func _done() -> void:
	set_physics_process(false)
	var t: Dictionary = Game.last_result.get("tower", {})
	print("结果 %s：到达 %d 层，用时 %.1f 秒，击败 APC %d / 怪物 %d" % [t.get("result", ""), int(t.get("reached", 0)),
		float(t.get("ms", 0)) / 1000.0, int(t.get("kills", {}).get("apc", 0)), int(t.get("kills", {}).get("monster", 0))])
	if _backup != null:
		var f := FileAccess.open(Records.PATH, FileAccess.WRITE)
		f.store_string(_backup)
		f.close()
	print("TOWER PROBE DONE")
	get_tree().quit()
