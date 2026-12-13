# DNF决斗场

Godot 4.7 工程。私有仓库，含原版客户端资源，仅限个人使用，不要公开或分发。

## 在新电脑上打包 macOS 版

1. 安装 Godot 4.7.2，把 `godot` 命令加到 PATH，并在编辑器里安装 4.7.2 的导出模板。
2. 安装 Git LFS 后克隆（`assets_gen/` 里的 webp / ogg / png 走 LFS）：
   ```sh
   brew install git-lfs && git lfs install
   git clone <仓库地址> DNF-Fight
   ```
   如果克隆前没装 LFS，补一句 `git lfs pull`。
3. 打包：`./export_mac.sh` → `export/DNF决斗场.app` 和 `export/DNF决斗场.dmg`。

## 目录

- `scripts/` `scenes/`：游戏本体；`dnf/`：战斗内核（`dnf/*/data/` 是从原版 PVF 生成的数据）
- `data/`：手工配置（地图、AI、物理参数等）
- `assets_gen/`：从原版客户端解出的图片、音效和 PVF JSON（生成工具不在本仓库）
- `tests/`：headless 自检脚本
