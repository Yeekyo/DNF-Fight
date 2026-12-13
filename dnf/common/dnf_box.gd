class_name DnfBox
## ani 判定框格式 [x, y, z, w, d, h]（原版 [ATTACK BOX]/[DAMAGE BOX]）：
##   x：相对角色原点、朝右时的左边界；y：纵深偏移；z：离地高度；w/d/h：宽/纵深厚度/高。
## 朝左时 x 镜像：x' = -(x + w)。世界坐标用 AABB(x, y, z)。


static func to_world(b: Array, origin: Vector3, facing: int) -> AABB:
	var x := float(b[0])
	var w := float(b[3])
	if facing < 0:
		x = -x - w
	return AABB(Vector3(origin.x + x, origin.y + float(b[1]), origin.z + float(b[2])),
		Vector3(w, float(b[4]), float(b[5])))


static func list_to_world(boxes: Array, origin: Vector3, facing: int) -> Array:
	var out := []
	for b in boxes:
		out.append(to_world(b, origin, facing))
	return out


static func any_overlap(a: Array, b: Array) -> bool:
	for x in a:
		for y in b:
			if (x as AABB).intersects(y as AABB):
				return true
	return false


## 把 3D 盒投影成屏幕矩形（调试绘制用：屏幕 y = 纵深 y - 高度 z）。
static func screen_rect(box: AABB) -> Rect2:
	return Rect2(box.position.x, box.position.y - box.position.z - box.size.z, box.size.x, box.size.z)
