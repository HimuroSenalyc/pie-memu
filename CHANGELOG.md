# Changelog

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
