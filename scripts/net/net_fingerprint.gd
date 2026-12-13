class_name NetFingerprint
extends RefCounted
## 数据指纹：res://data 与 res://dnf 下全部 JSON（按路径排序）+ 脚本版本号的 MD5。
## 双方指纹不同 = 技能数据 / 平衡改动不一致，锁步必然不同步，握手时直接拒绝。启动后首次调用时计算并缓存。

static var _cached := ""


static func compute() -> String:
	if _cached != "":
		return _cached
	var files: Array = []
	_collect("res://data", files)
	_collect("res://dnf", files)
	files.sort()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	_feed(ctx, ("ver:" + String(ProjectSettings.get_setting("application/config/version", ""))).to_utf8_buffer())
	for f in files:
		_feed(ctx, String(f).to_utf8_buffer())
		_feed(ctx, FileAccess.get_file_as_bytes(f))
	_cached = ctx.finish().hex_encode()
	return _cached


static func _feed(ctx: HashingContext, b: PackedByteArray) -> void:
	if not b.is_empty():   # 空缓冲 update 会报错
		ctx.update(b)


static func _collect(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(d), out)
