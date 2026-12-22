# PieMenu

**常驻悬浮球 + 原地绽放的饼菜单启动器** — 纯 Qt Quick 实现的轻量 Wayland 启动器，视觉取自终末地风格的纸白 / 墨黑 / 亮黄（支持换主题色）。

![ball](preview-ball.png)
![idle](preview-idle.png)
![hover](preview-hover.png)
![fire](preview-fire.png)
![settings](preview-settings.png)

> 当前版本：**v1.3.4**（见 [CHANGELOG.md](CHANGELOG.md)）

## 特性

- **常驻悬浮球**：置顶但不抢焦点，`exclusionZone = 0`，只占球本体那一小块输入区域，其他窗口照常点击
- **原地绽放饼菜单**：左键点球，从球心缩放展开 640×640 饼菜单（无暗幕遮罩；菜单打开时全屏透明层只收指针以支持移出检测，面板外点击即收起）
- **左上角品牌牌可点**：点击菜单左上角的 `PIE MENU` 小牌 → 收起菜单并打开桌面应用启动菜单（KDE Plasma Kickoff / Dashboard，走 `org.kde.PlasmaShell.activateLauncherMenu`）
- **高自定义设置窗口**：右键悬浮球弹出 960×740 窗口，仿 KDE 系统设置的左侧分类 + 右侧页面，**暗色终末地 HUD 配色**（墨黑底 + 纸白字 + 主题色强调，不再大片亮色刺眼）；分「外观 / 交互 / 菜单项 / 系统」四页，带悬浮球实时预览
- **设置窗口可拖动**：按住标题栏或左侧品牌区即可移动，跟手不卡（窗口本身是全屏透明固定层，拖动只移动内部 960×740 面板并同步输入掩码；layer-shell 归合成器管，KWin 的 Meta+拖动只管普通窗口，所以自绘拖动区）；位置夹在屏幕内
- **菜单项 1–12 项可增删排序**：`+ 添加菜单项` / 删除 / ↑↓ 调顺序；每项中文标签 / EN / 执行命令可直接输入，点击字形按钮循环切换 8 种矢量字形，改动即时生效并写入 `settings.json`
- **主题换肤**：6 套色板（终末地黄 / 琥珀橙 / 源石青 / 警戒红 / 协议蓝 / 紫电），悬浮球、饼菜单、设置窗口同步换色
- **更多可调项**：球体尺寸连续滑杆（72–160）、不透明度、饼菜单半径（80%–105%）、动画速度（0.6× / 1.0× / 1.4×）、展开方式、贴边吸附、记住位置、悬停旋转、鼠标移出自动收起、失焦自动收起
- **自由拖动**：球窗口是固定全屏透明 layer-shell 层，拖动时只改内部坐标，不受 Wayland 重定位延迟影响
- **设置持久化**：`settings.json` 原子写入；位置、尺寸、主题、缩放、动画、菜单项等重启后恢复，兼容 v1.0.x / v1.1.0 旧配置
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

开机自启：右键悬浮球 → 设置窗口「系统」页打开「开机自启」，会写入 `~/.config/autostart/pie-menu.desktop`。手动方式：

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

停止常驻：设置窗口「系统」页「退出常驻」，或 `pkill -f 'pie-menu/Main.qml'`。

## 使用

| 操作 | 效果 |
|---|---|
| 左键单击悬浮球 | 从球心原地展开饼菜单 |
| 按住拖动 | 移动悬浮球（松开后可选自动贴边吸附） |
| 右键单击悬浮球 | 打开设置窗口（960×740，屏幕居中） |
| 按住设置窗口标题栏 / 左侧品牌区拖动 | 移动设置窗口（自绘拖动；不受合成器 Meta+拖动管辖） |
| 菜单内鼠标悬停扇区 | 高亮该项 |
| 左键点击扇区 | 执行对应命令并收起菜单 |
| 左键点击左上角 `PIE MENU` 小牌 | 收起菜单并打开系统应用启动菜单（Plasma Kickoff） |
| 数字键 `1`–`9` / `0`（第 10 项）/ `Enter` | 执行对应项 / 当前悬停项 |
| `Esc`、右键、点击环外 / 菜单面板外任意位置、鼠标移出弹层 | 收起菜单回到悬浮球（移出/失焦可在设置里关闭） |

> 键盘快捷键依赖合成器是否把焦点交给临时弹层；若在某个合成器下无响应，鼠标交互不受影响。

## 设置

右键悬浮球打开设置窗口（暗色两侧栏布局：左侧分类栏 + 右侧页面，`Esc` 或点右上角叉关闭，默认点到别的窗口自动收起）。按住标题栏或左侧品牌区可拖动窗口；所有改动即时生效并写入 `settings.json`：

| 分类 | 项目 | 可选值 / 说明 |
|---|---|---|
| 外观 | 球体大小 | 滑杆 72–160 px 连续调节（以球心为基准缩放），另有 小 84 / 标准 108 / 大 132 三档预设 |
| 外观 | 不透明度 | 滑杆 40%–100%，5% 步进 |
| 外观 | 主题色 | 6 套色板：终末地黄 / 琥珀橙 / 源石青 / 警戒红 / 协议蓝 / 紫电 |
| 外观 | 菜单半径 | 滑杆 80%–105%，同步缩放扇形、图标、编号与标签半径 |
| 外观 | 悬停旋转 | 关 / 开：鼠标停在悬浮球上时警示带与中心小饼图是否旋转 |
| 外观 | 实时预览 | 复用 `ball.frag.qsb` 的悬浮球预览（尺寸 / 不透明度 / 主题同步） |
| 交互 | 展开方式 | 单击 / 双击（双击需 380ms 内完成，防误触） |
| 交互 | 动画速度 | 快速 0.6× / 标准 1.0× / 慢速 1.4×（展开、收起、扫描、确认动画） |
| 交互 | 贴边吸附 | 松手后动画吸到最近左右屏幕边缘 |
| 交互 | 记住位置 | 开启时持久化球坐标；关闭则每次回到右侧垂直居中 |
| 交互 | 鼠标移出收起 | 指针离开菜单弹层后自动收起；关闭则需点环外 / 右键 / Esc |
| 交互 | 失焦自动收起 | 菜单或设置窗口切到别的窗口 / 桌面时自动收起 |
| 菜单项 | 1–12 项 | `+ 添加菜单项` / 删除 / ↑↓ 调整顺序 / 恢复默认项；编辑中文标签 / EN / 执行命令（`sh -c`）；点击字形循环切换 8 种矢量字形；回车或失焦提交 |
| 系统 | 开机自启 | 切换 `~/.config/autostart/pie-menu.desktop` |
| 系统 | 配置文件 | 显示当前生效的 `settings.json` 路径 |
| 系统 | 悬浮球位置 | 一键回到出厂停靠位（屏幕右侧垂直居中） |
| 系统 | 恢复默认 | 恢复全部设置（主题、尺寸、缩放、交互与默认 8 个菜单项） |
| 系统 | 退出常驻 | 结束进程（自启开启的话下次登录会再拉起） |

`settings.json` 默认位于程序目录；如果目录只读（如装到系统路径），自动回退到 `~/.config/pie-menu/settings.json`。字段示例：

```json
{
  "ballSize": 108,
  "ballOpacity": 1,
  "snapEdges": false,
  "doubleClickOpen": false,
  "rememberPos": true,
  "menuScale": 1,
  "animSpeed": 1,
  "autoCloseOnLeave": true,
  "closeOnFocusLost": true,
  "ballSpinEnabled": true,
  "theme": "endfield",
  "ballX": 1812,
  "ballY": 560,
  "items": [
    { "label": "终端", "en": "TERMINAL", "glyph": "terminal", "cmd": "kitty" }
  ]
}
```

- `items` 可省略（回退默认 8 项）、可缺字段、非法 `glyph` 回退为按位默认字形；支持 1–12 项（按原顺序保存，超过 12 截断）
- 新字段全部可缺省：旧版配置读入时自动采用默认值（`menuScale=1`、`animSpeed=1`、`theme="endfield"` 等）
- `ballSize` 夹在 72–160、`ballOpacity` 夹在 0.40–1.0、`menuScale` 夹在 0.80–1.05、`animSpeed` 夹在 0.5–1.5
- 设置窗口里的改动通过 `QSaveFile` 原子写盘，不会出现半截 JSON

## 自定义

### 菜单项

推荐直接在设置窗口「菜单项」页编辑（即时生效并持久化）。也可以改 `settings.json` 的 `items`，或改 `Main.qml` 顶部的 `defaultItems`（仅恢复默认时使用；`items` 是当前生效值）：

```qml
readonly property var defaultItems: [
    { label: "终端", en: "TERMINAL", glyph: "terminal", cmd: "kitty" },
    // …
]
```

可用字形（`Glyph.qml`，设置窗口点击字形按此顺序循环）：`terminal` `files` `edit` `browser` `media` `calc` `settings` `capture`。

默认命令以 KDE 环境为例，请改成自己常用的应用。

### 配色与着色器

- 主题色板：`Main.qml` 顶部的 `themes` 数组（每套含 `a` 主色 / `b` 辅色 / `c` 第三色和一个 `id`），设置窗口切换后写入 `settings.json` 的 `theme` 字段
- 着色器不再写死颜色：`ball.frag` / `ring.frag` 通过 uniform `uCA / uCB / uCC`（`ring.frag` 另有 `uHlC` 承载第 9–12 个扇区的高亮量）接收颜色与高亮；`Main.qml` 里各 `ShaderEffect` 用 `Qt.vector3d(root.cYellow.r, ...)` 绑定
- 几何参数：`innerR=112` `outerR=240` `hubR=94` `gapDeg=2.4` `sceneSize=640` `iconR=164` `labelR=199` `indexR=131`，运行时全部乘以 `menuScale`
- 修改 `ball.frag` / `ring.frag` 后，需要重新用 `qsb`（Qt Shader Tools）编译成 `.qsb`：

```bash
qsb --qt6 -o ball.frag.qsb ball.frag
qsb --qt6 -o ring.frag.qsb ring.frag
```

（`--qt6` 等价于 `--glsl "100 es,120,150" --hlsl 50 --msl 12`）

> NixOS 里 `qsb` 在 `qt6.qtshadertools` 包中（`nix shell nixpkgs#qt6.qtshadertools -c qsb ...`）。Qt 6.12 的 `ShaderEffect` 只接受 `.qsb`，不支持内联 GLSL 字符串。

## 目录结构

```
pie-menu/
├─ host.cpp              C++ 宿主源码：PieCursor（指针/输入掩码）+ PieSettings（设置/自启/路径）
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

- **设置窗口为什么不能用 Meta+拖动 / v1.3.1 修了什么**：设置窗口是 `layer-shell` 的 `overlay` surface，不是普通 xdg-toplevel，KWin 不把它纳入窗口管理/移动快捷键；因此窗口内自绘了标题栏与侧栏两块拖动区。v1.3.0 的做法是改 layer-shell margins 来挪窗口，每次改都触发合成器重配（卡顿来源）；v1.3.1 改为与悬浮球同源——窗口固定全屏透明，拖动只改内部 960×740 面板的 `x/y`（本地重绘），同时用 `setSettingsMask` 更新输入区域掩码，面板外点击穿透。指针坐标仍 16ms 轮询 `pieCursor.pos()`。
- **为什么不用 `qml` 运行时工具**：`qml` 加载 Item 根时会自动开一个多余的 `Qml Runtime` 宿主窗口，且 Item 根下静态声明的 `Window { visible: true }` 不显示。本项目改为极简 C++ 宿主 + `Component { Window {...} }` 动态 `createObject(null)`，屏幕上只剩悬浮球、饼菜单（展开时）、设置窗口（打开时）。
- **拖动为什么不用 `mapToGlobal`**：Wayland 下移动 layer surface 必须改 margin 并等合成器 configure 往返，至少滞后 1–2 帧；若用 `mapToGlobal` 取指针坐标，会因滞后窗口位置形成反馈回路，越拖越偏。现在 `pieCursor.pos()` 直接读合成器的全局指针位置，球窗口固定全屏透明，拖动时窗口本身完全不动。
- **鼠标移出收起（v1.3.2 加入，v1.3.3 修坐标系，v1.3.4 修「不收回」）**：原先靠 QML `MouseArea.onExited`，Wayland layer-shell 下收不到指针离开事件；改为菜单打开期间每 40ms 轮询 `pieCursor.pos()`。
  - v1.3.2 用屏幕坐标 `(menuX..menuX+640)` 判定，但菜单窗是 640×640 且靠 layer-shell margin 定位，Wayland 下 `QCursor::pos()` 按窗口局部坐标返回，永远落不进「全局矩形」→ 点球展开立刻被收起。
  - v1.3.3 把菜单窗也改成和悬浮球 / 设置窗一样的**全屏透明固定层**（窗口固定 (0,0)，640×640 面板是内部 `base` Item，`x/y = menuX/menuY`），`pieCursor.pos()` 恢复真实全局坐标；检测改为**相对菜单面板的局部坐标**：`lx = p.x - menuX`、`ly = p.y - menuY`，在 `0..sceneSize` 内即视为在菜单内，出界 140ms 后 `closeMenu()`（受 `autoCloseOnLeave` 开关控制）。
  - v1.3.3 又给菜单层设了面板矩形 mask，结果真机鼠标移出面板**不再收起**：Wayland 没有「不靠 pointer 事件读全局指针」的协议，mask 裁到面板后，指针移出面板时 `wl_pointer` 焦点转给下层窗口，本应用收不到 motion，QCursor 冻结在面板内最后位置，`leavePoll` 永远判 inside。v1.3.4 **取消菜单层的 mask**（打开期间整屏收指针事件，motion 不断更新），并新增 `backdrop` MouseArea 接住面板外点击当「点击环外」收起。代价：菜单打开期间整屏点击被菜单层接住（模态），点任何位置都会先收起菜单，不再穿透给下层窗口。
- **输入穿透**：球窗口、设置窗口都是全屏透明固定层，均通过 `QWindow::setMask`（Wayland 下转为 `wl_surface.set_input_region`）限定输入区域：球只占球本体矩形（`setBallMask`）、设置窗只占 960×740 面板矩形（`setSettingsMask`，拖动时同步更新），其他区域点击穿透到下层窗口。**菜单窗口例外**：打开期间不设 mask（整屏收指针），面板外点击由 `backdrop` 收起菜单，不穿透。
- **执行命令**：QML 通过 stderr 输出 `PIE_EXEC:<cmd>`，`run.sh` 捕获后 `setsid sh -c` 后台执行，脱离进程组。
- **QML 模块路径**：`run.sh` 用 `ldd pie-menu-host` 找到 `libQt6Quick` 路径并反推同版本 `lib/qt-6/qml`，避免与系统中另一套 Qt 混用导致静默无窗口。

## 已知限制

- 仅支持 Wayland（X11 下 layer-shell 不生效）；不支持 GNOME / Mutter
- 菜单最多 12 项（着色器 `uHlA/uHlB/uHlC` 上限）；12 项时扇区较窄，建议标签用短词，必要时调小「菜单半径」里的字号观感或减少项目
- 悬浮球和菜单/设置窗的矩形 surface 四角透明像素仍会接收点击（未做圆角级输入区域；悬浮球矩形 108×108 影响很小）
- HarmonyOS Sans 子集不含中文，中文回退到 `Noto Sans CJK SC`
- 默认菜单命令按 KDE 桌面配置，更换桌面环境后请自行修改 `items`
- 冷启动需要 1–3 秒（只在拉起常驻进程时发生一次）

## 版本号规则

版本号 `a.b.c` 按改动性质递增（任一高位进位时低位归零）：

| 位 | 触发条件 | 例子 |
|---|---|---|
| `c` | bug 修复、视觉微调（配色 / 排版 / 文案等，除非改动大到算 a） | 修拖动抖动、把设置页换成暗色、改标题栏高度 |
| `b` | 新增功能 | 设置窗口、菜单项增删排序、主题换肤 |
| `a` | 整体特别大的视觉或功能更新 | 整套界面重做、交互模型重写 |

## 致谢与许可

- 视觉风格灵感及部分素材参考：`endfield-launcher`（GPL-3.0-only）与终末地相关同人设计；《明日方舟：终末地》相关美术、名称版权归鹰角网络（Hypergryph）所有，本项目为非官方同人作品
- 字体：HarmonyOS Sans（华为，按字体许可使用）
- 代码：**AGPL-3.0-only**，见 [LICENSE](LICENSE)

Copyright (C) 2026 HimuroSenalyc
