#!/bin/zsh
# 导出 macOS 版（本机 ad-hoc 签名，不公证），按架构单独出包，不出 universal：
#   ./export_mac.sh          → arm64（Apple 芯片）：export/DNF决斗场.app、DNF决斗场.dmg
#   ./export_mac.sh x86_64   → x86_64（Intel 芯片）：export/DNF决斗场-x86_64.app、DNF决斗场-x86_64.dmg
#   加 --app-only 只出 .app、不打 DMG（例：./export_mac.sh --app-only、./export_mac.sh x86_64 --app-only）
# 1) Godot 导出（pck 里只有脚本和 data/、dnf/ 的 JSON）
# 2) 主程序只留目标架构（官方模板只有 universal，预设里直接选单一架构会找不到模板，所以导出后用 lipo 瘦身）
# 3) 把原版资源 DNF-Fight/assets_gen 克隆进 .app/Contents/Resources/assets_gen（APFS 写时复制，基本不占额外空间）
# 4) Info.plist 加 NSAppSleepDisabled（联机防 App Nap），重新 ad-hoc 签名（改了包内容后原签名失效）
# 5) headless 自检：加载资源并跑 15 秒人机对战（x86_64 版在 Apple 芯片上经 Rosetta 运行）
# 6) 打 DNF-Fight/export/DNF决斗场.dmg（HFS+ + ULMO/LZMA：实测比 APFS 或 UDZO 小 20~90MB；ULMO 需 macOS 10.15+：arm64 版本来就要 11+；x86_64 版在 10.14 及更早的 Intel Mac 上打不开 DMG，可直接拷 .app）
# 资源体积：tools/shrink.py 已把 PNG 量化、音效降采样（build_assets.py 生成时自动执行），原始资源备份在 backup/assets_gen。
# 仅限本机个人使用，不要分发（含原版客户端资源）。
set -e
cd "${0:A:h}"
ARCH="arm64"
APP_ONLY=0
for a in "$@"; do
	case "$a" in
		--app-only) APP_ONLY=1 ;;
		*) ARCH="$a" ;;
	esac
done
case "$ARCH" in
	arm64) SUFFIX="" ;;
	x86_64) SUFFIX="-x86_64" ;;
	*) echo "用法：./export_mac.sh [arm64|x86_64] [--app-only]（默认 arm64，出 .app + DMG）"; exit 1 ;;
esac
APP="export/DNF决斗场${SUFFIX}.app"
command -v godot >/dev/null || { echo "找不到 godot 命令：安装 Godot 4.7 并装好 macOS 导出模板"; exit 1; }
[[ -f assets_gen/manifest.json ]] || { echo "缺少 assets_gen/manifest.json：先运行 tools/build_assets.py"; exit 1; }
[[ -f dnf/common/data/pvp_rules.json ]] || { echo "缺少 dnf/*/data：先运行 tools/build_reference.py"; exit 1; }
# 新克隆的仓库若没装 git-lfs，图片会是几行文本的 LFS 指针
SAMPLE=$(find assets_gen -name '*.webp' -print -quit)
if [[ -n "$SAMPLE" ]] && head -c 40 "$SAMPLE" | grep -q 'git-lfs'; then
	echo "assets_gen 里是 LFS 指针：先执行 git lfs install && git lfs pull"; exit 1
fi
# 新克隆没有 .godot 缓存：先导入一遍，否则 class_name 未注册会导致脚本报错
[[ -d .godot ]] || godot --headless --path . --import
mkdir -p export
rm -rf "$APP"
godot --headless --path . --export-release "macOS" "$APP"
BIN="$APP/Contents/MacOS/$(defaults read "${PWD}/$APP/Contents/Info" CFBundleExecutable)"
[[ -f "$BIN" ]] || { echo "导出失败：缺少主程序"; exit 1; }
lipo "$BIN" -thin "$ARCH" -output "$BIN.$ARCH" && mv "$BIN.$ARCH" "$BIN"
RES="$APP/Contents/Resources/assets_gen"
mkdir -p "$RES"
cp -cR assets_gen/ "$RES/" 2>/dev/null || cp -R assets_gen/ "$RES/"
rm -f "$RES/.gdignore"
find "$RES" -name .DS_Store -delete
# 联机：禁止 App Nap（窗口失去焦点时系统降速会让锁步对战卡顿）；屏幕常亮用 Godot 默认的 keep_screen_on（未关闭）
/usr/libexec/PlistBuddy -c "Set :NSAppSleepDisabled true" "$APP/Contents/Info.plist" 2>/dev/null \
	|| /usr/libexec/PlistBuddy -c "Add :NSAppSleepDisabled bool true" "$APP/Contents/Info.plist"
codesign --force --deep -s - "$APP"
echo "自检："
arch "-$ARCH" "$BIN" --headless --fixed-fps 60 -- --selftest 2>&1 | grep "SELFTEST"
if (( APP_ONLY )); then
	echo "完成（$ARCH，只出 .app）：$(pwd)/$APP"
	exit 0
fi
DMG="export/DNF决斗场${SUFFIX}.dmg"
STAGE="$(mktemp -d)"
cp -cR "$APP" "$STAGE/" 2>/dev/null || cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "DNF决斗场" -fs HFS+ -format ULMO -srcfolder "$STAGE" "$DMG"
rm -rf "$STAGE"
echo "完成（$ARCH）：$(pwd)/$APP"
echo "DMG：$(pwd)/$DMG（$(du -h "$DMG" | cut -f1)）"
