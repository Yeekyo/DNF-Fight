# DNF-Fight

> 非官方学习项目，仅供学习交流。项目中的美术和音频资源版权归原权利人所有。

DNF-Fight 是基于 DNF 60 级版本移植的单机游戏，支持 macOS 和 Windows，还原了原版的**决斗场**和**死亡之塔**，并新增了**人机对战**、**局域网对战**和**闯关模式**。

段位沿用原版的决斗场段位体系，随段位提升解锁更高的角色等级。

## 已知问题

1. 目前只有鬼剑士可以选择武器，其他职业暂不支持；不同武器的音效没有区分。
2. 部分职业的技能特效尚未还原。
3. 命中与回避判定和原版有细微差别。
4. 局域网对战尚未充分测试。
5. 死亡之塔尚未充分测试。
6. Windows 版尚未充分测试。

## 安装

从 [Releases](https://github.com/Yeekyo/DNF-Fight/releases) 下载对应平台的安装包：

| 平台 | 文件 | 系统要求 |
|---|---|---|
| macOS（Apple 芯片） | `DNF决斗场-macos-arm64.dmg` | macOS 11 及以上 |
| macOS（Intel 芯片） | `DNF决斗场-x86_64.dmg` | macOS 10.15 及以上 |
| Windows（ARM64） | `DNF决斗场-windows-arm64.exe` | Windows 10 / 11 ARM64 设备（如骁龙笔记本） |

### macOS：首次打开提示“已阻止”

应用没有经过 Apple 公证，第一次双击会被系统拦截。解决办法：

1. 打开 **系统设置 → 隐私与安全性**；
2. 在“安全性”一栏找到“已阻止‘DNF决斗场’以保护 Mac”，点击 **仍要打开**。

![仍要打开](screenshot.png)

### Windows：免安装，双击运行

exe 是单个文件，资源已全部打包在内，放在任意目录双击即可运行。程序没有数字签名，首次运行会弹出“Windows 已保护你的电脑”，点击 **更多信息 → 仍要运行**。

## 从源码打包

1. 安装 [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/)，将 `godot` 命令加入 PATH，并在编辑器中安装 4.7.2 的导出模板（版本必须一致）。
2. 安装 Git LFS 并克隆仓库（`assets_gen/` 中的 webp / ogg / png 通过 LFS 存储）：

   ```sh
   brew install git-lfs && git lfs install
   git clone https://github.com/Yeekyo/DNF-Fight.git
   ```

   如果克隆前没有安装 LFS，进入仓库后执行 `git lfs pull` 补齐资源。
3. 打包（脚本只能在 macOS 上运行，Windows 版也在 Mac 上导出）：

   ```sh
   cd DNF-Fight
   ./export_mac.sh             # macOS arm64 → export/DNF决斗场.dmg
   ./export_mac.sh x86_64      # macOS x86_64 → export/DNF决斗场-x86_64.dmg
   ./export_win.sh             # Windows arm64 → export/DNF决斗场-windows-arm64.exe
   ./export_win.sh x86_64      # Windows x86_64 → export/DNF决斗场-windows-x86_64.exe
   ```

   macOS 脚本会同时生成 `.app`，加 `--app-only` 则只出 `.app` 不打 dmg。Windows 版缺少导出模板时，脚本会自动从 Godot 官方模板包中下载所需的那一个文件。每个脚本最后都会跑一遍自检，输出 `SELFTEST OK` 即为成功。

## 声明

本项目仅供学习使用，不得用于商业用途。仓库中的游戏资源来自网络，版权归原权利人所有；如有侵权，请提交 issue，我们会及时处理。
