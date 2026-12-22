# Changelog

> 版本规则：`a` 整体大改（大视觉/大功能）、`b` 新功能、`c` bug 或视觉微调，见 README「版本号规则」。

## v1.3.5 — 2026-12-22

- **回退 v1.3.4 的整屏捕获方案，并彻底删除「鼠标移出自动收起」功能**（用户决定：不接受菜单打开时整屏模态、点击不穿透的代价）
- `Main.qml` 移除 `autoCloseOnLeave` 属性、`pointerInMenu` 状态、`leavePoll` 与 `leaveTimer` 两个 Timer、`setAutoClose()`、`loadSettings`/`saveSettings`/`resetDefaults` 中的对应字段；设置窗「交互」页删除「鼠标移出收起 / CLOSE ON LEAVE」开关项（后续项编号前移）
- 恢复菜单层的 `setMenuMask` 输入掩码（`updateMenuMask()` / `host.cpp` 的 `PieCursor::setMenuMask` 回到 v1.3.3 行为）：菜单面板外点击重新穿透给下层窗口，不再有全屏 `backdrop`
- 菜单关闭方式：点击面板内环外区域、右键、`Esc`、失焦自动收起（`closeOnFocusLost` 开关保留）
- 旧 `settings.json` 里的 `autoCloseOnLeave` 字段会被忽略，下次保存时自然丢弃
- 验证：qmllint 0 error；重新构建；离屏冒烟无 QML 报错；Xvfb 截图检查设置窗「交互」页排版无空洞
- 版本 1.3.5

## v1.3.4 — 2026-12-22

- **修复「鼠标移出菜单不再自动收起」**（已由 v1.3.5 回退并移除该功能）：曾取消菜单层 mask、改整屏接收指针并加 `backdrop` 接住面板外点击，代价是菜单打开期间全屏模态、不穿透
- 版本 1.3.4

## v1.3.3 — 2026-12-22

- **修复「点悬浮球展开菜单立刻合上」**：v1.3.2 的移出检测用屏幕绝对坐标 `menuX..menuX+640` 与 `pieCursor.pos()` 比较，但 Wayland 下菜单窗是 640×640 且靠 layer-shell margin 定位，`QCursor::pos()` 返回的是窗口局部坐标系里的坐标，永远落不进全局矩形，于是展开 ~0.2s 就被 `leavePoll → leaveTimer → closeMenu()` 收起
- 菜单窗口改为与悬浮球/设置窗同源的**全屏透明固定层**（`width/height = scrW/scrH`，margins 0,0）；原 `base` 改为窗口内 640×640 菜单面板（显式 `x/y = menuX/menuY`、`width/height = sceneSize`），面板内坐标保持 0..640 不变
- 移出检测改为相对面板的局部坐标：`lx = p.x - menuX`、`ly = p.y - menuY`，`0 ≤ lx < sceneSize && 0 ≤ ly < sceneSize` 视为在菜单内
- `host.cpp` 新增 `PieCursor::setMenuMask(x,y,w,h)`（复用 `setWindowMask("PieMenu", ...)`），`openMenu()` 在 `visible = true` 前先设置，输入区域只留 640×640 面板，面板外点击穿透
- `menuMouse.onClicked` 中心判断由 `menuRoot.width/2` 改为 `root.sceneSize/2`（窗口已是全屏）
- 验证：qmllint 0 error；Xvfb 1920×1280 抓图确认全屏层内 640×640 面板仍在右侧原位置渲染；离屏测试确认窗口 800×800、面板 (160,160) 640×640、指针在面板外时自动收起、关掉开关则保持展开
- 版本 1.3.3

## v1.3.2 — 2026-12-22

- **修复鼠标移出收起（真机失效）**：原先靠 QML `MouseArea.onExited` 触发 `leaveTimer`，在 Wayland layer-shell 下收不到指针离开事件，开着「鼠标移出收起」开关鼠标移出弹层也不收；现改为菜单打开期间 40ms 轮询 `pieCursor.pos()`（合成器全局指针坐标，与拖动同源）判断是否还在 640×640 弹层矩形内，出界后启动 140ms `leaveTimer` 再 `closeMenu()`，140ms 内移回则取消；`onExited` 只保留品牌悬停复位
- `leaveTimer` 结束判定由 `menuMouse.containsMouse` 改为轮询维护的 `pointerInMenu`；`openMenu` 重置该状态
- 版本 1.3.2

## v1.3.1 — 2026-12-22

- **修复设置窗口拖动卡顿**：v1.3.0 拖动靠改 layer-shell margins 移动窗口，每帧触发合成器重配导致很卡、慢半拍；改为与悬浮球同一套方案——窗口固定全屏透明层，拖动只改内部 960×740 面板的 `x/y`（本地重绘），并同步更新输入区域掩码 `setSettingsMask`（`host.cpp` 新增 `PieCursor::setWindowMask(title, …)` 通用掩码接口）
- 打开设置窗时先设置掩码再显示，面板外区域保持点击穿透；`Main.qml` 的 `setBase` 从 `anchors.fill: parent` 改为显式 `x/y/width/height`
- 预览图 `preview-settings.png` 更新为 v1.3.1 面板

## v1.3.0 — 2026-12-22

- **设置窗口改为暗色 HUD 配色**：原纸白页面在大片亮色下缺乏明暗对比、刺眼；现在改为墨黑底（`#1b1b1b`）+ 深灰侧栏（`#121212`）+ 暗色卡片/输入框（`#252525` / `#262626`）+ 纸白文字（`#f2efe6`），主题色只作高亮/选中与指示
- **设置窗口可拖动**：layer-shell 窗口不是 xdg-toplevel，KWin 不接 Meta+拖动；新增自绘拖动区（顶部标题栏 + 左侧品牌区），按下后 16ms 轮询 `pieCursor.pos()` 改 `settingsX/settingsY`（margins），并对屏幕边界夹取；关闭按钮区域不参与拖动
- 侧栏底部提示补充拖动说明；版本号 1.3.0

## v1.2.0 — 2026-12-22

- **菜单项 1–12 项可增删排序**：设置窗口「菜单项」页新增 `+ 添加菜单项`、行内删除、↑ / ↓ 顺序调整、恢复默认项、可滚动列表；着色器新增 `uHlC` 高亮量支持第 9–12 扇区
- **主题换肤**：6 套色板（终末地黄 / 琥珀橙 / 源石青 / 警戒红 / 协议蓝 / 紫电）；`ball.frag` / `ring.frag` 去掉写死颜色，改为 uniform `uCA / uCB / uCC` 传入，悬浮球、饼菜单与设置窗口同步变色
- **更多设置项**（设计原则：下载即用，但全部可换）：
  - 外观：球体尺寸改为 72–160 连续滑杆（保留 84/108/132 预设）、菜单半径 80%–105%、悬停旋转开关
  - 交互：动画速度（0.6× / 1.0× / 1.4×）、鼠标移出自动收起、失焦自动收起开关
  - 系统：重置悬浮球到出厂停靠位
- 设置窗口加高到 960×740，外观 / 交互页内容完整显示；菜单项页超出可滚动
- `settings.json` 新增 `menuScale` `animSpeed` `autoCloseOnLeave` `closeOnFocusLost` `ballSpinEnabled` `theme` 字段；`items` 改为按实际数量保存（1–12），旧版 8 项配置直接兼容
- 菜单数字键扩展到 `1`–`9` 与 `0`（第 10 项）；每个扇区的高亮独立扩展到 12 路

## v1.1.0 — 2026-12-22

- **全新设置窗口**（右键悬浮球打开，960×620 屏幕居中）：仿 KDE 系统设置的两栏布局（左侧分类栏 + 右侧页面），终末地 HUD 风（深墨侧栏、纸白页面、亮黄高亮 / 顶部黄条 / 侧栏条码与编号）
- 四个分类页：
  - **外观**：球体大小三档卡片（84 / 108 / 132）、不透明度滑杆（40%–100%，5% 步进）、复用 `ball.frag.qsb` 的悬浮球实时预览
  - **交互**：展开方式（单击 / 双击）、贴边吸附、记住位置、操作速查
  - **菜单项**：8 个槽位可直接编辑中文标签 / EN / 执行命令，点击字形按钮在 8 种矢量字形间循环切换（改动即时生效并持久化）
  - **系统**：开机自启、显示实际 `settings.json` 路径、恢复默认（含菜单项）、退出常驻、版本与仓库信息
- `settings.json` 新增 `items` 数组持久化菜单项；读取时对缺字段 / 非法字形回退默认，仍兼容旧版配置
- 宿主 `pieSettings.path()` 暴露配置文件路径；版本号升至 1.1.0

## v1.0.1 — 2026-12-21

- 菜单左上角 `PIE MENU` 品牌小牌可点击：悬停高亮，点击收起饼菜单并调起 KDE Plasma 应用启动菜单
  （`org.kde.PlasmaShell.activateLauncherMenu`，依次尝试 `qdbus6` / `qdbus` / `busctl` / `dbus-send`）

## v1.0.0 — 2026-12-21

首个正式版。

- 常驻悬浮球（纸白盘 + 墨描边 + 琥珀细环 + 八扇区小饼图 + 黄菱形），hover / 按下 / 展开动效
- 左键点击悬浮球原地绽放 640×640 饼菜单（8 个可配置项，矢量字形 + GPU 着色器）
- 右键打开 340×416 设置面板：球体大小（84 / 108 / 132）、不透明度（100 / 85 / 70%）、
  单击 / 双击展开、贴边吸附、记住位置、开机自启、恢复默认、退出常驻
- 贴上 / 下 / 左 / 右任意位置拖动悬浮球，球窗口固定全屏透明层 + `setMask` 输入区域，
  拖动过程不移动窗口，避免 Wayland layer-shell 的重定位延迟
- 设置持久化到 `settings.json`（QSaveFile 原子写）；右键设置面板可开关 XDG 开机自启
- 极简 C++ 宿主 `pie-menu-host`（`QQmlApplicationEngine` + 两个上下文对象），
  不再出现多余的 `QML Runtime` 窗口
- 便携构建：`./build.sh`（pkg-config / qmake6 自动探测）或 CMake
- 开源协议：AGPL-3.0-only
