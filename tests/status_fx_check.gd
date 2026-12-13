extends Node
## 异常状态画面自检（开发用，headless）：godot --headless --path game res://tests/status_fx_check.tscn
## 逐个施加异常状态，检查 StatusFx 的状态动画、效果层材质（只换非叠加图层）、冰冻碎裂、毒泡粒子和状态结束后的清理。

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := DnfWorld.new()
	add_child(w)
	var me: DnfCharacter = w.add_character("fighter_striker", 0, Vector3(500, 90, 0), 1)
	var v := WorldView.new(w)
	add_child(v)
	for i in 3:
		await get_tree().process_frame
	var mv: AniView = v.views.get(me.get_instance_id())
	for kind in ["freeze", "stun", "slow", "hold", "lightning", "burn", "poison", "bleeding", "blind"]:
		me.status.clear_all()
		check(me.apply_status(kind, 1000.0, {"dmg": 10}), "%s 施加" % kind)
		for i in 20:
			await get_tree().process_frame
		var fx: StatusFx = mv._status_fx
		check(fx != null, "%s StatusFx" % kind)
		if fx == null:
			continue
		var has_ani: bool = fx._anis.has(kind) or kind == "poison"
		check(has_ani, "%s 状态动画" % kind)
		var layered: bool = kind in ["freeze", "burn", "poison", "bleeding"]
		var body_mat = mv._layers[0].material
		check((body_mat == fx.mat) == layered, "%s 效果层（材质 %s）" % [kind, body_mat])
		if kind == "poison":
			check(fx._parts.size() > 0, "毒泡粒子")
		print("%s: 动画 %s 效果层 %s 粒子 %d" % [kind, fx._anis.keys(), fx.active, fx._parts.size()])
	me.status.clear_all()
	me.apply_status("lightning", 3000.0, {"dmg": 10})
	await get_tree().process_frame
	me.hp -= 10.0
	await get_tree().process_frame
	check(mv._status_fx.active and mv._status_fx._shock > 0.0, "感电掉血后黑白闪烁")
	me.status.clear_all()
	me.apply_status("freeze", 200.0)
	for i in 30:
		await get_tree().physics_frame
	check(not me.status.has("freeze"), "冰冻到期")
	await get_tree().process_frame
	check(mv._status_fx._parts.size() > 0, "冰冻结束碎片")
	for i in 90:
		await get_tree().process_frame
	check(not mv._status_fx.active and mv._status_fx._anis.is_empty(), "状态结束后清理")
	check(mv._layers[0].material == null, "状态结束后材质还原")
	print("STATUS FX %s（%d 项失败）" % ["OK" if fails == 0 else "FAIL", fails])
	get_tree().quit(1 if fails else 0)
