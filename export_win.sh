#!/bin/zsh
# 导出 Windows 版单文件 exe（资源全部内嵌，不需要旁边的 assets_gen 目录）：
#   ./export_win.sh          → arm64：export/DNF决斗场-windows-arm64.exe
#   ./export_win.sh x86_64   → x86_64：export/DNF决斗场-windows-x86_64.exe
# 1) 临时把 "Windows Desktop" 预设的架构改成目标架构，Godot 导出 exe + pck（pck 里只有脚本和 data/、dnf/ 的 JSON），结束后还原预设
# 2) 本机 Godot 加载导出的 pck，用 PCKPacker 把 pck 原有内容 + assets_gen（放到 res://assets_gen）合成一个 pck
#    （assets_gen 有 .gdignore，导出时的 include_filter 扫不到它，所以单独合并；Res.find_root 会找 res://assets_gen）
# 3) 按 Godot 内嵌格式追加到 exe 末尾：8 字节对齐 + pck + 补齐 + u64 pck 长度 + "GDPC"（PCKPacker 输出的文件偏移相对 pck 起点，可直接追加）
# 4) 自检：Mac 上跑不了 exe，用本机 Godot 以 --main-pack 加载这个 exe 内嵌的 pck 跑 headless 自检
# 模板：~/Library/Application Support/Godot/export_templates/4.7.2.stable/windows_release_<架构>.exe；
#   缺少时从官方模板包（1.28GB .tpz）用 HTTP Range 只取这一个文件（约 100MB）。
# exe 未签名，Windows 首次运行会弹 SmartScreen，点“仍要运行”。仅限本机个人使用，不要分发（含原版客户端资源）。macOS 版见 export_mac.sh。
set -e
cd "${0:A:h}"
ROOT="$PWD"
ARCH="${1:-arm64}"
case "$ARCH" in
	arm64|x86_64) ;;
	*) echo "用法：./export_win.sh [arm64|x86_64]（默认 arm64）"; exit 1 ;;
esac
OUT="export/DNF决斗场-windows-${ARCH}.exe"
VER="4.7.2.stable"
TPL_DIR="$HOME/Library/Application Support/Godot/export_templates/$VER"
TPL="$TPL_DIR/windows_release_${ARCH}.exe"
TPZ_URL="https://github.com/godotengine/godot/releases/download/${VER%.stable}-stable/Godot_v${VER%.stable}-stable_export_templates.tpz"
command -v godot >/dev/null || { echo "找不到 godot 命令：安装 Godot 4.7"; exit 1; }
[[ -f assets_gen/manifest.json ]] || { echo "缺少 assets_gen/manifest.json：先运行 tools/build_assets.py"; exit 1; }
[[ -f dnf/common/data/pvp_rules.json ]] || { echo "缺少 dnf/*/data：先运行 tools/build_reference.py"; exit 1; }
SAMPLE=$(find assets_gen -name '*.webp' -print -quit)
if [[ -n "$SAMPLE" ]] && head -c 40 "$SAMPLE" | grep -q 'git-lfs'; then
	echo "assets_gen 里是 LFS 指针：先执行 git lfs install && git lfs pull"; exit 1
fi
[[ -d .godot ]] || godot --headless --path . --import

if [[ ! -f "$TPL" ]]; then
	echo "下载模板 windows_release_${ARCH}.exe（只取 tpz 中这一个文件）…"
	mkdir -p "$TPL_DIR"
	python3 -I - "$TPZ_URL" "windows_release_${ARCH}.exe" "$TPL" <<'PY'
import io, re, subprocess, sys, zipfile
url, name, dst = sys.argv[1:4]
class Remote(io.RawIOBase):
    def __init__(s):
        h = subprocess.run(["curl", "-sIL", "-r", "0-0", url], capture_output=True, text=True, check=True).stdout
        s.size, s.pos = int(re.findall(r"content-range: bytes 0-0/(\d+)", h, re.I)[-1]), 0
    def readable(s): return True
    def seekable(s): return True
    def tell(s): return s.pos
    def seek(s, o, w=0):
        s.pos = o if w == 0 else (s.pos + o if w == 1 else s.size + o)
        return s.pos
    def readinto(s, b):
        if s.pos >= s.size: return 0
        end = min(s.pos + len(b), s.size) - 1
        d = subprocess.run(["curl", "-sfL", "--retry", "5", "-r", "%d-%d" % (s.pos, end), url], capture_output=True, check=True).stdout
        b[:len(d)] = d
        s.pos += len(d)
        return len(d)
z = zipfile.ZipFile(io.BufferedReader(Remote(), buffer_size=8 << 20))
with z.open("templates/" + name) as src, open(dst + ".part", "wb") as out:
    while c := src.read(8 << 20):
        out.write(c)
import os
os.replace(dst + ".part", dst)
PY
fi

TMP="$(mktemp -d)"
cp export_presets.cfg "$TMP/export_presets.cfg"
trap 'cp "$TMP/export_presets.cfg" export_presets.cfg; rm -rf "$TMP"' EXIT
sed -i '' '/^\[preset.1.options\]/,/^\[preset/ s/^binary_format\/architecture=.*/binary_format\/architecture="'"$ARCH"'"/' export_presets.cfg
sed -i '' '/^\[preset.1.options\]/,/^\[preset/ s/^binary_format\/embed_pck=.*/binary_format\/embed_pck=false/' export_presets.cfg
godot --headless --path . --export-release "Windows Desktop" "$TMP/DNF决斗场.exe" >/dev/null 2>&1 || true
cp "$TMP/export_presets.cfg" export_presets.cfg
[[ -f "$TMP/DNF决斗场.exe" && -f "$TMP/DNF决斗场.pck" ]] || { echo "导出失败：缺少 exe 或 pck"; exit 1; }

cat > "$TMP/merge.gd" <<'GD'
extends SceneTree
# godot --headless --main-pack <导出的.pck> -s merge.gd -- <assets_gen 目录> <输出.pck>
var pk := PCKPacker.new()
var n := 0

func _walk_res(dir: String) -> void:
	var d := DirAccess.open(dir)
	d.include_hidden = true
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		var p := dir + f if dir.ends_with("/") else dir.path_join(f)
		if d.current_is_dir():
			_walk_res(p)
		else:
			pk.add_file(p, p)
			n += 1
		f = d.get_next()

func _walk_fs(src: String, dst: String) -> void:
	for f in DirAccess.get_files_at(src):
		if f != ".DS_Store" and f != ".gdignore":
			pk.add_file(dst.path_join(f), src.path_join(f))
			n += 1
	for sub in DirAccess.get_directories_at(src):
		_walk_fs(src.path_join(sub), dst.path_join(sub))

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	pk.pck_start(a[1])
	_walk_res("res://")
	var base := n
	_walk_fs(a[0], "res://assets_gen")
	pk.flush()
	print("MERGE 脚本与数据 %d 个，资源 %d 个" % [base, n - base])
	quit()
GD
# 合并和自检都在临时目录里运行：工作目录是项目根目录时 Godot 会额外读到项目里的文件，结果不能代表 exe 本身
(cd "$TMP" && godot --headless --main-pack "$TMP/DNF决斗场.pck" -s "$TMP/merge.gd" -- "$ROOT/assets_gen" "$TMP/merged.pck" 2>/dev/null | grep "^MERGE")
[[ -f "$TMP/merged.pck" ]] || { echo "合并 pck 失败"; exit 1; }

mkdir -p export
rm -f "$OUT"
python3 -I - "$TMP/DNF决斗场.exe" "$TMP/merged.pck" "$OUT" <<'PY'
import shutil, struct, sys
exe, pck, out = sys.argv[1:4]
shutil.copyfile(exe, out)
with open(out, "r+b") as f:
    f.seek(0, 2)
    f.write(b"\0" * (-f.tell() % 8))
    start = f.tell()
    with open(pck, "rb") as p:
        shutil.copyfileobj(p, f, 8 << 20)
    f.write(b"\0" * (-(f.tell() - start + 12) % 8))
    f.write(struct.pack("<Q", f.tell() - start))
    f.write(b"GDPC")
PY

echo "自检（本机 Godot 加载 exe 内嵌的 pck）："
SELF=$(cd "$TMP" && godot --headless --main-pack "$ROOT/$OUT" --fixed-fps 60 -- --selftest 2>&1 | grep "SELFTEST")
echo "$SELF"
echo "$SELF" | grep -q "资源目录：res://assets_gen" || { echo "自检失败：没有从内嵌 pck 读到资源"; exit 1; }
echo "$SELF" | grep -q "SELFTEST OK" || { echo "自检失败"; exit 1; }
echo "完成（$ARCH）：$(pwd)/$OUT（$(du -h "$OUT" | cut -f1)）"
