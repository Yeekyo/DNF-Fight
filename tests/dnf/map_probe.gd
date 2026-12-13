extends SceneTree
## 地图探针（开发用）：godot --headless --path game -s res://tests/dnf/map_probe.gd
## 加载 data/maps.json 的 10 张决斗场地图，打印宽度、可走区域、出生点、动画 / 物件 / 障碍数量、视差。
func _initialize():
	var root := ProjectSettings.globalize_path("res://assets_gen/pvf")
	for m in JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json")):
		var d := DnfMap.load_map(root, m["file"])
		if d == null:
			print("FAIL ", m["file"]); continue
		print("%s %s w=%d walk=%s starts=%s practice=%s anims=%d bg=%d objs=%d block=%d bgpos=%d scroll=%s" % [m["id"], m["name"], d.width, d.walk_rect, d.starts, d.practice_starts, d.anims.size(), d.bg_anims.size(), d.objects.size(), d.obstacles.size(), d.bg_pos, d.scroll])
	quit()
