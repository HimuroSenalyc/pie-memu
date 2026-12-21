# PieMenu

**常驻悬浮球 + 原地绽放的饼菜单启动器** — 纯 Qt Quick 实现的轻量 Wayland 启动器，视觉取自终末地风格的纸白 / 墨黑 / 亮黄。

![ball](preview-ball.png)
![idle](preview-idle.png)
![hover](preview-hover.png)
![fire](preview-fire.png)

> 当前版本：**v1.0.1**（见 [CHANGELOG.md](CHANGELOG.md)）

## 特性

- **常驻悬浮球**：置顶但不抢焦点，`exclusionZone = 0`，只占球本体那一小块输入区域，其他窗口照常点击
- **原地绽放饼菜单**：左键点球，从球心缩放展开 640×640 饼菜单（无全屏遮罩、无多余窗口）
- **左上角品牌牌可点**：点击菜单左上角的 `PIE MENU` 小牌 → 收起菜单并打开桌面应用启动菜单（KDE Plasma Kickoff / Dashboard，走 `org.kde.PlasmaShell.activateLauncherMenu`）
- **右键设置面板**：球体大小（小 / 标准 / 大）、不透明度、单击 / 双击展开、贴边吸附、记住位置、开机自启、恢复默认、退出常驻
- **自由拖动**：球窗口是固定全屏透明 layer-shell 层，拖动时只改内部坐标，不受 Wayland 重定位延迟影响
- **设置持久化**：`settings.json` 原子写入；位置、大小、透明度等重启后恢复
- **轻量渲染**：全部 UI 走 GPU `ShaderEffect`（预编译 `.qsb`），没有 Electron / Chromium / DOM / Canvas
- **建议分辨率**：高 PPI 屏 + 分数缩放（如 2.8K 14" @ 1.5x）

## 环境要求

- Linux + Wayland 合成器，需支持 `wlr-layer-shell`：**KDE Plasma 6（KWin）、Hyprland、Sway、Niri** 等
  - 注：GNOME / Mutter 不实现 layer-shell，无法运行
- Qt 6（Core、Gui、Qml、Quick）
- `layer-shell-qt` 提供的 QML 模块 `org.kde.layershell`
- 构建宿主还需要：`moc`、C++17 编译器（g++），或 CMake ≥ 3.21

Debian / Ubuntu 一般需要 `qt6-base-dev qt6-declarative-dev qt6-wayland` 和提供 `org.kde.layershell` 的 layer-shell-qt 开发包（各发行版包名不同，关键字 `layer-shell-qt`）。

## 构建

工作目录内直接构建（二进制输出到源码目录，与 `Main.qml` / `run.sh` 放在一起）：

```bash
./build.sh
```

或使用 CMake：

```bash
cmake -B build && cmake --build build
```

`pie-menu-host` 与本地 Qt 版本 ABI 绑定，请在本机构建，不要从别人那里拷贝二进制。

## 运行

```bash
./run.sh
```

也可以用 `./pie-menu-host --version` 查看版本。

开机自启：右键悬浮球 → 设置面板里打开「开机自启」，会写入 `~/.config/autostart/pie-menu.desktop`。手动方式：

```bash
mkdir -p ~/.config/autostart
cat > ~/.config/autostart/pie-menu.desktop <<EOF
[Desktop Entry]
Type=Application
Name=PieMenu Ball
Exec=/usr/bin/env bash "$(pwd)/run.sh"
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
```

停止常驻：设置面板底部「退出常驻」，或 `pkill -f 'pie-menu/Main.qml'`。

## 使用

| 操作 | 效果 |
|---|---|
| 左键单击悬浮球 | 从球心原地展开饼菜单 |
| 按住拖动 | 移动悬浮球（松开后可选自动贴边吸附） |
| 右键单击悬浮球 | 打开设置面板 |
| 菜单内鼠标悬停扇区 | 高亮该项 |
| 左键点击扇区 | 执行对应命令并收起菜单 |
| 左键点击左上角 `PIE MENU` 小牌 | 收起菜单并打开系统应用启动菜单（Plasma Kickoff） |
| 数字键 `1`–`8` / `Enter` | 执行对应项 / 当前悬停项 |
| `Esc`、右键、点击环外、鼠标移出弹层 | 收起菜单回到悬浮球 |

> 键盘快捷键依赖合成器是否把焦点交给临时弹层；若在某个合成器下无响应，鼠标交互不受影响。

## 设置

右键悬浮球打开面板，改动即时生效并写入 `settings.json`：

| 项目 | 可选值 / 说明 |
|---|---|
| 球体大小 | 84 / 108 / 132（以球心为基准缩放） |
| 不透明度 | 100% / 85% / 70% |
| 展开方式 | 单击 / 双击（双击需 380ms 内完成，防误触） |
| 贴边吸附 | 松手后动画吸到最近左右边缘 |
| 记住位置 | 开启时持久化球坐标；关闭则每次回到右侧垂直居中 |
| 开机自启 | 切换 `~/.config/autostart/pie-menu.desktop` |
| 恢复默认 | 恢复上述全部默认值 |
| 退出常驻 | 结束进程（自启开启的话下次登录会再拉起） |

`settings.json` 默认位于程序目录；如果目录只读（如装到系统路径），自动回退到 `~/.config/pie-menu/settings.json`。

## 自定义

### 菜单项

编辑 `Main.qml` 顶部的 `items`（最多 8 项；`cmd` 交给 `sh -c` 执行）：

```qml
readonly property var items: [
    { label: "终端", en: "TERMINAL", glyph: "terminal", cmd: "kitty" },
    { label: "文件", en: "FILES",    glyph: "files",    cmd: "dolphin" },
    { label: "编辑", en: "EDITOR",   glyph: "edit",     cmd: "kitty nvim" },
    { label: "浏览", en: "BROWSER",  glyph: "browser",  cmd: "xdg-open https://cn.bing.com" },
    { label: "影音", en: "MEDIA",    glyph: "media",    cmd: "vlc" },
    { label: "计算", en: "CALC",     glyph: "calc",     cmd: "kcalc" },
    { label: "设置", en: "SYSTEM",   glyph: "settings", cmd: "systemsettings" },
    { label: "截屏", en: "CAPTURE",  glyph: "capture",  cmd: "spectacle" }
]
```

可用字形（`Glyph.qml`）：`terminal` `files` `edit` `browser` `media` `calc` `settings` `capture`。

默认命令以 KDE 环境为例，请改成自己常用的应用。

### 配色与着色器

- 颜色常量：`Main.qml` 顶部 `cPaper / cInk / cYellow / cAccent / cAmber`，以及 `ball.frag`、`ring.frag` 顶部常量
- 几何参数：`innerR=112` `outerR=240` `hubR=94` `gapDeg=2.4` `sceneSize=640` `iconR=164` `labelR=199` `indexR=131`
- 修改 `ball.frag` / `ring.frag` 后，需要重新用 `qsb`（Qt Shader Tools）编译成 `.qsb`：

```bash
qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o ball.frag.qsb ball.frag
qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o ring.frag.qsb ring.frag
```

> NixOS 里 `qsb` 在 `qt6.qtshadertools` 包中（`nix shell nixpkgs#qt6.qtshadertools -c qsb ...`）。Qt 6.12 的 `ShaderEffect` 只接受 `.qsb`，不支持内联 GLSL 字符串。

## 目录结构

```
pie-menu/
├─ host.cpp              C++ 宿主源码：PieCursor（指针/输入掩码）+ PieSettings（设置/自启）
├─ Main.qml              全部界面与交互（ballWin / menuWin / settingsWin 三个动态窗口）
├─ Glyph.qml             8 个墨色矢量菜单字形
├─ ball.frag(.qsb)       悬浮球 GPU 着色器（纸白盘面、警示纹、小饼图）
├─ ring.frag(.qsb)       饼菜单扇区着色器（高亮/执行态/扫描线）
├─ build.sh / CMakeLists 构建脚本
├─ run.sh                启动脚本（定位 Qt QML 模块、启动宿主、执行 PIE_EXEC 命令）
├─ fonts/                HarmonyOS Sans 子集（拉丁/数字）
├─ assets/               品牌小图
├─ preview-*.png         截图
├─ settings.json         本机设置（已 gitignore）
├─ LICENSE               AGPL-3.0-only
└─ CHANGELOG.md
```

## 实现要点

- **为什么不用 `qml` 运行时工具**：`qml` 加载 Item 根时会自动开一个多余的 `Qml Runtime` 宿主窗口，且 Item 根下静态声明的 `Window { visible: true }` 不显示。本项目改为极简 C++ 宿主 + `Component { Window {...} }` 动态 `createObject(null)`，屏幕上只剩悬浮球、饼菜单（展开时）、设置面板（打开时）。
- **拖动为什么不用 `mapToGlobal`**：Wayland 下移动 layer surface 必须改 margin 并等合成器 configure 往返，至少滞后 1–2 帧；若用 `mapToGlobal` 取指针坐标，会因滞后窗口位置形成反馈回路，越拖越偏。现在 `pieCursor.pos()` 直接读合成器的全局指针位置，球窗口固定全屏透明，拖动时窗口本身完全不动。
- **输入穿透**：全屏球窗口通过 `QWindow::setMask`（Wayland 下转为 `wl_surface.set_input_region`）只让球本体矩形接收输入，其他区域点击穿透到下层窗口。
- **执行命令**：QML 通过 stderr 输出 `PIE_EXEC:<cmd>`，`run.sh` 捕获后 `setsid sh -c` 后台执行，脱离进程组。
- **QML 模块路径**：`run.sh` 用 `ldd pie-menu-host` 找到 `libQt6Quick` 路径并反推同版本 `lib/qt-6/qml`，避免与系统中另一套 Qt 混用导致静默无窗口。

## 已知限制

- 仅支持 Wayland（X11 下 layer-shell 不生效）；不支持 GNOME / Mutter
- 菜单最多 8 项（着色器 `uHlA/uHlB` 上限）
- 悬浮球和菜单/设置窗的矩形 surface 四角透明像素仍会接收点击（未做圆角级输入区域；悬浮球矩形 108×108 影响很小）
- HarmonyOS Sans 子集不含中文，中文回退到 `Noto Sans CJK SC`
- 默认菜单命令按 KDE 桌面配置，更换桌面环境后请自行修改 `items`
- 冷启动需要 1–3 秒（只在拉起常驻进程时发生一次）

## 致谢与许可

- 视觉风格灵感及部分素材参考：`endfield-launcher`（GPL-3.0-only）与终末地相关同人设计；《明日方舟：终末地》相关美术、名称版权归鹰角网络（Hypergryph）所有，本项目为非官方同人作品
- 字体：HarmonyOS Sans（华为，按字体许可使用）
- 代码：**AGPL-3.0-only**，见 [LICENSE](LICENSE)

Copyright (C) 2026 HimuroSenalyc
