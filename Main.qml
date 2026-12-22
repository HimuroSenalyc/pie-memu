// PieMenu v1.3.4 — 常驻悬浮球 + 原位绽放饼菜单（Endfield 纸白 / 墨黑 / 可换主题色）
// 结构：单个 QML 进程（宿主 pie-menu-host），三层 layer-shell 窗口
//   ballWin     : 全屏透明层，只有悬浮球本体矩形接收输入（宿主 setMask → wl_surface input_region）
//   menuWin     : 全屏透明层 + 内部 640×640 菜单面板（x/y = menuX/menuY）；打开期间整屏收指针事件（不设 mask），面板外点击/移出收起
//   settingsWin : 全屏透明层 + 内部 960×740 面板（暗色 HUD 两栏，左分类 + 右内容），仅面板矩形接收输入（setSettingsMask）；右键悬浮球打开；标题栏/侧栏可拖
// 交互：左键悬浮球 → 从球位绽放菜单；按住拖动 → 移动（可开贴边吸附）；右键悬浮球 → 设置窗口
//       设置窗口：外观（尺寸 / 不透明度 / 主题色 / 菜单缩放 / 悬停旋转）/
//                 交互（展开方式 / 动画速度 / 贴边吸附 / 记住位置 / 自动收起）/
//                 菜单项（1–12 项增删、排序、编辑 label·en·glyph·cmd）/ 系统（自启 / 位置重置 / 恢复默认 / 退出）
//       菜单内 左键执行 / 右键·Esc·点环外·鼠标移出弹层 → 收起回到悬浮球
import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

Item {
    id: root

    readonly property string appVersion: "1.3.4"

    // ---- Endfield 字体（子集 TTF：拉丁 / 数字；中文走 Noto Sans CJK SC）----
    FontLoader { id: fReg;  source: "fonts/HarmonyOS_Sans_Regular.ttf" }
    FontLoader { id: fMed;  source: "fonts/HarmonyOS_Sans_Medium.ttf" }
    FontLoader { id: fBold; source: "fonts/HarmonyOS_Sans_Bold.ttf" }

    // ---- 主题配色（换肤：A 主色 / B 辅色 / C 第三色；0 号为终末地原版）----
    readonly property var themes: [
        { id: "endfield", t: "终末地黄", en: "ENDFIELD", a: "#FFFA00", b: "#FAD41F", c: "#F08D36" },
        { id: "amber",    t: "琥珀橙",   en: "AMBER",    a: "#FFB020", b: "#F08D36", c: "#C96A1B" },
        { id: "aqua",     t: "源石青",   en: "AQUA",     a: "#3FF5D8", b: "#31C7B4", c: "#1C8F87" },
        { id: "crimson",  t: "警戒红",   en: "CRIMSON",  a: "#FF4D4D", b: "#F04B4B", c: "#B83232" },
        { id: "azure",    t: "协议蓝",   en: "AZURE",    a: "#5AB0FF", b: "#3D8BFF", c: "#2563C7" },
        { id: "violet",   t: "紫电",     en: "VIOLET",   a: "#C49BFF", b: "#A97BFF", c: "#7E55DD" }
    ]
    property int themeIdx: 0
    readonly property color cPaper:   "#FEFDFC"
    readonly property color cInk:     "#313131"
    readonly property color cYellow:  themes[themeIdx].a
    readonly property color cAccent:  themes[themeIdx].b
    readonly property color cAmber:   themes[themeIdx].c
    readonly property color cMuted:   "#9ef4f1e8"   // 纸白 62%
    readonly property color cFaint:   "#66f4f1e8"   // 纸白 40%
    readonly property color cInkSoft: "#99313131"   // 墨 60%
    readonly property color cInkFaint:"#66313131"   // 墨 40%

    // ---- 菜单项：可增删 1–12 项（着色器上限 12 个扇区）。glyph 走 Glyph.qml，cmd 走 sh -c ----
    // defaultItems 是出厂默认（恢复默认/配置缺失时的兜底），items 是当前生效值
    readonly property int maxItems: 12
    readonly property var defaultItems: [
        { label: "终端", en: "TERMINAL", glyph: "terminal", cmd: "kitty" },
        { label: "文件", en: "FILES",    glyph: "files",    cmd: "dolphin" },
        { label: "编辑", en: "EDITOR",   glyph: "edit",     cmd: "kitty nvim" },
        { label: "浏览", en: "BROWSER",  glyph: "browser",  cmd: "xdg-open https://cn.bing.com" },
        { label: "影音", en: "MEDIA",    glyph: "media",    cmd: "vlc" },
        { label: "计算", en: "CALC",     glyph: "calc",     cmd: "kcalc" },
        { label: "设置", en: "SYSTEM",   glyph: "settings", cmd: "systemsettings" },
        { label: "截屏", en: "CAPTURE",  glyph: "capture",  cmd: "spectacle" }
    ]
    property var items: [
        { label: "终端", en: "TERMINAL", glyph: "terminal", cmd: "kitty" },
        { label: "文件", en: "FILES",    glyph: "files",    cmd: "dolphin" },
        { label: "编辑", en: "EDITOR",   glyph: "edit",     cmd: "kitty nvim" },
        { label: "浏览", en: "BROWSER",  glyph: "browser",  cmd: "xdg-open https://cn.bing.com" },
        { label: "影音", en: "MEDIA",    glyph: "media",    cmd: "vlc" },
        { label: "计算", en: "CALC",     glyph: "calc",     cmd: "kcalc" },
        { label: "设置", en: "SYSTEM",   glyph: "settings", cmd: "systemsettings" },
        { label: "截屏", en: "CAPTURE",  glyph: "capture",  cmd: "spectacle" }
    ]
    // 设置窗口「菜单项」页字形循环顺序（与 Glyph.qml 的 kind 对应）
    readonly property var glyphKinds: ["terminal", "files", "edit", "browser", "media", "calc", "settings", "capture"]
    property int itemsVersion: 0

    // 点击菜单左上角品牌小牌 → 打开桌面应用启动菜单（KDE Plasma 的 Kickoff / Dashboard）
    // 走 org.kde.PlasmaShell.activateLauncherMenu；按可用工具依次尝试，找不到就静默跳过
    readonly property string launcherCmd: "qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu 2>/dev/null || qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu 2>/dev/null || busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell activateLauncherMenu 2>/dev/null || dbus-send --session --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu"
    property bool brandHover: false

    // ---- 几何（逻辑像素；2.8K@1.5x → 1920x1280 逻辑分辨率）----
    // menuScale 是「菜单半径」设置项：所有半径按同一系数缩放（0.80–1.05）
    property real menuScale: 1.0
    readonly property real innerR: 112 * menuScale
    readonly property real outerR: 240 * menuScale
    readonly property real hubR: 94 * menuScale
    readonly property real gapDeg: 2.4
    readonly property real sceneSize: 640
    readonly property real iconR: 164 * menuScale
    readonly property real labelR: 199 * menuScale
    readonly property real indexR: 131 * menuScale
    // 悬浮球几何（弹层/球都锚 Top|Left，用 margin 定位；默认贴右缘垂直居中）
    // ballDesign 是 ball.frag 里写死的绘制尺寸；ballSize 可变，靠缩放着色器适配
    readonly property real ballDesign: 108
    property real ballSize: 108
    readonly property real ballMarginRight: 12
    // ---- 设置项（由设置窗口修改，存 pie-menu/settings.json）----
    property real ballOpacity: 1.0      // 悬浮球不透明度 0.40–1.0
    property bool snapEdges: false      // 松手后吸附到最近左右屏幕边缘
    property bool doubleClickOpen: false // true=双击才展开，防误触
    property bool rememberPos: true     // 记住拖动后的位置
    property bool autostartOn: false    // 仅面板显示用，实际状态由 pie-menu.desktop 决定
    property bool snapAnim: false       // 吸附平移动画开关（Behavior enabled）
    property bool autoCloseOnLeave: true // 鼠标移出菜单弹层后自动收起
    property bool closeOnFocusLost: true // 菜单/设置窗口失去焦点后自动收起
    property bool ballSpinEnabled: true  // 悬停悬浮球时小饼图/警示带缓慢旋转
    property real animSpeed: 1.0        // 展开/收起动画速度（0.5–1.5，越小越快）
    property real lastClickTime: 0      // 双击判定
    property bool hasSavedPos: false
    property real savedBallX: 0
    property real savedBallY: 0
    // 设置窗口几何（KDE 设置式两栏布局：左 208 分类栏 + 右内容区）
    readonly property int panelW: 960
    readonly property int panelH: 740
    property int settingsX: 0
    property int settingsY: 0
    // 屏幕逻辑尺寸（ball Window 创建后由 Screen 写入）
    property int scrW: 1920
    property int scrH: 1280
    // 悬浮球 / 弹层左上角坐标（layer-shell margin left/top）
    property int ballX: 0
    property int ballY: 0
    property int menuX: 0
    property int menuY: 0
    // 展开起始时球心在 640 弹层内的坐标（菜单按球心居中，贴边时夹回屏内）
    property real anchorOffX: sceneSize / 2
    property real anchorOffY: sceneSize / 2
    // 展开时整体从球心位移到弹层中心 → 原位绽放（x/y 通用）
    readonly property real bloomShiftX: (anchorOffX - sceneSize / 2) * (1 - openT)
    readonly property real bloomShiftY: (anchorOffY - sceneSize / 2) * (1 - openT)
    readonly property real bloomScale: 0.18 + 0.82 * openT

    // ---- 三个顶级窗口（由 Component 动态创建，避免 qml 宿主对 Item 根的额外窗口）----
    property var ballWin: null
    property var menuWin: null
    property var settingsWin: null

    // 贴边吸附动画（只由 snapBall() 打开，拖动期间必须为 false 才能跟手）
    Behavior on ballX {
        enabled: root.snapAnim
        NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
    }
    Behavior on ballY {
        enabled: root.snapAnim
        NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
    }
    Timer {
        id: snapDone
        interval: 230
        onTriggered: {
            root.snapAnim = false
            root.updateBallMask()
            if (root.rememberPos) root.saveSettings()
        }
    }

    // ---- 菜单动画状态 ----
    property real openT: 0      // 0..1 展开进度
    property real sweepT: 0     // 0..1 开机扫描
    property bool closing: false
    property int hovered: -1
    property int fired: -1
    property real fireT: 0
    property bool pointerInMenu: true   // 指针是否在 640×640 菜单弹层内（leavePoll 每 40ms 更新）

    // ---- 每个扇区的独立高亮量（hover 平滑淡入淡出；上限 12 项）----
    property real h0: hovered === 0 ? 1 : 0
    property real h1: hovered === 1 ? 1 : 0
    property real h2: hovered === 2 ? 1 : 0
    property real h3: hovered === 3 ? 1 : 0
    property real h4: hovered === 4 ? 1 : 0
    property real h5: hovered === 5 ? 1 : 0
    property real h6: hovered === 6 ? 1 : 0
    property real h7: hovered === 7 ? 1 : 0
    property real h8: hovered === 8 ? 1 : 0
    property real h9: hovered === 9 ? 1 : 0
    property real h10: hovered === 10 ? 1 : 0
    property real h11: hovered === 11 ? 1 : 0
    Behavior on h0 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h1 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h2 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h3 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h4 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h5 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h6 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h7 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h8 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h9 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h10 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h11 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

    // ---- 悬浮球状态 ----
    property bool ballHovered: false
    property real ballHover: ballHovered ? 1 : 0
    Behavior on ballHover { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    property bool ballPressed: false
    property real ballPress: ballPressed ? 1 : 0
    Behavior on ballPress { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
    property real ballSpin: 0
    NumberAnimation {
        id: spinAnim
        target: root
        property: "ballSpin"
        from: 0
        to: 6.28318530718
        duration: 6000
        loops: Animation.Infinite
        running: root.ballSpinEnabled && root.ballHovered && menuWin !== null && !menuWin.visible
    }

    // ---- 时钟 ----
    QtObject {
        id: clock
        property string time: ""
        property string date: ""
        function refresh() {
            var d = new Date()
            var hh = d.getHours()
            var mm = d.getMinutes()
            time = (hh < 10 ? "0" : "") + hh + ":" + (mm < 10 ? "0" : "") + mm
            date = (d.getMonth() + 1) + "月" + d.getDate() + "日 " + ["周日", "周一", "周二", "周三", "周四", "周五", "周六"][d.getDay()]
        }
    }
    Timer { interval: 1000; repeat: true; running: true; onTriggered: clock.refresh() }

    // ---- 菜单动画 ----
    NumberAnimation {
        id: openAnim
        target: root
        property: "openT"
        duration: 260
        easing.type: Easing.OutCubic
        onFinished: if (root.closing) root.finishClose()
    }
    Timer {
        id: leaveTimer
        interval: 140
        onTriggered: {
            if (root.autoCloseOnLeave && !root.closing && root.fired < 0 && root.openT > 0.20 && !root.pointerInMenu)
                root.closeMenu()
        }
    }
    // 鼠标移出收起：Wayland layer-shell 下 QML hover 的 onExited 不可靠，菜单打开期间
    // 每 40ms 用宿主 pieCursor.pos()（合成器全局逻辑坐标；菜单窗为 (0,0) 全屏层所以与拖动同源）
    // 转成相对菜单面板左上角的局部坐标 (lx, ly)，判断是否在 0..sceneSize 面板内；
    // 出界则启动 leaveTimer（140ms 内移回则取消），不依赖 hover 事件。
    Timer {
        id: leavePoll
        interval: 40
        repeat: true
        running: root.menuWin !== null && root.menuWin.visible && !root.closing && root.fired < 0
        onTriggered: {
            if (typeof pieCursor === "undefined" || !pieCursor) return
            var p = pieCursor.pos()
            // 相对菜单面板的局部坐标（面板在屏幕上位于 menuX/menuY，尺寸 sceneSize）
            var lx = p.x - root.menuX
            var ly = p.y - root.menuY
            var inside = lx >= 0 && lx < root.sceneSize
                      && ly >= 0 && ly < root.sceneSize
            if (inside) {
                root.pointerInMenu = true
                leaveTimer.stop()
            } else {
                root.pointerInMenu = false
                if (root.autoCloseOnLeave && root.openT > 0.20 && !leaveTimer.running)
                    leaveTimer.restart()
            }
        }
    }
    NumberAnimation {
        id: sweepAnim
        target: root
        property: "sweepT"
        from: 0
        to: 1
        duration: 560 * root.animSpeed
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: fireAnim
        target: root
        property: "fireT"
        to: 1
        duration: 150 * root.animSpeed
        easing.type: Easing.OutQuad
        onFinished: root.closeMenu()
    }

    function pad2(n) { return (n < 10 ? "0" : "") + n }

    function clampBall() {
        var maxX = Math.max(0, scrW - ballSize)
        var maxY = Math.max(0, scrH - ballSize)
        ballX = Math.max(0, Math.min(maxX, Math.round(ballX)))
        ballY = Math.max(0, Math.min(maxY, Math.round(ballY)))
    }

    // 悬浮球全屏透明层只让球本体区域接收输入（Wayland 走 wl_surface input_region）
    function updateBallMask() {
        if (typeof pieCursor !== "undefined" && pieCursor && pieCursor.setBallMask)
            pieCursor.setBallMask(Math.round(ballX), Math.round(ballY), ballSize, ballSize)
    }
    // 设置窗口同为全屏透明层，输入区域只留 960×740 面板矩形，面板外点击穿透
    function updateSettingsMask() {
        if (typeof pieCursor !== "undefined" && pieCursor && pieCursor.setSettingsMask)
            pieCursor.setSettingsMask(root.settingsX, root.settingsY, root.panelW, root.panelH)
    }
    // 菜单窗口不设输入 mask：Wayland 下需整屏接收 pointer motion 才能在未按键时跟踪移出

    // ---- 设置读写（pieSettings 是宿主注入的上下文属性；回退 qml 工具时退化为默认值）----
    function settingsApi() {
        return (typeof pieSettings !== "undefined" && pieSettings != null) ? pieSettings : null
    }
    function loadSettings() {
        var api = settingsApi()
        if (!api) return
        var txt = api.load()
        if (!txt || txt.length === 0) return
        try {
            var o = JSON.parse(txt)
            if (typeof o.ballSize === "number")
                ballSize = Math.max(72, Math.min(160, Math.round(o.ballSize)))
            if (typeof o.ballOpacity === "number")
                ballOpacity = Math.max(0.4, Math.min(1, o.ballOpacity))
            if (typeof o.snapEdges === "boolean") snapEdges = o.snapEdges
            if (typeof o.doubleClickOpen === "boolean") doubleClickOpen = o.doubleClickOpen
            if (typeof o.rememberPos === "boolean") rememberPos = o.rememberPos
            if (typeof o.autoCloseOnLeave === "boolean") autoCloseOnLeave = o.autoCloseOnLeave
            if (typeof o.closeOnFocusLost === "boolean") closeOnFocusLost = o.closeOnFocusLost
            if (typeof o.ballSpinEnabled === "boolean") ballSpinEnabled = o.ballSpinEnabled
            if (typeof o.menuScale === "number")
                menuScale = Math.max(0.8, Math.min(1.05, Math.round(o.menuScale * 100) / 100))
            if (typeof o.animSpeed === "number")
                animSpeed = Math.max(0.5, Math.min(1.5, Math.round(o.animSpeed * 10) / 10))
            // 主题：按 id 匹配，未知 id 保持默认（终末地黄）
            if (typeof o.theme === "string") {
                for (var t = 0; t < themes.length; t++) {
                    if (themes[t].id === o.theme) { themeIdx = t; break }
                }
            }
            if (rememberPos && typeof o.ballX === "number" && typeof o.ballY === "number") {
                savedBallX = o.ballX
                savedBallY = o.ballY
                hasSavedPos = true
            }
            // 菜单项：1–maxItems 个按原顺序读取；缺字段/非法字形回退补齐（兼容旧版 8 项配置）
            if (Array.isArray(o.items) && o.items.length > 0) {
                var next = []
                var n = Math.min(o.items.length, maxItems)
                for (var i = 0; i < n; i++) {
                    var it = o.items[i]
                    if (!it || typeof it !== "object") continue
                    next.push({
                        label: typeof it.label === "string" ? it.label : ("项" + (next.length + 1)),
                        en: typeof it.en === "string" ? it.en : "",
                        glyph: (typeof it.glyph === "string" && glyphKinds.indexOf(it.glyph) >= 0)
                            ? it.glyph : glyphKinds[next.length % glyphKinds.length],
                        cmd: typeof it.cmd === "string" ? it.cmd : ""
                    })
                }
                if (next.length > 0) {
                    items = next
                    itemsVersion++
                }
            }
        } catch (e) {
            console.warn("pie-menu: settings.json 解析失败，使用默认设置:", e)
        }
    }
    function saveSettings() {
        var api = settingsApi()
        if (!api) return
        var savedItems = []
        for (var i = 0; i < items.length; i++) {
            var it = items[i]
            savedItems.push({ label: it.label, en: it.en, glyph: it.glyph, cmd: it.cmd })
        }
        var o = {
            ballSize: Math.round(ballSize),
            ballOpacity: Math.round(ballOpacity * 100) / 100,
            snapEdges: snapEdges,
            doubleClickOpen: doubleClickOpen,
            rememberPos: rememberPos,
            menuScale: Math.round(menuScale * 100) / 100,
            animSpeed: Math.round(animSpeed * 10) / 10,
            autoCloseOnLeave: autoCloseOnLeave,
            closeOnFocusLost: closeOnFocusLost,
            ballSpinEnabled: ballSpinEnabled,
            theme: themes[Math.max(0, Math.min(themes.length - 1, themeIdx))].id,
            items: savedItems
        }
        if (rememberPos) {
            o.ballX = Math.round(ballX)
            o.ballY = Math.round(ballY)
        }
        api.save(JSON.stringify(o))
    }
    // 菜单项深拷贝（避免 defaultItems / 旧 items 被原地改到）
    function cloneItems(src) {
        var out = []
        for (var i = 0; i < src.length; i++) {
            var it = src[i]
            out.push({ label: it.label, en: it.en, glyph: it.glyph, cmd: it.cmd })
        }
        return out
    }
    // ---- 菜单项增删 / 排序（设置窗口「菜单项」页）----
    function addItem() {
        if (items.length >= maxItems) return
        var next = cloneItems(items)
        var idx = next.length
        next.push({
            label: "新项" + (idx + 1),
            en: "ITEM " + (idx + 1),
            glyph: glyphKinds[idx % glyphKinds.length],
            cmd: ""
        })
        items = next
        itemsVersion++
        saveSettings()
    }
    function removeItem(idx) {
        if (items.length <= 1 || idx < 0 || idx >= items.length) return
        var next = cloneItems(items)
        next.splice(idx, 1)
        items = next
        itemsVersion++
        if (hovered >= items.length) hovered = -1
        if (fired >= items.length) fired = -1
        saveSettings()
    }
    function moveItem(idx, dir) {
        var j = idx + dir
        if (idx < 0 || idx >= items.length || j < 0 || j >= items.length) return
        var next = cloneItems(items)
        var tmp = next[idx]
        next[idx] = next[j]
        next[j] = tmp
        items = next
        itemsVersion++
        // 交换后让 hovered/fired 的高亮跟着同一个项走
        if (hovered === idx) hovered = j
        else if (hovered === j) hovered = idx
        if (fired === idx) fired = j
        else if (fired === j) fired = idx
        saveSettings()
    }
    function restoreDefaultItems() {
        items = cloneItems(defaultItems)
        itemsVersion++
        hovered = -1
        fired = -1
        saveSettings()
    }
    // 设置窗口「菜单项」页：改单个字段 → 重建 items（触发 QML 绑定刷新）→ 写盘
    function updateItem(idx, key, val) {
        if (idx < 0 || idx >= items.length) return
        var next = cloneItems(items)
        next[idx][key] = val
        items = next
        itemsVersion++
        saveSettings()
    }
    // 点击字形按钮：按 glyphKinds 顺序循环切换
    function cycleGlyph(idx) {
        if (idx < 0 || idx >= items.length) return
        var cur = glyphKinds.indexOf(items[idx].glyph)
        var next = glyphKinds[(cur + 1) % glyphKinds.length]
        updateItem(idx, "glyph", next)
    }
    // 当前 settings.json 实际路径（显示在「系统」页）
    function settingsPathDisplay() {
        var api = settingsApi()
        if (api && typeof api.path === "function") {
            var p = api.path()
            if (p && p.length > 0) return p
        }
        return "settings.json"
    }
    // 球体尺寸：拖动滑杆时只实时应用，松手后 commit 写盘；点预设卡片直接 set 写盘
    function applyBallSize(s) {
        s = Math.max(72, Math.min(160, Math.round(s)))
        if (Math.round(ballSize) === s) return
        var d = (ballSize - s) / 2      // 以球心为基准缩放位置
        ballX += d
        ballY += d
        ballSize = s
        clampBall()
        Qt.callLater(root.updateBallMask)
    }
    function setBallSize(s) {
        applyBallSize(s)
        saveSettings()
    }
    function commitBallSize() { saveSettings() }
    function setBallOpacity(o) {
        ballOpacity = Math.max(0.4, Math.min(1, o))
        saveSettings()
    }
    function setSnap(v) {
        snapEdges = v
        saveSettings()
    }
    function setDoubleClick(v) {
        doubleClickOpen = v
        lastClickTime = 0
        saveSettings()
    }
    function setRemember(v) {
        rememberPos = v
        saveSettings()
    }
    function setTheme(i) {
        themeIdx = Math.max(0, Math.min(themes.length - 1, i))
        saveSettings()
    }
    function setMenuScale(v) {
        menuScale = Math.max(0.8, Math.min(1.05, Math.round(v * 100) / 100))
        saveSettings()
    }
    function setAnimSpeed(v) {
        animSpeed = Math.max(0.5, Math.min(1.5, Math.round(v * 10) / 10))
        saveSettings()
    }
    function setAutoClose(v) {
        autoCloseOnLeave = v
        saveSettings()
    }
    function setFocusClose(v) {
        closeOnFocusLost = v
        saveSettings()
    }
    function setSpin(v) {
        ballSpinEnabled = v
        saveSettings()
    }
    function toggleAutostart(v) {
        var api = settingsApi()
        if (api) api.setAutostart(v)
        autostartOn = api ? api.autostartEnabled() : false
    }
    // 悬浮球回到出厂位置（屏幕右侧垂直居中）
    function resetBallDefaultPos() {
        ballX = scrW - ballMarginRight - ballSize
        ballY = (scrH - ballSize) / 2
        clampBall()
        hasSavedPos = false
        Qt.callLater(root.updateBallMask)
        saveSettings()
    }
    function resetDefaults() {
        var d = (ballSize - 108) / 2
        ballX += d
        ballY += d
        ballSize = 108
        ballOpacity = 1.0
        snapEdges = false
        doubleClickOpen = false
        rememberPos = true
        autoCloseOnLeave = true
        closeOnFocusLost = true
        ballSpinEnabled = true
        animSpeed = 1.0
        menuScale = 1.0
        themeIdx = 0
        lastClickTime = 0
        items = cloneItems(defaultItems)
        itemsVersion++
        hovered = -1
        fired = -1
        clampBall()
        Qt.callLater(root.updateBallMask)
        saveSettings()
    }
    function resetBallPos() {
        if (hasSavedPos) {
            ballX = savedBallX
            ballY = savedBallY
        } else {
            ballX = scrW - ballMarginRight - ballSize
            ballY = (scrH - ballSize) / 2
        }
        clampBall()
        Qt.callLater(root.updateBallMask)
    }

    // 松手后吸附到最近的左右屏幕边缘（保留当前高度）
    function snapBall() {
        var margin = 12
        var leftX = margin
        var rightX = scrW - margin - ballSize
        var targetX = Math.round((ballX + ballSize / 2 < scrW / 2) ? leftX : rightX)
        var targetY = Math.round(Math.max(margin, Math.min(scrH - margin - ballSize, ballY)))
        if (targetX === Math.round(ballX) && targetY === Math.round(ballY)) {
            updateBallMask()
            if (rememberPos) saveSettings()
            return
        }
        snapAnim = true
        ballX = targetX
        ballY = targetY
        snapDone.restart()
    }

    // 设置窗口（右键悬浮球打开，屏幕居中；类似 KDE 设置的左侧分类 + 右侧页面）
    function openSettings() {
        if (!settingsWin || settingsWin.visible) return
        if (menuWin && menuWin.visible) return
        var api = settingsApi()
        autostartOn = api ? api.autostartEnabled() : false
        settingsX = Math.round(Math.max(0, (scrW - panelW) / 2))
        settingsY = Math.round(Math.max(0, (scrH - panelH) / 2))
        settingsWin.everActive = false
        settingsWin.page = 0
        root.updateSettingsMask()
        settingsWin.visible = true
        settingsWin.requestActivate()
        settingsWin.forceBaseFocus()
    }
    function closeSettings() {
        if (!settingsWin || !settingsWin.visible) return
        settingsWin.visible = false
    }

    function openMenu() {
        if (!menuWin || !ballWin || menuWin.visible) return
        if (settingsWin && settingsWin.visible) closeSettings()
        closing = false
        hovered = -1
        fired = -1
        fireT = 0
        openT = 0
        sweepT = 0
        ballHovered = false
        ballPressed = false
        // 菜单以球心为中心展开；贴边时夹回屏内，anchorOff 记录球心在弹层内的实际位置
        var bx = ballX + ballSize / 2
        var by = ballY + ballSize / 2
        menuX = Math.round(Math.max(0, Math.min(scrW - sceneSize, bx - sceneSize / 2)))
        menuY = Math.round(Math.max(0, Math.min(scrH - sceneSize, by - sceneSize / 2)))
        anchorOffX = bx - menuX
        anchorOffY = by - menuY
        // 先显示菜单，再隐藏球（避免“最后一个窗口关闭”触发退出）
        pointerInMenu = true
        leaveTimer.stop()
        menuWin.everActive = false
        menuWin.visible = true
        menuWin.requestActivate()
        menuWin.forceBaseFocus()
        ballWin.visible = false
        openAnim.easing.type = Easing.OutCubic
        openAnim.duration = 260 * root.animSpeed
        openAnim.to = 1
        openAnim.restart()
        sweepAnim.restart()
    }

    function closeMenu() {
        if (closing) return
        closing = true
        leaveTimer.stop()
        hovered = -1
        openAnim.easing.type = Easing.InCubic
        openAnim.duration = 170 * root.animSpeed
        openAnim.to = 0
        openAnim.restart()
    }

    function finishClose() {
        closing = false
        leaveTimer.stop()
        openT = 0
        sweepT = 0
        hovered = -1
        fired = -1
        fireT = 0
        // 先恢复球，再隐藏菜单（避免瞬间无可见窗口）
        ballWin.visible = true
        menuWin.visible = false
        Qt.callLater(root.updateBallMask)
    }

    // 坐标 → 扇区索引（0 在 12 点方向，顺时针；坐标相对菜单窗口）
    function cellAt(mx, my) {
        if (!menuWin) return -1
        var cx = menuWin.width / 2
        var cy = menuWin.height / 2
        var dx = mx - cx
        var dy = my - cy
        var d = Math.sqrt(dx * dx + dy * dy)
        if (d < innerR || d > outerR) return -1
        var a = (Math.atan2(dy, dx) * 180 / Math.PI + 90 + 360) % 360
        return Math.floor(a / (360 / items.length)) % items.length
    }

    // 点击品牌小牌：收起饼菜单，经 PIE_EXEC 管道打开应用启动菜单
    function openLauncher() {
        if (closing || fired >= 0) return
        console.log("PIE_EXEC:" + launcherCmd)
        closeMenu()
    }

    function activate(idx) {
        if (idx < 0 || idx >= items.length || closing || fired >= 0) return
        var cmd = items[idx].cmd
        if (cmd && cmd.length > 0) console.log("PIE_EXEC:" + cmd)
        fired = idx
        hovered = idx
        fireT = 0
        fireAnim.restart()
    }

    Component.onCompleted: {
        root.loadSettings()
        ballWin = ballComp.createObject(null)
        menuWin = menuComp.createObject(null)
        settingsWin = settingsComp.createObject(null)
        clock.refresh()
    }

    // ================================================================
    // 悬浮球窗口
    // ================================================================
    Component {
        id: ballComp
    Window {
        id: ballRoot
        // 全屏固定透明层：拖动时窗口完全不移动（避免 layer-shell margin 的 configure
        // 延迟），只让球在窗口内跟指针平移；输入区域用 setBallMask 限定在球上。
        width: root.scrW
        height: root.scrH
        visible: true
        color: "transparent"
        flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
        title: "PieMenu Ball"

        // 固定贴屏幕左上角铺满，不随拖动改 margin
        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft
        LayerShell.Window.margins: ({ left: 0, top: 0, right: 0, bottom: 0 })
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.exclusionZone: 0
        LayerShell.Window.scope: "pie-menu-ball"
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
        LayerShell.Window.activateOnShow: false
        LayerShell.Window.wantsToBeOnActiveScreen: true

        Component.onCompleted: {
            if (Screen.width > 0 && Screen.height > 0) {
                root.scrW = Screen.width
                root.scrH = Screen.height
            }
            root.resetBallPos()
        }
        Item {
            id: ballVisual
            x: root.ballX
            y: root.ballY
            width: root.ballSize
            height: root.ballSize
            opacity: root.ballOpacity
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            scale: root.ballPressed ? 0.93 : (1.0 + 0.055 * root.ballHover)
            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

            // ball.frag 按 108×108 写死半径；球尺寸可调时保持 108 绘制再整体缩放
            ShaderEffect {
                anchors.centerIn: parent
                width: root.ballDesign
                height: root.ballDesign
                transformOrigin: Item.Center
                scale: root.ballSize / root.ballDesign
                fragmentShader: "ball.frag.qsb"
                property vector2d uSize: Qt.vector2d(root.ballDesign, root.ballDesign)
                property real uHover: root.ballHover
                property real uPress: root.ballPress
                property real uSpin: root.ballSpin
                property vector3d uCA: Qt.vector3d(root.cYellow.r, root.cYellow.g, root.cYellow.b)
                property vector3d uCB: Qt.vector3d(root.cAccent.r, root.cAccent.g, root.cAccent.b)
            }
        }

        // 拖动：窗口固定全屏，球在窗口内跟指针；指针坐标走宿主暴露的
        // pieCursor.pos()（合成器真实指针位置）。鼠标只在球区域内命中（输入区域掩码），
        // 拖动时靠按键抓取持续收事件，松开后再把掩码挪到新位置。
        MouseArea {
            id: ballMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            preventStealing: true
            cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

            // 拖动状态：位移超过阈值才算拖动，否则松开时按“点击展开菜单”处理
            property bool dragging: false
            property bool moved: false
            property point pressGlobal: Qt.point(0, 0)
            property int pressBallX: 0
            property int pressBallY: 0

            onEntered: root.ballHovered = true
            onExited: {
                root.ballHovered = false
                if (!dragging) root.ballPressed = false
            }
            onPressed: function (mouse) {
                if (mouse.button === Qt.LeftButton) {
                    snapDone.stop()
                    root.snapAnim = false
                    if (root.settingsWin && root.settingsWin.visible) root.closeSettings()
                    root.ballPressed = true
                    dragging = true
                    moved = false
                    pressGlobal = pieCursor.pos()
                    pressBallX = root.ballX
                    pressBallY = root.ballY
                }
            }
            onPositionChanged: function (mouse) {
                if (!dragging || (mouse.buttons & Qt.LeftButton) === 0) return
                var g = pieCursor.pos()
                var dx = g.x - pressGlobal.x
                var dy = g.y - pressGlobal.y
                if (!moved && Math.abs(dx) + Math.abs(dy) < 5) return
                moved = true
                root.ballX = pressBallX + dx
                root.ballY = pressBallY + dy
                root.clampBall()
            }
            onReleased: function (mouse) {
                root.ballPressed = false
                if (mouse.button === Qt.LeftButton && dragging) {
                    dragging = false
                    if (!moved) {
                        // 单击直接展开 / 双击才展开（防误触，380ms 窗口）
                        if (root.doubleClickOpen) {
                            var now = Date.now()
                            if (now - root.lastClickTime < 380) {
                                root.lastClickTime = 0
                                root.openMenu()
                            } else {
                                root.lastClickTime = now
                            }
                        } else {
                            root.openMenu()
                        }
                    } else {
                        root.lastClickTime = 0
                        if (root.snapEdges) {
                            root.snapBall()
                        } else {
                            root.updateBallMask()
                            if (root.rememberPos) root.saveSettings()
                        }
                    }
                    moved = false
                }
            }
            onCanceled: {
                root.ballPressed = false
                dragging = false
                moved = false
                root.snapAnim = false
                snapDone.stop()
                root.updateBallMask()
            }
            // 右键悬浮球 → 打开设置窗口（以前右键直接退出；退出按钮移到设置窗口里）
            onClicked: function (mouse) {
                if (mouse.button === Qt.RightButton) root.openSettings()
            }
        }
    }
    }

    // ================================================================
    // 菜单窗口：全屏透明固定层 + 内部 640×640 菜单面板（menuX/menuY），仅展开时可见
    // 打开期间整屏接收指针事件（不设 mask）以便跟踪移出；面板外点击/移出即收起
    // ================================================================
    Component {
        id: menuComp
    Window {
        id: menuRoot
        // 全屏透明固定层（与悬浮球/设置窗同源）：窗口固定 (0,0) 铺满屏幕，不改 layer-shell margin。
        // 640×640 菜单面板是窗口内的 base Item（x/y = menuX/menuY）。
        // 注意：菜单层不设输入 mask，整屏接收指针事件——若 mask 裁到面板矩形，指针移出后
        // wl_pointer 焦点转给下层窗口，本应用收不到 motion，QCursor::pos() 冻结在面板内，
        // leavePoll 永远判 inside（v1.3.3 真机“不自动收起”的原因）。面板外点击由 backdrop 收起。
        width: root.scrW
        height: root.scrH
        visible: false
        color: "transparent"
        flags: Qt.FramelessWindowHint
        title: "PieMenu"

        // 焦点转移（点了别的窗口/桌面）→ 收起回悬浮球；避免开菜单瞬间 active 抖动误关
        property bool everActive: false
        onActiveChanged: {
            if (active) { everActive = true; return }
            if (everActive && visible && !root.closing && root.openT > 0.25) {
                everActive = false
                if (root.closeOnFocusLost) root.closeMenu()
            }
        }

        // 固定贴 (0,0) 铺满屏幕；菜单面板位置由内部 base Item 的 menuX/menuY 决定
        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft
        LayerShell.Window.margins: ({ left: 0, top: 0, right: 0, bottom: 0 })
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.exclusionZone: 0
        LayerShell.Window.scope: "pie-menu"
        // 弹出层用 OnDemand：拿到焦点时可 Esc/1-8/Enter，但不会在全屏范围抢键盘
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
        LayerShell.Window.activateOnShow: true
        LayerShell.Window.wantsToBeOnActiveScreen: true

        function forceBaseFocus() { base.forceActiveFocus() }

        // 面板外点击（屏幕其余区域）→ 同“点击环外”收起菜单。
        // 菜单层不设 mask 会整屏接收输入，所以必须显式接住面板外的点击。
        MouseArea {
            id: backdrop
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: {
                if (!root.closing && root.fired < 0) root.closeMenu()
            }
        }

        Item {
            id: base
            // 菜单面板：全屏层内的 640×640 场景，局部坐标 (0,0)-(sceneSize,sceneSize)
            x: root.menuX
            y: root.menuY
            width: root.sceneSize
            height: root.sceneSize
            focus: true

            Keys.onPressed: function (event) {
                if (root.fired >= 0) { event.accepted = true; return }
                if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                    const i = event.key - Qt.Key_1
                    if (i < root.items.length) { root.activate(i); event.accepted = true }
                } else if (event.key === Qt.Key_0) {
                    if (10 <= root.items.length) { root.activate(9); event.accepted = true }
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (root.hovered >= 0) { root.activate(root.hovered); event.accepted = true }
                } else if (event.key === Qt.Key_Escape) {
                    root.closeMenu(); event.accepted = true
                }
            }

            // 1. 圆环（GPU 着色器）——从悬浮球位置缩放/平移到弹层中心
            //    不再有全屏暗幕；只画 640×640 弹层内的环
            ShaderEffect {
                id: ring
                width: root.sceneSize
                height: root.sceneSize
                x: root.bloomShiftX
                y: root.bloomShiftY
                transformOrigin: Item.Center
                scale: root.bloomScale
                fragmentShader: "ring.frag.qsb"
                property vector2d uSize: Qt.vector2d(root.sceneSize, root.sceneSize)
                property real uCount: root.items.length
                property real uOpen: root.openT
                property real uSweep: root.sweepT
                property real uHoverIdx: root.hovered
                property real uFired: root.fired
                property real uFire: root.fireT
                property vector4d uHlA: Qt.vector4d(root.h0, root.h1, root.h2, root.h3)
                property vector4d uHlB: Qt.vector4d(root.h4, root.h5, root.h6, root.h7)
                property real uInner: root.innerR
                property real uOuter: root.outerR
                property real uGap: root.gapDeg * Math.PI / 180
                property real uHub: root.hubR
                property vector4d uHlC: Qt.vector4d(root.h8, root.h9, root.h10, root.h11)
                property vector3d uCA: Qt.vector3d(root.cYellow.r, root.cYellow.g, root.cYellow.b)
                property vector3d uCB: Qt.vector3d(root.cAccent.r, root.cAccent.g, root.cAccent.b)
                property vector3d uCC: Qt.vector3d(root.cAmber.r, root.cAmber.g, root.cAmber.b)
            }

            // 2. 扇区内容：墨色字形 / 序号 / 中文标签 + 黄色下划条
            Item {
                id: itemLayer
                x: root.sceneSize / 2 + root.bloomShiftX
                y: root.sceneSize / 2 + root.bloomShiftY
                width: 0
                height: 0
                transformOrigin: Item.Center
                scale: root.bloomScale
                opacity: Math.max(0, Math.min(1, (root.openT - 0.30) / 0.42))

                Repeater {
                    model: root.items
                    Item {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property real mid: -Math.PI / 2 + (index + 0.5) * (2 * Math.PI / root.items.length)
                        readonly property bool on: root.hovered === index
                        readonly property bool firing: root.fired === index

                        Glyph {
                            x: Math.cos(cell.mid) * root.iconR - width / 2
                            y: Math.sin(cell.mid) * root.iconR - height / 2
                            width: 42
                            height: 42
                            kind: cell.modelData.glyph
                            ink: root.cInk
                            opacity: cell.on || cell.firing ? 1.0 : 0.86
                            scale: cell.on ? 1.12 : 1.0
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 110 } }
                        }

                        // 序号 chip（悬停黄底墨字 / 执行墨底黄字）
                        Rectangle {
                            x: Math.cos(cell.mid) * root.indexR - width / 2
                            y: Math.sin(cell.mid) * root.indexR - height / 2
                            width: 24
                            height: 14
                            radius: 2
                            color: cell.firing ? root.cInk : cell.on ? root.cYellow : "transparent"
                            border.width: (cell.on || cell.firing) ? 0 : 1
                            border.color: root.cInkFaint
                            Behavior on color { ColorAnimation { duration: 100 } }

                            Text {
                                anchors.centerIn: parent
                                text: root.pad2(cell.index + 1)
                                color: cell.firing ? root.cYellow : cell.on ? "#111111" : root.cInkFaint
                                font.family: fBold.name
                                font.pixelSize: 10
                                font.letterSpacing: 1.0
                            }
                        }

                        // 中文标签 + 选中黄条（Endfield 标签页下划条）
                        Item {
                            x: Math.cos(cell.mid) * root.labelR - width / 2
                            y: Math.sin(cell.mid) * root.labelR - height / 2
                            width: lbl.implicitWidth
                            height: lbl.implicitHeight + 6

                            Text {
                                id: lbl
                                x: 0
                                y: 0
                                text: cell.modelData.label
                                color: cell.firing ? "#111111" : "#2b2b2b"
                                font.family: "Noto Sans CJK SC"
                                font.pixelSize: 14
                                font.bold: cell.on || cell.firing
                                opacity: cell.on || cell.firing ? 1.0 : 0.80
                                Behavior on opacity { NumberAnimation { duration: 110 } }
                            }
                            Rectangle {
                                x: (parent.width - width) / 2
                                y: lbl.height + 2
                                width: 24
                                height: 3
                                color: cell.firing ? root.cInk : root.cYellow
                                opacity: cell.on || cell.firing ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 110 } }
                            }
                        }
                    }
                }
            }

            // 3. 中枢内容：时钟 / 悬停项 / 执行确认（全部墨色字，落在纸白盘面上）
            Item {
                id: hub
                x: (root.sceneSize - width) / 2 + root.bloomShiftX
                y: (root.sceneSize - height) / 2 + root.bloomShiftY
                width: 160
                height: 140
                transformOrigin: Item.Center
                scale: root.bloomScale
                opacity: Math.max(0, Math.min(1, (root.openT - 0.28) / 0.42))

                // 空闲：本地时钟
                Column {
                    anchors.centerIn: parent
                    spacing: 1
                    opacity: root.hovered < 0 && root.fired < 0 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 100 } }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 5
                        Rectangle {
                            width: 6; height: 6
                            color: root.cYellow
                            border.width: 1
                            border.color: root.cInk
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "LOCAL TIME"
                            color: root.cInkSoft
                            font.family: fMed.name
                            font.pixelSize: 9
                            font.letterSpacing: 1.8
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.time
                        color: "#1c1c1c"
                        font.family: fBold.name
                        font.pixelSize: 34
                        font.letterSpacing: 0.5
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.date
                        color: root.cInkSoft
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 10
                        font.letterSpacing: 0.4
                    }
                }

                // 悬停：模块信息
                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    opacity: root.hovered >= 0 && root.fired < 0 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 100 } }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.hovered >= 0 ? "MODULE " + root.pad2(root.hovered + 1) + " / " + root.pad2(root.items.length) : ""
                        color: root.cInkSoft
                        font.family: fMed.name
                        font.pixelSize: 9
                        font.letterSpacing: 1.6
                    }
                    Glyph {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 34
                        height: 34
                        kind: root.hovered >= 0 ? root.items[root.hovered].glyph : ""
                        ink: root.cInk
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.hovered >= 0 ? root.items[root.hovered].label : ""
                        color: "#111111"
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 17
                        font.bold: true
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.hovered >= 0 ? root.items[root.hovered].en : ""
                        color: root.cInkFaint
                        font.family: fMed.name
                        font.pixelSize: 9
                        font.letterSpacing: 1.8
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 26; height: 3
                        color: root.cYellow
                        border.width: 0
                    }
                }

                // 执行确认（盘面在 shader 里泛黄，文字墨色）
                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    opacity: root.fired >= 0 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 80 } }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "EXECUTING"
                        color: root.cInk
                        font.family: fBold.name
                        font.pixelSize: 9
                        font.letterSpacing: 2.0
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.fired >= 0 ? root.items[root.fired].label : ""
                        color: "#111111"
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 19
                        font.bold: true
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.fired >= 0 ? root.items[root.fired].en : ""
                        color: root.cInkSoft
                        font.family: fMed.name
                        font.pixelSize: 9
                        font.letterSpacing: 2.0
                    }
                }
            }

            // 5. 紧凑品牌标签（640 弹层四角空间小，只留一枚纸白小牌）
            //    点击 → 打开应用启动菜单（命中判定在 menuMouse 里，避免盖住并触发 hover 退出）
            Rectangle {
                id: brandRect
                x: 10
                y: 10
                width: 122
                height: 30
                radius: 2
                color: "#f2fefdfc"
                border.width: root.brandHover ? 1.5 : 1
                border.color: root.brandHover ? root.cAccent : "#55313131"
                opacity: Math.max(0, Math.min(1, (root.openT - 0.55) / 0.35))
                Behavior on border.width { NumberAnimation { duration: 90 } }
                Behavior on border.color { ColorAnimation { duration: 90 } }

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Image {
                        width: 24
                        height: 21
                        source: "assets/endfield_industries.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Column {
                        spacing: 0
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: "PIE MENU"
                            color: "#313131"
                            font.family: fBold.name
                            font.pixelSize: 10
                            font.letterSpacing: 1.6
                        }
                        Text {
                            text: "REV 06  //  SECTOR"
                            color: root.cInkSoft
                            font.family: fMed.name
                            font.pixelSize: 6
                            font.letterSpacing: 0.7
                        }
                    }
                }
            }

            // 6. 鼠标交互（仅 640×640 弹层内；指针移出即像浮窗一样自动收起）
            MouseArea {
                id: menuMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: root.brandHover ? Qt.PointingHandCursor : Qt.ArrowCursor

                // 始终跟踪指针位置，保证 containsMouse 准确
                // 鼠标移出收起改由 leavePoll（pieCursor.pos() 轮询）负责，
                // onExited/onEntered 在 Wayland layer-shell 下不可靠，这里只复位品牌悬停
                onExited: root.brandHover = false

                onPositionChanged: function (mouse) {
                    if (root.openT < 0.5 || root.fired >= 0 || root.closing) return
                    var inBrand = mouse.x >= brandRect.x && mouse.x <= brandRect.x + brandRect.width
                               && mouse.y >= brandRect.y && mouse.y <= brandRect.y + brandRect.height
                    root.brandHover = inBrand
                    var idx = inBrand ? -1 : root.cellAt(mouse.x, mouse.y)
                    if (idx !== root.hovered) root.hovered = idx
                }

                onClicked: function (mouse) {
                    if (root.openT < 0.9 || root.fired >= 0 || root.closing) return
                    if (mouse.button === Qt.RightButton) { root.closeMenu(); return }
                    // 左上角品牌小牌 → 打开应用启动菜单
                    if (mouse.x >= brandRect.x && mouse.x <= brandRect.x + brandRect.width
                        && mouse.y >= brandRect.y && mouse.y <= brandRect.y + brandRect.height) {
                        root.openLauncher()
                        return
                    }
                    var dx = mouse.x - root.sceneSize / 2
                    var dy = mouse.y - root.sceneSize / 2
                    var d = Math.sqrt(dx * dx + dy * dy)
                    if (d < root.innerR || d > root.outerR) { root.closeMenu(); return }
                    root.activate(root.cellAt(mouse.x, mouse.y))
                }
            }
        }
    }
    }

    // ================================================================
    // 设置窗口（右键悬浮球打开；960×740 overlay，屏幕居中）
    // 两栏结构：左侧深墨分类栏 + 右侧墨黑页面（每页可滚动），终末地 HUD 风
    // 暗色底 + 纸白字 + 亮黄强调；按住标题栏或左侧品牌区可拖动窗口
    // 所有改动即时生效并写入 settings.json（外观 / 交互 / 菜单项 / 系统）
    // ================================================================
    Component {
        id: settingsComp
    Window {
        id: setRoot
        // 全屏透明固定层（同悬浮球思路）：拖动只在层内移面板，不改 layer-shell margins
        width: root.scrW
        height: root.scrH
        visible: false
        color: "transparent"
        flags: Qt.FramelessWindowHint
        title: "PieMenu Settings"

        // 当前页：0 外观 / 1 交互 / 2 菜单项 / 3 系统
        property int page: 0
        // 设置窗局部配色（暗色 HUD：墨黑底 + 纸白字 + 亮黄强调，不再大片纸白刺眼）
        readonly property color cSide: "#121212"      // 左侧分类栏底
        readonly property color cBg: "#1b1b1b"        // 右侧内容区底
        readonly property color cCard: "#252525"      // 卡片 / 色板 / 预览底
        readonly property color cLine: "#3a3a3a"      // 分隔线
        readonly property color cField: "#262626"     // 输入框 / 按钮底
        readonly property color cHover: "#38361f"     // 悬停底（暗黄）
        readonly property color cBorder: "#4c4c4c"    // 控件描边
        readonly property color cText: "#f2efe6"      // 主文字（纸白）
        readonly property color cTextSoft: "#b5b1a6"  // 次文字
        readonly property color cTextFaint: "#7f7c74" // 弱文字 / 标签
        readonly property int sideW: 208
        readonly property int contentW: root.panelW - sideW     // 752
        readonly property int pad: 28
        readonly property int innerW: contentW - pad * 2        // 696
        // 页面区：y 98 起，底部留 46 给页脚
        readonly property int pageY: 98
        readonly property int pageH: root.panelH - 146

        // 点了别的窗口/桌面 → 自动收起（可在「交互」页关闭）
        property bool everActive: false
        onActiveChanged: {
            if (active) { everActive = true; return }
            if (everActive && visible) {
                everActive = false
                if (root.closeOnFocusLost) root.closeSettings()
            }
        }

        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft
        LayerShell.Window.margins: ({ left: 0, top: 0, right: 0, bottom: 0 })
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.exclusionZone: 0
        LayerShell.Window.scope: "pie-menu-settings"
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
        LayerShell.Window.activateOnShow: true
        LayerShell.Window.wantsToBeOnActiveScreen: true

        function forceBaseFocus() { setBase.forceActiveFocus() }

        // 自绘拖动：layer-shell 窗口不是 xdg-toplevel，KWin 不会接 Meta+拖动。
        // v1.3.0 之前拖动改 margins → 每帧都触发合成器重配，卡且慢；
        // 现在窗口固定全屏透明，拖动只改内部面板 x/y（本地重绘，同悬浮球），
        // 同时更新输入区域掩码让面板外点击穿透。
        // 指针坐标每 16ms 取一次宿主 pieCursor.pos()（合成器全局坐标），
        // 不依赖窗口被移动后的局部鼠标事件，避免反馈抖动或中途卡住。
        property bool dragging: false
        property real dragGX: 0
        property real dragGY: 0
        property int dragX0: 0
        property int dragY0: 0

        function dragBegin() {
            if (typeof pieCursor === "undefined" || !pieCursor) return
            var p = pieCursor.pos()
            dragGX = p.x
            dragGY = p.y
            dragX0 = root.settingsX
            dragY0 = root.settingsY
            dragging = true
        }
        function dragStep() {
            if (!dragging) return
            var p = pieCursor.pos()
            var maxX = Math.max(0, root.scrW - root.panelW)
            var maxY = Math.max(0, root.scrH - root.panelH)
            root.settingsX = Math.round(Math.max(0, Math.min(maxX, dragX0 + p.x - dragGX)))
            root.settingsY = Math.round(Math.max(0, Math.min(maxY, dragY0 + p.y - dragGY)))
            root.updateSettingsMask()
        }
        function dragEnd() { dragging = false }

        Item {
            id: setBase
            x: root.settingsX
            y: root.settingsY
            width: root.panelW
            height: root.panelH
            focus: true

            Keys.onPressed: function (event) {
                if (event.key === Qt.Key_Escape) {
                    root.closeSettings()
                    event.accepted = true
                }
            }

            // ---- 窗口底：墨黑 + 暗色描边 ----
            Rectangle {
                anchors.fill: parent
                color: setRoot.cBg
                border.width: 1
                border.color: setRoot.cBorder
            }

            // ---- 左侧分类栏（深墨底） ----
            Rectangle {
                x: 0; y: 0
                width: setRoot.sideW
                height: root.panelH
                color: setRoot.cSide
            }
            // 栏间墨线
            Rectangle { x: setRoot.sideW; y: 0; width: 1; height: root.panelH; color: setRoot.cBorder }
            // 内容区顶部主题色细条
            Rectangle { x: setRoot.sideW + 1; y: 0; width: setRoot.contentW - 1; height: 4; color: root.cYellow }

            // 侧栏品牌区（Logo 放在纸白底牌上，深色底也能看清）
            Item {
                x: 0; y: 0; width: setRoot.sideW; height: 108

                Rectangle {
                    x: 20; y: 20; width: 50; height: 42
                    color: root.cPaper
                    border.width: 1; border.color: "#0f0f0f"
                    Image {
                        anchors.centerIn: parent
                        width: 38; height: 32
                        source: "assets/endfield_industries.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                }
                Rectangle { x: 77; y: 20; width: 6; height: 6; color: root.cYellow }
                Text {
                    x: 20; y: 70
                    text: "PIE MENU"
                    color: "#f4f1e8"
                    font.family: fBold.name
                    font.pixelSize: 15
                    font.letterSpacing: 2.0
                }
                Text {
                    x: 21; y: 90
                    text: "CONFIG TERMINAL  //  v" + root.appVersion
                    color: root.cYellow
                    font.family: fMed.name
                    font.pixelSize: 7
                    font.letterSpacing: 1.0
                }
                Rectangle { x: 20; y: 104; width: setRoot.sideW - 40; height: 1; color: "#2c2c2c" }
            }

            // 分类标题
            Text {
                x: 20; y: 118
                text: "配置分类  //  CATEGORIES"
                color: "#8a8a8a"
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 8
                font.letterSpacing: 1.0
            }

            // 分类列表（类似 KDE 设置的侧边栏）
            Column {
                x: 12; y: 140
                width: setRoot.sideW - 24
                spacing: 4

                Repeater {
                    model: [
                        { num: "01", t: "外观", en: "APPEARANCE" },
                        { num: "02", t: "交互", en: "INTERACTION" },
                        { num: "03", t: "菜单项", en: "MENU ITEMS" },
                        { num: "04", t: "系统", en: "SYSTEM" }
                    ]
                    Rectangle {
                        id: navItem
                        required property var modelData
                        required property int index
                        readonly property bool sel: setRoot.page === index
                        width: setRoot.sideW - 24
                        height: 54
                        radius: 0
                        color: sel ? root.cYellow : (navMouse.containsMouse ? "#222222" : "transparent")
                        Behavior on color { ColorAnimation { duration: 90 } }

                        // 左侧竖条
                        Rectangle {
                            x: 0; y: 0
                            width: 4; height: parent.height
                            color: navItem.sel ? "#0f0f0f" : (navMouse.containsMouse ? root.cYellow : "#3a3a3a")
                        }
                        Text {
                            x: 16; y: 20
                            text: navItem.modelData.num
                            color: navItem.sel ? "#333333" : root.cYellow
                            font.family: fMed.name
                            font.pixelSize: 10
                            font.letterSpacing: 1.0
                        }
                        Text {
                            x: 42; y: 8
                            text: navItem.modelData.t
                            color: navItem.sel ? "#141414" : "#f4f1e8"
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 15
                            font.bold: navItem.sel
                        }
                        Text {
                            x: 42; y: 32
                            text: navItem.modelData.en
                            color: navItem.sel ? "#5a5433" : "#8a8a8a"
                            font.family: fMed.name
                            font.pixelSize: 7
                            font.letterSpacing: 1.4
                        }
                        MouseArea {
                            id: navMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            // 先提交正在编辑的文本框，再切页
                            onPressed: setBase.forceActiveFocus()
                            onClicked: setRoot.page = navItem.index
                        }
                    }
                }
            }

            // 侧栏底部：版本 / 关闭提示 / 条码装饰
            Item {
                x: 0; y: root.panelH - 96; width: setRoot.sideW; height: 96

                Rectangle { x: 20; y: 0; width: setRoot.sideW - 40; height: 1; color: "#2c2c2c" }
                Text {
                    x: 20; y: 14
                    text: "REV 08  //  WAYLAND LAYER"
                    color: "#a8a8a8"
                    font.family: fMed.name
                    font.pixelSize: 8
                    font.letterSpacing: 1.0
                }
                Text {
                    x: 20; y: 30
                    text: "按住标题栏 / 侧栏可拖动窗口"
                    color: "#a8a8a8"
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 9
                }
                Text {
                    x: 20; y: 44
                    text: "Esc 关闭 · 失焦自动收起"
                    color: "#8a8a8a"
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 9
                }
                Row {
                    x: 20; y: 60; spacing: 2
                    Repeater {
                        model: [3, 1, 2, 5, 1, 1, 4, 2, 1, 6, 2, 1, 3, 4, 1, 2]
                        Rectangle {
                            required property var modelData
                            width: modelData
                            height: 12
                            color: "#3a3a3a"
                        }
                    }
                }
                Rectangle { x: setRoot.sideW - 44; y: 59; width: 14; height: 14; color: root.cYellow }
            }

            // ---- 右侧内容区 ----
            Item {
                x: setRoot.sideW + 1; y: 0
                width: setRoot.contentW - 1
                height: root.panelH

                // 页标题（无中文子集字体的 HarmonyOS 只用于英文）
                Text {
                    x: setRoot.pad; y: 18
                    text: ["外观", "交互", "菜单项", "系统"][setRoot.page]
                    color: setRoot.cText
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 24
                    font.bold: true
                }
                Text {
                    x: setRoot.pad + 2; y: 54
                    text: [
                        "APPEARANCE  //  尺寸 · 主题 · 半径 · 预览",
                        "INTERACTION  //  触发、动画与收起行为",
                        "MENU ITEMS  //  1–12 项增删排序与编辑",
                        "SYSTEM  //  启动、配置与版本"
                    ][setRoot.page]
                    color: setRoot.cTextSoft
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 9
                    font.letterSpacing: 0.8
                }

                // 页码 01 / 04
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: setRoot.pad + 46
                    y: 24
                    text: "0" + (setRoot.page + 1) + " / 04"
                    color: setRoot.cTextSoft
                    font.family: fBold.name
                    font.pixelSize: 11
                    font.letterSpacing: 1.4
                }

                // 关闭按钮（两条矩形画叉，避免 HarmonyOS 子集缺 ×）
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: setRoot.pad
                    y: 20
                    width: 30; height: 30
                    color: closeMouse.containsMouse ? root.cYellow : "transparent"
                    border.width: 1
                    border.color: setRoot.cBorder
                    Rectangle { anchors.centerIn: parent; width: 13; height: 1.5; color: closeMouse.containsMouse ? "#111111" : setRoot.cText; rotation: 45 }
                    Rectangle { anchors.centerIn: parent; width: 13; height: 1.5; color: closeMouse.containsMouse ? "#111111" : setRoot.cText; rotation: -45 }
                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // 先让文本框失焦提交，再关窗
                        onPressed: setBase.forceActiveFocus()
                        onClicked: root.closeSettings()
                    }
                }

                // 标题下分隔线
                Rectangle { x: setRoot.pad; y: 80; width: setRoot.innerW; height: 1; color: setRoot.cLine }

                // =====================================================
                // 页面 0：外观（尺寸滑杆 / 不透明度 / 主题色 / 菜单半径 / 悬停旋转 / 预览）
                // =====================================================
                Item {
                    x: setRoot.pad; y: setRoot.pageY
                    width: setRoot.innerW
                    height: setRoot.pageH
                    visible: setRoot.page === 0

                    Flickable {
                        id: flick0
                        anchors.fill: parent
                        clip: true
                        contentWidth: width
                        contentHeight: col0.implicitHeight + 8
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: col0
                            width: flick0.width - 8
                            spacing: 10

                            // ---- 球体大小（滑杆 72–160 + 三档预设）----
                            Item {
                                width: parent.width; height: 90

                                Item {
                                    width: parent.width; height: 22
                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 8
                                        Rectangle { width: 7; height: 7; color: root.cYellow; border.width: 1; border.color: "#111111"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "球体大小"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 13; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "BALL SIZE"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.6; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: Math.round(root.ballSize) + " px"; color: setRoot.cText; font.family: fBold.name; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Row {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6
                                        Repeater {
                                            model: [ { t: "小", v: 84 }, { t: "标准", v: 108 }, { t: "大", v: 132 } ]
                                            Rectangle {
                                                id: sizeChip
                                                required property var modelData
                                                readonly property bool sel: Math.round(root.ballSize) === modelData.v
                                                width: 56; height: 22
                                                color: sel ? root.cYellow : (sizeChipMouse.containsMouse ? setRoot.cHover : "transparent")
                                                border.width: 1
                                                border.color: sel ? "#111111" : setRoot.cBorder
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: sizeChip.modelData.t + " " + sizeChip.modelData.v
                                                    color: sizeChip.sel ? "#111111" : setRoot.cText
                                                    font.family: "Noto Sans CJK SC"
                                                    font.pixelSize: 10
                                                    font.bold: sizeChip.sel
                                                }
                                                MouseArea {
                                                    id: sizeChipMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onPressed: setBase.forceActiveFocus()
                                                    onClicked: root.setBallSize(sizeChip.modelData.v)
                                                }
                                            }
                                        }
                                    }
                                }

                                Item {
                                    id: sizeSlider
                                    y: 30
                                    width: parent.width
                                    height: 52
                                    property real minV: 72
                                    property real maxV: 160
                                    property real ratio: Math.max(0, Math.min(1, (root.ballSize - minV) / (maxV - minV)))

                                    Rectangle { x: 9; y: 8; width: sizeSlider.width - 18; height: 6; color: "#363636" }
                                    Rectangle { x: 9; y: 8; width: 9 + (sizeSlider.width - 18) * sizeSlider.ratio; height: 6; color: root.cYellow }
                                    Repeater {
                                        model: [0, 0.25, 0.5, 0.75, 1]
                                        Rectangle {
                                            required property var modelData
                                            x: 9 + (sizeSlider.width - 18) * modelData - 0.5
                                            y: 18
                                            width: 1; height: 5
                                            color: setRoot.cTextFaint
                                        }
                                    }
                                    Rectangle {
                                        x: 9 + (sizeSlider.width - 18) * sizeSlider.ratio - width / 2
                                        y: 2
                                        width: 16; height: 18
                                        color: root.cYellow
                                        border.width: 1
                                        border.color: "#111111"
                                        Rectangle { anchors.centerIn: parent; width: 2; height: 8; color: "#111111" }
                                    }
                                    Row {
                                        x: 9; y: 28
                                        width: sizeSlider.width - 18
                                        Repeater {
                                            model: ["72", "94", "116", "138", "160"]
                                            Text {
                                                required property var modelData
                                                required property int index
                                                width: parent.width / 5
                                                text: modelData
                                                color: setRoot.cTextFaint
                                                font.family: fMed.name
                                                font.pixelSize: 8
                                                horizontalAlignment: index === 0 ? Text.AlignLeft : (index === 4 ? Text.AlignRight : Text.AlignHCenter)
                                            }
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: Qt.SizeHorCursor
                                        function apply(x) {
                                            var r = Math.max(0, Math.min(1, (x - 9) / (sizeSlider.width - 18)))
                                            root.applyBallSize(sizeSlider.minV + r * (sizeSlider.maxV - sizeSlider.minV))
                                        }
                                        onPressed: function (mouse) { setBase.forceActiveFocus(); apply(mouse.x) }
                                        onPositionChanged: function (mouse) {
                                            if (mouse.buttons & Qt.LeftButton) apply(mouse.x)
                                        }
                                        onReleased: function (mouse) {
                                            apply(mouse.x)
                                            root.commitBallSize()
                                        }
                                    }
                                }
                            }

                            // ---- 不透明度（40%–100%，5% 步进）----
                            Item {
                                width: parent.width; height: 86

                                Item {
                                    width: parent.width; height: 22
                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 8
                                        Rectangle { width: 7; height: 7; color: root.cYellow; border.width: 1; border.color: "#111111"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "不透明度"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 13; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "OPACITY"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.6; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Math.round(root.ballOpacity * 100) + "%"
                                        color: setRoot.cText
                                        font.family: fBold.name
                                        font.pixelSize: 13
                                    }
                                }

                                Item {
                                    id: opacitySlider
                                    y: 28
                                    width: parent.width
                                    height: 48
                                    property real ratio: Math.max(0, Math.min(1, (root.ballOpacity - 0.4) / 0.6))

                                    Rectangle { x: 9; y: 8; width: opacitySlider.width - 18; height: 6; color: "#363636" }
                                    Rectangle { x: 9; y: 8; width: 9 + (opacitySlider.width - 18) * opacitySlider.ratio; height: 6; color: root.cYellow }
                                    Repeater {
                                        model: [0, 0.25, 0.5, 0.75, 1]
                                        Rectangle {
                                            required property var modelData
                                            x: 9 + (opacitySlider.width - 18) * modelData - 0.5
                                            y: 18
                                            width: 1; height: 5
                                            color: setRoot.cTextFaint
                                        }
                                    }
                                    Rectangle {
                                        x: 9 + (opacitySlider.width - 18) * opacitySlider.ratio - width / 2
                                        y: 2
                                        width: 16; height: 18
                                        color: root.cYellow
                                        border.width: 1
                                        border.color: "#111111"
                                        Rectangle { anchors.centerIn: parent; width: 2; height: 8; color: "#111111" }
                                    }
                                    Row {
                                        x: 9; y: 28
                                        width: opacitySlider.width - 18
                                        Repeater {
                                            model: ["40%", "55%", "70%", "85%", "100%"]
                                            Text {
                                                required property var modelData
                                                required property int index
                                                width: parent.width / 5
                                                text: modelData
                                                color: setRoot.cTextFaint
                                                font.family: fMed.name
                                                font.pixelSize: 8
                                                horizontalAlignment: index === 0 ? Text.AlignLeft : (index === 4 ? Text.AlignRight : Text.AlignHCenter)
                                            }
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: Qt.SizeHorCursor
                                        function apply(x) {
                                            var r = Math.max(0, Math.min(1, (x - 9) / (opacitySlider.width - 18)))
                                            var v = Math.round((0.4 + r * 0.6) * 20) / 20
                                            root.ballOpacity = Math.max(0.4, Math.min(1, v))
                                        }
                                        onPressed: function (mouse) { setBase.forceActiveFocus(); apply(mouse.x) }
                                        onPositionChanged: function (mouse) {
                                            if (mouse.buttons & Qt.LeftButton) apply(mouse.x)
                                        }
                                        onReleased: function (mouse) {
                                            apply(mouse.x)
                                            root.setBallOpacity(root.ballOpacity)
                                        }
                                    }
                                }
                            }

                            // ---- 主题色（6 套色板，点击立即换肤：悬浮球 / 饼菜单 / 设置窗同步）----
                            Item {
                                width: parent.width; height: 106

                                Item {
                                    width: parent.width; height: 22
                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 8
                                        Rectangle { width: 7; height: 7; color: root.cYellow; border.width: 1; border.color: "#111111"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "主题色"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 13; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "COLOR THEME"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.6; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "点击色板立即换肤"
                                        color: setRoot.cTextFaint
                                        font.family: "Noto Sans CJK SC"
                                        font.pixelSize: 9
                                    }
                                }

                                Row {
                                    y: 26
                                    spacing: 8
                                    Repeater {
                                        model: root.themes
                                        Rectangle {
                                            id: themeTile
                                            required property var modelData
                                            required property int index
                                            readonly property bool sel: root.themeIdx === index
                                            width: 106; height: 78
                                            color: sel ? setRoot.cHover : setRoot.cCard
                                            border.width: sel ? 2 : 1
                                            border.color: sel ? root.cYellow : setRoot.cLine

                                            Rectangle {
                                                x: 8; y: 8
                                                width: themeTile.width - 16
                                                height: 26
                                                color: themeTile.modelData.a
                                                border.width: 1
                                                border.color: "#55313131"
                                                Rectangle {
                                                    anchors.right: parent.right
                                                    width: 18; height: parent.height
                                                    color: themeTile.modelData.b
                                                }
                                                Rectangle {
                                                    anchors.right: parent.right
                                                    width: 6; height: parent.height
                                                    color: themeTile.modelData.c
                                                }
                                            }
                                            Text {
                                                x: 8; y: 40
                                                text: themeTile.modelData.t
                                                color: setRoot.cText
                                                font.family: "Noto Sans CJK SC"
                                                font.pixelSize: 11
                                                font.bold: themeTile.sel
                                            }
                                            Text {
                                                x: 8; y: 59
                                                text: themeTile.modelData.en
                                                color: setRoot.cTextFaint
                                                font.family: fMed.name
                                                font.pixelSize: 6
                                                font.letterSpacing: 1.0
                                            }
                                            Rectangle {
                                                anchors.bottom: parent.bottom
                                                width: parent.width; height: 4
                                                color: root.cYellow
                                                visible: themeTile.sel
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onPressed: setBase.forceActiveFocus()
                                                onClicked: root.setTheme(themeTile.index)
                                            }
                                        }
                                    }
                                }
                            }

                            // ---- 菜单半径（0.80×–1.05×）----
                            Item {
                                width: parent.width; height: 86

                                Item {
                                    width: parent.width; height: 22
                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 8
                                        Rectangle { width: 7; height: 7; color: root.cYellow; border.width: 1; border.color: "#111111"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "菜单半径"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 13; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "MENU RADIUS"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.6; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: Math.round(root.menuScale * 100) + "%"; color: setRoot.cText; font.family: fBold.name; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "饼菜单整体缩放（扇形、图标、标签联动）"
                                        color: setRoot.cTextFaint
                                        font.family: "Noto Sans CJK SC"
                                        font.pixelSize: 9
                                    }
                                }

                                Item {
                                    id: radiusSlider
                                    y: 28
                                    width: parent.width
                                    height: 48
                                    property real ratio: Math.max(0, Math.min(1, (root.menuScale - 0.80) / 0.25))

                                    Rectangle { x: 9; y: 8; width: radiusSlider.width - 18; height: 6; color: "#363636" }
                                    Rectangle { x: 9; y: 8; width: 9 + (radiusSlider.width - 18) * radiusSlider.ratio; height: 6; color: root.cYellow }
                                    Repeater {
                                        model: [0, 0.4, 0.8, 1]
                                        Rectangle {
                                            required property var modelData
                                            x: 9 + (radiusSlider.width - 18) * modelData - 0.5
                                            y: 18
                                            width: 1; height: 5
                                            color: setRoot.cTextFaint
                                        }
                                    }
                                    Rectangle {
                                        x: 9 + (radiusSlider.width - 18) * radiusSlider.ratio - width / 2
                                        y: 2
                                        width: 16; height: 18
                                        color: root.cYellow
                                        border.width: 1
                                        border.color: "#111111"
                                        Rectangle { anchors.centerIn: parent; width: 2; height: 8; color: "#111111" }
                                    }
                                    Row {
                                        x: 9; y: 28
                                        width: radiusSlider.width - 18
                                        Repeater {
                                            model: ["80%", "90%", "100%", "105%"]
                                            Text {
                                                required property var modelData
                                                required property int index
                                                width: parent.width / 4
                                                text: modelData
                                                color: setRoot.cTextFaint
                                                font.family: fMed.name
                                                font.pixelSize: 8
                                                horizontalAlignment: index === 0 ? Text.AlignLeft : (index === 3 ? Text.AlignRight : Text.AlignHCenter)
                                            }
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: Qt.SizeHorCursor
                                        function apply(x) {
                                            var r = Math.max(0, Math.min(1, (x - 9) / (radiusSlider.width - 18)))
                                            root.menuScale = Math.max(0.80, Math.min(1.05, Math.round((0.80 + r * 0.25) * 100) / 100))
                                        }
                                        onPressed: function (mouse) { setBase.forceActiveFocus(); apply(mouse.x) }
                                        onPositionChanged: function (mouse) {
                                            if (mouse.buttons & Qt.LeftButton) apply(mouse.x)
                                        }
                                        onReleased: function (mouse) {
                                            apply(mouse.x)
                                            root.setMenuScale(root.menuScale)
                                        }
                                    }
                                }
                            }

                            // ---- 悬停旋转开关 ----
                            Item {
                                width: parent.width; height: 52

                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    Row {
                                        spacing: 8
                                        Text { text: "悬停旋转"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 13; font.bold: true }
                                        Text { text: "HOVER SPIN"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.6; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text { text: "鼠标停在悬浮球上时，警示带与中心小饼图缓慢转动"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                                }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 48; height: 24
                                    color: root.ballSpinEnabled ? root.cYellow : "transparent"
                                    border.width: 1
                                    border.color: root.ballSpinEnabled ? "#111111" : setRoot.cBorder
                                    Rectangle {
                                        width: 18; height: 18; y: 2
                                        x: root.ballSpinEnabled ? 27 : 2
                                        color: root.ballSpinEnabled ? "#111111" : setRoot.cText
                                        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: setBase.forceActiveFocus()
                                        onClicked: root.setSpin(!root.ballSpinEnabled)
                                    }
                                }
                            }

                            // ---- 实时预览条（复用真正的悬浮球着色器）----
                            Rectangle {
                                width: parent.width
                                height: 116
                                color: setRoot.cCard
                                border.width: 1
                                border.color: setRoot.cLine

                                Rectangle { x: 0; y: 0; width: 4; height: parent.height; color: root.cYellow }

                                Text { x: 20; y: 15; text: "LIVE PREVIEW"; color: setRoot.cTextSoft; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.6 }
                                Text { x: 20; y: 33; text: "悬浮球实时预览"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                Text {
                                    x: 20; y: 60
                                    text: "SIZE  " + Math.round(root.ballSize) + " px   //   OPACITY  " + Math.round(root.ballOpacity * 100) + "%   //   THEME  " + root.themes[root.themeIdx].en
                                    color: setRoot.cTextSoft
                                    font.family: fMed.name
                                    font.pixelSize: 9
                                    font.letterSpacing: 1.0
                                }
                                Text { x: 20; y: 84; text: "改动立即应用到桌面上的悬浮球与饼菜单"; color: setRoot.cTextFaint; font.family: "Noto Sans CJK SC"; font.pixelSize: 9 }

                                Item {
                                    x: parent.width - 126
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 108; height: 108

                                    ShaderEffect {
                                        anchors.centerIn: parent
                                        width: root.ballDesign
                                        height: root.ballDesign
                                        transformOrigin: Item.Center
                                        scale: root.ballSize / root.ballDesign
                                        opacity: root.ballOpacity
                                        fragmentShader: "ball.frag.qsb"
                                        property vector2d uSize: Qt.vector2d(root.ballDesign, root.ballDesign)
                                        property real uHover: 0
                                        property real uPress: 0
                                        property real uSpin: 0.9
                                        property vector3d uCA: Qt.vector3d(root.cYellow.r, root.cYellow.g, root.cYellow.b)
                                        property vector3d uCB: Qt.vector3d(root.cAccent.r, root.cAccent.g, root.cAccent.b)
                                    }
                                }
                            }
                        }
                    }

                    // 滚动条
                    Rectangle {
                        visible: flick0.contentHeight > flick0.height
                        x: flick0.width - 4
                        y: flick0.visibleArea.yPosition * flick0.height
                        width: 3
                        height: Math.max(24, flick0.height * flick0.visibleArea.heightRatio)
                        color: setRoot.cTextFaint
                    }
                }

                // =====================================================
                // 页面 1：交互（展开方式 / 动画速度 / 贴边 / 记住位置 / 自动收起）
                // =====================================================
                Item {
                    x: setRoot.pad; y: setRoot.pageY
                    width: setRoot.innerW
                    height: setRoot.pageH
                    visible: setRoot.page === 1

                    Flickable {
                        id: flick1
                        anchors.fill: parent
                        clip: true
                        contentWidth: width
                        contentHeight: col1.implicitHeight + 8
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: col1
                            width: flick1.width - 8
                            spacing: 0

                            // 1. 展开方式
                            Item {
                                width: parent.width; height: 84
                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Row {
                                        spacing: 8
                                        Text { text: "展开方式"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                        Text { text: "TRIGGER MODE"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text { text: "单击直接展开；双击需 380ms 内连点两次，防误触"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                                }
                                Row {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    Repeater {
                                        model: [{ t: "单击", en: "SINGLE", v: false }, { t: "双击", en: "DOUBLE", v: true }]
                                        Rectangle {
                                            id: trigBtn
                                            required property var modelData
                                            readonly property bool sel: root.doubleClickOpen === modelData.v
                                            width: 92; height: 38
                                            color: sel ? root.cYellow : "transparent"
                                            border.width: 1
                                            border.color: sel ? "#111111" : setRoot.cBorder
                                            Text {
                                                anchors.centerIn: parent
                                                text: trigBtn.modelData.t
                                                color: trigBtn.sel ? "#111111" : setRoot.cText
                                                font.family: "Noto Sans CJK SC"
                                                font.pixelSize: 12
                                                font.bold: trigBtn.sel
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onPressed: setBase.forceActiveFocus()
                                                onClicked: root.setDoubleClick(trigBtn.modelData.v)
                                            }
                                        }
                                    }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: setRoot.cLine }

                            // 2. 动画速度
                            Item {
                                width: parent.width; height: 84
                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Row {
                                        spacing: 8
                                        Text { text: "动画速度"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                        Text { text: "ANIMATION SPEED"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text { text: "展开 / 收起 / 扫描与确认动画的时长倍率"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                                }
                                Row {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    Repeater {
                                        model: [{ t: "快速", v: 0.6 }, { t: "标准", v: 1.0 }, { t: "慢速", v: 1.4 }]
                                        Rectangle {
                                            id: speedBtn
                                            required property var modelData
                                            readonly property bool sel: Math.abs(root.animSpeed - modelData.v) < 0.05
                                            width: 68; height: 34
                                            color: sel ? root.cYellow : "transparent"
                                            border.width: 1
                                            border.color: sel ? "#111111" : setRoot.cBorder
                                            Text {
                                                anchors.centerIn: parent
                                                text: speedBtn.modelData.t + " " + speedBtn.modelData.v + "×"
                                                color: speedBtn.sel ? "#111111" : setRoot.cText
                                                font.family: "Noto Sans CJK SC"
                                                font.pixelSize: 11
                                                font.bold: speedBtn.sel
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onPressed: setBase.forceActiveFocus()
                                                onClicked: root.setAnimSpeed(speedBtn.modelData.v)
                                            }
                                        }
                                    }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: setRoot.cLine }

                            // 3. 贴边吸附
                            Item {
                                width: parent.width; height: 76
                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Row {
                                        spacing: 8
                                        Text { text: "贴边吸附"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                        Text { text: "SNAP TO EDGES"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text { text: "松手后滑动吸附到最近的屏幕左右边缘"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                                }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 48; height: 24
                                    color: root.snapEdges ? root.cYellow : "transparent"
                                    border.width: 1
                                    border.color: root.snapEdges ? "#111111" : setRoot.cBorder
                                    Rectangle {
                                        width: 18; height: 18; y: 2
                                        x: root.snapEdges ? 27 : 2
                                        color: root.snapEdges ? "#111111" : setRoot.cText
                                        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: setBase.forceActiveFocus()
                                        onClicked: root.setSnap(!root.snapEdges)
                                    }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: setRoot.cLine }

                            // 4. 记住位置
                            Item {
                                width: parent.width; height: 76
                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Row {
                                        spacing: 8
                                        Text { text: "记住位置"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                        Text { text: "REMEMBER POSITION"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text { text: "重启后回到上次停靠的位置；关闭则回到右侧居中"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                                }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 48; height: 24
                                    color: root.rememberPos ? root.cYellow : "transparent"
                                    border.width: 1
                                    border.color: root.rememberPos ? "#111111" : setRoot.cBorder
                                    Rectangle {
                                        width: 18; height: 18; y: 2
                                        x: root.rememberPos ? 27 : 2
                                        color: root.rememberPos ? "#111111" : setRoot.cText
                                        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: setBase.forceActiveFocus()
                                        onClicked: root.setRemember(!root.rememberPos)
                                    }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: setRoot.cLine }

                            // 5. 鼠标移出自动收起
                            Item {
                                width: parent.width; height: 76
                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Row {
                                        spacing: 8
                                        Text { text: "鼠标移出收起"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                        Text { text: "CLOSE ON LEAVE"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text { text: "指针离开菜单弹层后自动收起；关闭则只能点环外 / 右键 / Esc"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                                }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 48; height: 24
                                    color: root.autoCloseOnLeave ? root.cYellow : "transparent"
                                    border.width: 1
                                    border.color: root.autoCloseOnLeave ? "#111111" : setRoot.cBorder
                                    Rectangle {
                                        width: 18; height: 18; y: 2
                                        x: root.autoCloseOnLeave ? 27 : 2
                                        color: root.autoCloseOnLeave ? "#111111" : setRoot.cText
                                        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: setBase.forceActiveFocus()
                                        onClicked: root.setAutoClose(!root.autoCloseOnLeave)
                                    }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: setRoot.cLine }

                            // 6. 失焦自动收起
                            Item {
                                width: parent.width; height: 76
                                Column {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Row {
                                        spacing: 8
                                        Text { text: "失焦自动收起"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                        Text { text: "CLOSE ON FOCUS LOST"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    Text { text: "菜单或设置窗口切到别的窗口 / 桌面时自动收起"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                                }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 48; height: 24
                                    color: root.closeOnFocusLost ? root.cYellow : "transparent"
                                    border.width: 1
                                    border.color: root.closeOnFocusLost ? "#111111" : setRoot.cBorder
                                    Rectangle {
                                        width: 18; height: 18; y: 2
                                        x: root.closeOnFocusLost ? 27 : 2
                                        color: root.closeOnFocusLost ? "#111111" : setRoot.cText
                                        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: setBase.forceActiveFocus()
                                        onClicked: root.setFocusClose(!root.closeOnFocusLost)
                                    }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: setRoot.cLine }

                            // 操作速查
                            Rectangle {
                                y: 8
                                width: parent.width
                                height: 98
                                color: "#23211a"
                                border.width: 1
                                border.color: "#4a4630"
                                Rectangle { x: 0; y: 0; width: 4; height: parent.height; color: root.cYellow }

                                Text { x: 20; y: 14; text: "操作速查  //  QUICK GUIDE"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 8; font.letterSpacing: 1.0 }
                                Row {
                                    x: 20; y: 38; spacing: 10
                                    Rectangle { width: 6; height: 6; color: root.cYellow; border.width: 1; border.color: "#111111"; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: "左键点击悬浮球 → 展开饼菜单        右键 → 打开本设置窗口"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 11 }
                                }
                                Row {
                                    x: 20; y: 64; spacing: 10
                                    Rectangle { width: 6; height: 6; color: root.cYellow; border.width: 1; border.color: "#111111"; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: "按住拖动 → 移动悬浮球        菜单内：数字键 1–9 / 0（第 10 项）/ Enter / Esc"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 11 }
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: flick1.contentHeight > flick1.height
                        x: flick1.width - 4
                        y: flick1.visibleArea.yPosition * flick1.height
                        width: 3
                        height: Math.max(24, flick1.height * flick1.visibleArea.heightRatio)
                        color: setRoot.cTextFaint
                    }
                }

                // =====================================================
                // 页面 2：菜单项（1–12 项：添加 / 删除 / 上移下移 / 编辑）
                // =====================================================
                Item {
                    x: setRoot.pad; y: setRoot.pageY
                    width: setRoot.innerW
                    height: setRoot.pageH
                    visible: setRoot.page === 2

                    // 工具栏：计数 + 恢复默认项 + 添加菜单项
                    Item {
                        width: parent.width; height: 32

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Rectangle { width: 7; height: 7; color: root.cYellow; border.width: 1; border.color: "#111111"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: "共 " + root.items.length + " / " + root.maxItems + " 项"
                                color: setRoot.cText
                                font.family: "Noto Sans CJK SC"
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Text {
                                text: "MENU ITEMS  //  MAX 12 SECTORS"
                                color: setRoot.cTextFaint
                                font.family: fMed.name
                                font.pixelSize: 8
                                font.letterSpacing: 1.4
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                width: 96; height: 28
                                color: restoreItemsMouse.containsMouse ? setRoot.cHover : "transparent"
                                border.width: 1
                                border.color: setRoot.cBorder
                                Text {
                                    anchors.centerIn: parent
                                    text: "恢复默认项"
                                    color: setRoot.cText
                                    font.family: "Noto Sans CJK SC"
                                    font.pixelSize: 10
                                }
                                MouseArea {
                                    id: restoreItemsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: setBase.forceActiveFocus()
                                    onClicked: root.restoreDefaultItems()
                                }
                            }

                            Rectangle {
                                width: 122; height: 28
                                color: root.items.length >= root.maxItems ? "#363636" : (addItemMouse.containsMouse ? "#fff76a" : root.cYellow)
                                border.width: 1
                                border.color: "#111111"
                                opacity: root.items.length >= root.maxItems ? 0.55 : 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "+ 添加菜单项"
                                    color: "#111111"
                                    font.family: "Noto Sans CJK SC"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                MouseArea {
                                    id: addItemMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: root.items.length < root.maxItems
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: setBase.forceActiveFocus()
                                    onClicked: root.addItem()
                                }
                            }
                        }
                    }

                    // 列标题
                    Item {
                        y: 38
                        width: parent.width; height: 16
                        Text { x: 0; y: 3; text: "序号"; color: setRoot.cTextFaint; font.family: "Noto Sans CJK SC"; font.pixelSize: 8 }
                        Text { x: 30; y: 3; text: "序"; color: setRoot.cTextFaint; font.family: "Noto Sans CJK SC"; font.pixelSize: 8 }
                        Text { x: 78; y: 3; text: "字形"; color: setRoot.cTextFaint; font.family: "Noto Sans CJK SC"; font.pixelSize: 8 }
                        Text { x: 122; y: 3; text: "中文标签"; color: setRoot.cTextFaint; font.family: "Noto Sans CJK SC"; font.pixelSize: 8 }
                        Text { x: 222; y: 3; text: "EN"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8 }
                        Text { x: 302; y: 3; text: "执行命令  //  sh -c"; color: setRoot.cTextFaint; font.family: "Noto Sans CJK SC"; font.pixelSize: 8 }
                        Text { anchors.right: parent.right; anchors.rightMargin: 2; y: 3; text: "删"; color: setRoot.cTextFaint; font.family: "Noto Sans CJK SC"; font.pixelSize: 8 }
                    }

                    // 可滚动列表（每行 42px，最多 12 行）
                    Flickable {
                        id: itemFlick
                        y: 58
                        width: parent.width
                        height: setRoot.pageH - 84
                        clip: true
                        contentWidth: width
                        contentHeight: itemCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: itemCol
                            width: itemFlick.width - 8
                            spacing: 4

                            Repeater {
                                model: root.items
                                Item {
                                    id: itemRow
                                    required property var modelData
                                    required property int index
                                    readonly property var it: modelData
                                    width: itemCol.width
                                    height: 40

                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#333333" }

                                    // 序号 chip
                                    Rectangle {
                                        x: 0; y: 10
                                        width: 26; height: 22
                                        color: root.cYellow
                                        border.width: 1
                                        border.color: "#111111"
                                        Text {
                                            anchors.centerIn: parent
                                            text: root.pad2(itemRow.index + 1)
                                            color: "#111111"
                                            font.family: fBold.name
                                            font.pixelSize: 9
                                            font.letterSpacing: 0.8
                                        }
                                    }

                                    // 上移 / 下移
                                    Rectangle {
                                        x: 30; y: 5
                                        width: 20; height: 30
                                        color: moveUpMouse.containsMouse ? root.cYellow : setRoot.cField
                                        border.width: 1
                                        border.color: setRoot.cLine
                                        opacity: itemRow.index === 0 ? 0.3 : 1
                                        Text { anchors.centerIn: parent; text: "↑"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 11 }
                                        MouseArea {
                                            id: moveUpMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: itemRow.index > 0
                                            cursorShape: Qt.PointingHandCursor
                                            onPressed: setBase.forceActiveFocus()
                                            onClicked: root.moveItem(itemRow.index, -1)
                                        }
                                    }
                                    Rectangle {
                                        x: 52; y: 5
                                        width: 20; height: 30
                                        color: moveDownMouse.containsMouse ? root.cYellow : setRoot.cField
                                        border.width: 1
                                        border.color: setRoot.cLine
                                        opacity: itemRow.index >= root.items.length - 1 ? 0.3 : 1
                                        Text { anchors.centerIn: parent; text: "↓"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 11 }
                                        MouseArea {
                                            id: moveDownMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: itemRow.index < root.items.length - 1
                                            cursorShape: Qt.PointingHandCursor
                                            onPressed: setBase.forceActiveFocus()
                                            onClicked: root.moveItem(itemRow.index, 1)
                                        }
                                    }

                                    // 字形切换按钮
                                    Rectangle {
                                        x: 78; y: 3
                                        width: 38; height: 34
                                        color: glyphMouse.containsMouse ? root.cYellow : setRoot.cField
                                        border.width: 1
                                        border.color: glyphMouse.containsMouse ? root.cYellow : setRoot.cLine
                                        Glyph {
                                            anchors.centerIn: parent
                                            width: 24; height: 24
                                            kind: itemRow.it ? itemRow.it.glyph : "terminal"
                                            ink: setRoot.cText
                                        }
                                        MouseArea {
                                            id: glyphMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onPressed: setBase.forceActiveFocus()
                                            onClicked: root.cycleGlyph(itemRow.index)
                                        }
                                    }

                                    // 中文标签
                                    Rectangle {
                                        x: 122; y: 3
                                        width: 94; height: 34
                                        color: labelInput.activeFocus ? "#333333" : setRoot.cField
                                        border.width: labelInput.activeFocus ? 2 : 1
                                        border.color: labelInput.activeFocus ? root.cYellow : setRoot.cLine
                                        TextInput {
                                            id: labelInput
                                            x: 7; y: 0
                                            width: parent.width - 14; height: parent.height
                                            verticalAlignment: TextInput.AlignVCenter
                                            font.family: "Noto Sans CJK SC"
                                            font.pixelSize: 11
                                            color: setRoot.cText
                                            selectByMouse: true
                                            clip: true
                                            text: itemRow.it ? itemRow.it.label : ""
                                            // 增删/排序/改其它字段后，非编辑中的输入框刷新为新值
                                            property int stamp: root.itemsVersion
                                            onStampChanged: if (!activeFocus) text = itemRow.it ? itemRow.it.label : ""
                                            onEditingFinished: {
                                                if (itemRow.it && text !== itemRow.it.label)
                                                    root.updateItem(itemRow.index, "label", text)
                                            }
                                        }
                                    }

                                    // 英文标签
                                    Rectangle {
                                        x: 222; y: 3
                                        width: 74; height: 34
                                        color: enInput.activeFocus ? "#333333" : setRoot.cField
                                        border.width: enInput.activeFocus ? 2 : 1
                                        border.color: enInput.activeFocus ? root.cYellow : setRoot.cLine
                                        TextInput {
                                            id: enInput
                                            x: 6; y: 0
                                            width: parent.width - 12; height: parent.height
                                            verticalAlignment: TextInput.AlignVCenter
                                            font.family: fMed.name
                                            font.pixelSize: 9
                                            color: setRoot.cText
                                            font.letterSpacing: 0.6
                                            selectByMouse: true
                                            clip: true
                                            text: itemRow.it ? itemRow.it.en : ""
                                            property int stamp: root.itemsVersion
                                            onStampChanged: if (!activeFocus) text = itemRow.it ? itemRow.it.en : ""
                                            onEditingFinished: {
                                                if (itemRow.it && text !== itemRow.it.en)
                                                    root.updateItem(itemRow.index, "en", text)
                                            }
                                        }
                                    }

                                    // 执行命令
                                    Rectangle {
                                        x: 302; y: 3
                                        width: itemRow.width - 340; height: 34
                                        color: cmdInput.activeFocus ? "#333333" : setRoot.cField
                                        border.width: cmdInput.activeFocus ? 2 : 1
                                        border.color: cmdInput.activeFocus ? root.cYellow : setRoot.cLine
                                        TextInput {
                                            id: cmdInput
                                            x: 7; y: 0
                                            width: parent.width - 14; height: parent.height
                                            verticalAlignment: TextInput.AlignVCenter
                                            font.family: "monospace"
                                            font.pixelSize: 9
                                            color: setRoot.cText
                                            selectByMouse: true
                                            clip: true
                                            text: itemRow.it ? itemRow.it.cmd : ""
                                            property int stamp: root.itemsVersion
                                            onStampChanged: if (!activeFocus) text = itemRow.it ? itemRow.it.cmd : ""
                                            onEditingFinished: {
                                                if (itemRow.it && text !== itemRow.it.cmd)
                                                    root.updateItem(itemRow.index, "cmd", text)
                                            }
                                        }
                                    }

                                    // 删除按钮（× 两条矩形画）
                                    Rectangle {
                                        x: itemRow.width - 30; y: 5
                                        width: 26; height: 30
                                        color: delMouse.containsMouse && root.items.length > 1 ? "#4a2622" : "transparent"
                                        border.width: 1
                                        border.color: root.items.length > 1 ? setRoot.cBorder : "#333333"
                                        opacity: root.items.length <= 1 ? 0.3 : (delMouse.containsMouse ? 1 : 0.7)
                                        Rectangle { anchors.centerIn: parent; width: 11; height: 1.5; color: "#ff6f61"; rotation: 45 }
                                        Rectangle { anchors.centerIn: parent; width: 11; height: 1.5; color: "#ff6f61"; rotation: -45 }
                                        MouseArea {
                                            id: delMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: root.items.length > 1
                                            cursorShape: Qt.PointingHandCursor
                                            onPressed: setBase.forceActiveFocus()
                                            onClicked: root.removeItem(itemRow.index)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 列表滚动条
                    Rectangle {
                        visible: itemFlick.contentHeight > itemFlick.height
                        x: itemFlick.width - 4
                        y: itemFlick.y + itemFlick.visibleArea.yPosition * itemFlick.height
                        width: 3
                        height: Math.max(24, itemFlick.height * itemFlick.visibleArea.heightRatio)
                        color: setRoot.cTextFaint
                    }

                    Text {
                        y: setRoot.pageH - 16
                        text: "1–12 项任意增删 · ↑↓ 调顺序 · 点字形循环切换 · 回车或失焦提交 · 改动即时写入 settings.json"
                        color: setRoot.cTextFaint
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 9
                    }
                }

                // =====================================================
                // 页面 3：系统（开机自启 / 配置路径 / 重置位置 / 恢复默认 / 退出）
                // =====================================================
                Item {
                    x: setRoot.pad; y: setRoot.pageY
                    width: setRoot.innerW
                    height: setRoot.pageH
                    visible: setRoot.page === 3

                    // 开机自启
                    Item {
                        width: parent.width; height: 84
                        Column {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Row {
                                spacing: 8
                                Text { text: "开机自启"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                Text { text: "AUTOSTART AT LOGIN"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                            }
                            Text { text: "登录桌面后自动启动悬浮球（写入 XDG autostart 条目）"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                        }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 48; height: 24
                            color: root.autostartOn ? root.cYellow : "transparent"
                            border.width: 1
                            border.color: root.autostartOn ? "#111111" : setRoot.cBorder
                            Rectangle {
                                width: 18; height: 18; y: 2
                                x: root.autostartOn ? 27 : 2
                                color: root.autostartOn ? "#111111" : setRoot.cText
                                Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: setBase.forceActiveFocus()
                                onClicked: root.toggleAutostart(!root.autostartOn)
                            }
                        }
                    }
                    Rectangle { y: 84; width: parent.width; height: 1; color: setRoot.cLine }

                    // 配置文件路径
                    Item {
                        y: 85
                        width: parent.width; height: 84
                        Column {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Row {
                                spacing: 8
                                Text { text: "配置文件"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                Text { text: "SETTINGS FILE"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                            }
                            Text { text: "设置、主题与菜单项都存于此文件，原子写入"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 390
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideMiddle
                            text: root.settingsPathDisplay()
                            color: setRoot.cTextSoft
                            font.family: "monospace"
                            font.pixelSize: 10
                        }
                    }
                    Rectangle { y: 169; width: parent.width; height: 1; color: setRoot.cLine }

                    // 悬浮球位置重置
                    Item {
                        y: 170
                        width: parent.width; height: 76
                        Column {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Row {
                                spacing: 8
                                Text { text: "悬浮球位置"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                Text { text: "BALL POSITION"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                            }
                            Text { text: "回到出厂停靠位（屏幕右侧垂直居中）"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                        }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 108; height: 34
                            color: posResetMouse.containsMouse ? setRoot.cHover : "transparent"
                            border.width: 1
                            border.color: setRoot.cBorder
                            Text {
                                anchors.centerIn: parent
                                text: "重置位置"
                                color: setRoot.cText
                                font.family: "Noto Sans CJK SC"
                                font.pixelSize: 11
                            }
                            MouseArea {
                                id: posResetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: setBase.forceActiveFocus()
                                onClicked: root.resetBallDefaultPos()
                            }
                        }
                    }
                    Rectangle { y: 246; width: parent.width; height: 1; color: setRoot.cLine }

                    // 恢复默认
                    Item {
                        y: 247
                        width: parent.width; height: 88
                        Column {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Row {
                                spacing: 8
                                Text { text: "恢复默认"; color: setRoot.cText; font.family: "Noto Sans CJK SC"; font.pixelSize: 14; font.bold: true }
                                Text { text: "FACTORY RESET"; color: setRoot.cTextFaint; font.family: fMed.name; font.pixelSize: 8; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                            }
                            Text { text: "还原全部设置（主题、尺寸、缩放、交互与默认 8 个菜单项）"; color: setRoot.cTextSoft; font.family: "Noto Sans CJK SC"; font.pixelSize: 10 }
                        }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 112; height: 36
                            color: resetMouse.containsMouse ? setRoot.cHover : "transparent"
                            border.width: 1
                            border.color: setRoot.cBorder
                            Text {
                                anchors.centerIn: parent
                                text: "恢复默认"
                                color: setRoot.cText
                                font.family: "Noto Sans CJK SC"
                                font.pixelSize: 11
                            }
                            MouseArea {
                                id: resetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: setBase.forceActiveFocus()
                                onClicked: root.resetDefaults()
                            }
                        }
                    }
                    Rectangle { y: 335; width: parent.width; height: 1; color: setRoot.cLine }

                    // 退出常驻 + 关于
                    Item {
                        y: 356
                        width: parent.width
                        height: 100

                        Rectangle {
                            width: 248; height: 44
                            x: 0; y: 6
                            color: quitMouse.containsMouse ? "#3a3a3a" : setRoot.cCard
                            border.width: 1
                            border.color: setRoot.cBorder
                            Text {
                                anchors.centerIn: parent
                                text: "退出常驻  //  QUIT"
                                color: root.cYellow
                                font.family: fBold.name
                                font.pixelSize: 11
                                font.letterSpacing: 1.4
                            }
                            MouseArea {
                                id: quitMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: setBase.forceActiveFocus()
                                onClicked: Qt.quit()
                            }
                        }

                        Column {
                            anchors.right: parent.right
                            anchors.rightMargin: 2
                            y: 4
                            spacing: 4
                            Text {
                                anchors.right: parent.right
                                text: "PIE MENU  v" + root.appVersion + "  //  HUD LAUNCHER"
                                color: setRoot.cTextSoft
                                font.family: fMed.name
                                font.pixelSize: 9
                                font.letterSpacing: 1.0
                            }
                            Text {
                                anchors.right: parent.right
                                text: "非官方同人作品  ·  AGPL-3.0-only"
                                color: setRoot.cTextFaint
                                font.family: "Noto Sans CJK SC"
                                font.pixelSize: 9
                            }
                            Text {
                                anchors.right: parent.right
                                text: "github.com/HimuroSenalyc/pie-memu"
                                color: setRoot.cTextFaint
                                font.family: "monospace"
                                font.pixelSize: 9
                            }
                        }
                    }
                }

                // ---- 页脚 ----
                Rectangle { x: setRoot.pad; y: root.panelH - 40; width: setRoot.innerW; height: 1; color: setRoot.cLine }
                Text {
                    x: setRoot.pad; y: root.panelH - 26
                    text: "更改即时生效并写入 settings.json（原子保存）"
                    color: setRoot.cTextFaint
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 9
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: setRoot.pad
                    y: root.panelH - 25
                    text: "ESC  //  CLOSE"
                    color: setRoot.cTextFaint
                    font.family: fMed.name
                    font.pixelSize: 8
                    font.letterSpacing: 1.4
                }
            }

            // ---- 自绘拖动区（标题栏 + 左侧品牌区）；避开右上角关闭按钮 ----
            Item {
                x: setRoot.sideW + 1; y: 0
                width: root.panelW - setRoot.sideW - 1 - 78
                height: 80
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: setRoot.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: function (mouse) { setBase.forceActiveFocus(); setRoot.dragBegin() }
                    onReleased: setRoot.dragEnd()
                    onCanceled: setRoot.dragEnd()
                }
            }
            Item {
                x: 0; y: 0
                width: setRoot.sideW
                height: 108
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: setRoot.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: function (mouse) { setBase.forceActiveFocus(); setRoot.dragBegin() }
                    onReleased: setRoot.dragEnd()
                    onCanceled: setRoot.dragEnd()
                }
            }
            Timer {
                interval: 16
                repeat: true
                running: setRoot.dragging
                onTriggered: setRoot.dragStep()
            }
        }
    }
    }
}
