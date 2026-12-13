# DNF-Fight

> 非官方学习项目，仅供学习交流。项目中的美术和音频资源版权归原权利人所有。

DNF-Fight 是基于 DNF 60 级版本移植的 macOS (arm64)单机游戏，还原了原版的**决斗场**和**死亡之塔**，并新增了**人机对战**、**局域网对战**和**闯关模式**。

段位沿用原版的决斗场段位体系，随段位提升解锁更高的角色等级。

## 已知问题

1. 目前只有鬼剑士可以选择武器，其他职业暂不支持；不同武器的音效没有区分。
2. 部分职业的技能特效尚未还原。
3. 命中与回避判定和原版有细微差别。
4. 局域网对战尚未充分测试。
5. 死亡之塔尚未充分测试。

## 安装

推荐直接从 [Releases](https://github.com/Yeekyo/DNF-Fight/releases) 下载 dmg 安装。仅支持 Apple 芯片（arm64）的 Mac，需要 macOS 11 及以上。

### 首次打开提示“已阻止”

应用没有经过 Apple 公证，第一次双击会被系统拦截。解决办法：

1. 打开 **系统设置 → 隐私与安全性**；
2. 在“安全性”一栏找到“已阻止‘DNF决斗场’以保护 Mac”，点击 **仍要打开**。

![仍要打开](screenshot.png)

## 从源码打包

1. 安装 [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/)，将 `godot` 命令加入 PATH，并在编辑器中安装 4.7.2 的导出模板（版本必须一致）。
2. 安装 Git LFS 并克隆仓库（`assets_gen/` 中的 webp / ogg / png 通过 LFS 存储）：

   ```sh
   brew install git-lfs && git lfs install
   git clone https://github.com/Yeekyo/DNF-Fight.git
   ```

   如果克隆前没有安装 LFS，进入仓库后执行 `git lfs pull` 补齐资源。
3. 打包：

   ```sh
   cd DNF-Fight && ./export_mac.sh
   ```

   产物位于 `export/DNF决斗场.app` 和 `export/DNF决斗场.dmg`。

## 声明

本项目仅供学习使用，不得用于商业用途。仓库中的游戏资源来自网络，版权归原权利人所有；如有侵权，请提交 issue，我们会及时处理。
