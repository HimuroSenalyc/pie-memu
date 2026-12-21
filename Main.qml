// PieMenu v1.0.1 — 常驻悬浮球 + 原位绽放饼菜单（Endfield 纸白 / 墨黑 / 亮黄）
// 结构：单个 QML 进程（宿主 pie-menu-host），三层 layer-shell 窗口
//   ballWin     : 全屏透明层，只有悬浮球本体矩形接收输入（宿主 setMask → wl_surface input_region）
//   menuWin     : 640×640 overlay 弹层（无遮罩、不全屏），从球心原地绽放饼菜单
//   settingsWin : 340×416 纸白设置面板，右键悬浮球打开
// 交互：左键悬浮球 → 从球位绽放菜单；按住拖动 → 移动（可开贴边吸附）；右键悬浮球 → 设置面板
//       设置面板：球体大小 / 不透明度 / 单击或双击展开 / 贴边吸附 / 记住位置 / 开机自启 / 退出常驻
//       菜单内 左键执行 / 右键·Esc·点环外·鼠标移出弹层 → 收起回到悬浮球
import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

Item {
    id: root

    readonly property string appVersion: "1.0.1"

    // ---- Endfield 字体（子集 TTF：拉丁 / 数字；中文走 Noto Sans CJK SC）----
    FontLoader { id: fReg;  source: "fonts/HarmonyOS_Sans_Regular.ttf" }
    FontLoader { id: fMed;  source: "fonts/HarmonyOS_Sans_Medium.ttf" }
    FontLoader { id: fBold; source: "fonts/HarmonyOS_Sans_Bold.ttf" }

    // ---- 调色板（EndfieldTheme.qml）----
    readonly property color cPaper:   "#FEFDFC"
    readonly property color cInk:     "#313131"
    readonly property color cYellow:  "#FFFA00"
    readonly property color cAccent:  "#FAD41F"
    readonly property color cAmber:   "#F08D36"
    readonly property color cMuted:   "#9ef4f1e8"   // 纸白 62%
    readonly property color cFaint:   "#66f4f1e8"   // 纸白 40%
    readonly property color cInkSoft: "#99313131"   // 墨 60%
    readonly property color cInkFaint:"#66313131"   // 墨 40%

    // ---- 菜单项：最多 8 项。glyph 走 Glyph.qml 矢量字形，cmd 走 sh -c ----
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

    // 点击菜单左上角品牌小牌 → 打开桌面应用启动菜单（KDE Plasma 的 Kickoff / Dashboard）
    // 走 org.kde.PlasmaShell.activateLauncherMenu；按可用工具依次尝试，找不到就静默跳过
    readonly property string launcherCmd: "qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu 2>/dev/null || qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu 2>/dev/null || busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell activateLauncherMenu 2>/dev/null || dbus-send --session --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu"
    property bool brandHover: false

    // ---- 几何（逻辑像素；2.8K@1.5x → 1920x1280 逻辑分辨率）----
    readonly property real innerR: 112
    readonly property real outerR: 240
    readonly property real hubR: 94
    readonly property real gapDeg: 2.4
    readonly property real sceneSize: 640
    readonly property real iconR: 164
    readonly property real labelR: 199
    readonly property real indexR: 131
    // 悬浮球几何（弹层/球都锚 Top|Left，用 margin 定位；默认贴右缘垂直居中）
    // ballDesign 是 ball.frag 里写死的绘制尺寸；ballSize 可变，靠缩放着色器适配
    readonly property real ballDesign: 108
    property real ballSize: 108
    readonly property real ballMarginRight: 12
    // ---- 设置项（由设置面板修改，存 pie-menu/settings.json）----
    property real ballOpacity: 1.0      // 悬浮球不透明度 0.70 / 0.85 / 1.0
    property bool snapEdges: false      // 松手后吸附到最近左右屏幕边缘
    property bool doubleClickOpen: false // true=双击才展开，防误触
    property bool rememberPos: true     // 记住拖动后的位置
    property bool autostartOn: false    // 仅面板显示用，实际状态由 pie-menu.desktop 决定
    property bool snapAnim: false       // 吸附平移动画开关（Behavior enabled）
    property real lastClickTime: 0      // 双击判定
    property bool hasSavedPos: false
    property real savedBallX: 0
    property real savedBallY: 0
    // 设置面板几何
    readonly property int panelW: 340
    readonly property int panelH: 416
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

    // ---- 每个扇区的独立高亮量（hover 平滑淡入淡出；上限 8 项）----
    property real h0: hovered === 0 ? 1 : 0
    property real h1: hovered === 1 ? 1 : 0
    property real h2: hovered === 2 ? 1 : 0
    property real h3: hovered === 3 ? 1 : 0
    property real h4: hovered === 4 ? 1 : 0
    property real h5: hovered === 5 ? 1 : 0
    property real h6: hovered === 6 ? 1 : 0
    property real h7: hovered === 7 ? 1 : 0
    Behavior on h0 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h1 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h2 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h3 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h4 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h5 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h6 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    Behavior on h7 { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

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
        running: root.ballHovered && menuWin !== null && !menuWin.visible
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
            if (!root.closing && root.fired < 0 && root.openT > 0.20 && !menuMouse.containsMouse)
                root.closeMenu()
        }
    }
    NumberAnimation {
        id: sweepAnim
        target: root
        property: "sweepT"
        from: 0
        to: 1
        duration: 560
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: fireAnim
        target: root
        property: "fireT"
        to: 1
        duration: 150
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
                ballOpacity = Math.max(0.3, Math.min(1, o.ballOpacity))
            if (typeof o.snapEdges === "boolean") snapEdges = o.snapEdges
            if (typeof o.doubleClickOpen === "boolean") doubleClickOpen = o.doubleClickOpen
            if (typeof o.rememberPos === "boolean") rememberPos = o.rememberPos
            if (rememberPos && typeof o.ballX === "number" && typeof o.ballY === "number") {
                savedBallX = o.ballX
                savedBallY = o.ballY
                hasSavedPos = true
            }
        } catch (e) {
            console.warn("pie-menu: settings.json 解析失败，使用默认设置:", e)
        }
    }
    function saveSettings() {
        var api = settingsApi()
        if (!api) return
        var o = {
            ballSize: Math.round(ballSize),
            ballOpacity: Math.round(ballOpacity * 100) / 100,
            snapEdges: snapEdges,
            doubleClickOpen: doubleClickOpen,
            rememberPos: rememberPos
        }
        if (rememberPos) {
            o.ballX = Math.round(ballX)
            o.ballY = Math.round(ballY)
        }
        api.save(JSON.stringify(o))
    }
    function setBallSize(s) {
        if (Math.round(ballSize) === s) return
        var d = (ballSize - s) / 2      // 以球心为基准缩放位置
        ballX += d
        ballY += d
        ballSize = s
        clampBall()
        Qt.callLater(root.updateBallMask)
        saveSettings()
    }
    function setBallOpacity(o) {
        ballOpacity = o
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
    function toggleAutostart(v) {
        var api = settingsApi()
        if (api) api.setAutostart(v)
        autostartOn = api ? api.autostartEnabled() : false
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
        lastClickTime = 0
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

    // 设置面板（右键悬浮球打开，替代以前右键直接退出）
    function openSettings() {
        if (!settingsWin || settingsWin.visible) return
        if (menuWin && menuWin.visible) return
        var api = settingsApi()
        autostartOn = api ? api.autostartEnabled() : false
        var bx = ballX + ballSize / 2
        var by = ballY + ballSize / 2
        var x
        if (bx > scrW / 2) x = ballX - panelW - 14
        else x = ballX + ballSize + 14
        settingsX = Math.round(Math.max(12, Math.min(scrW - panelW - 12, x)))
        settingsY = Math.round(Math.max(12, Math.min(scrH - panelH - 12, by - panelH / 2)))
        settingsWin.everActive = false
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
        menuWin.everActive = false
        menuWin.visible = true
        menuWin.requestActivate()
        menuWin.forceBaseFocus()
        ballWin.visible = false
        openAnim.easing.type = Easing.OutCubic
        openAnim.duration = 260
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
        openAnim.duration = 170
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
            // 右键悬浮球 → 打开设置面板（以前右键直接退出；退出移进面板里的按钮）
            onClicked: function (mouse) {
                if (mouse.button === Qt.RightButton) root.openSettings()
            }
        }
    }
    }

    // ================================================================
    // 菜单窗口（640×640 layer-shell overlay，贴右缘垂直居中，仅展开时可见）
    // 不再是全屏遮罩：只覆盖饼菜单所在的小方块，指针移出即收起
    // ================================================================
    Component {
        id: menuComp
    Window {
        id: menuRoot
        width: root.sceneSize
        height: root.sceneSize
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
                root.closeMenu()
            }
        }

        // 定位跟随悬浮球：以球心为弹层中心，贴边时夹回屏内（Top|Left + margin）
        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft
        LayerShell.Window.margins: ({ left: root.menuX, top: root.menuY, right: 0, bottom: 0 })
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.exclusionZone: 0
        LayerShell.Window.scope: "pie-menu"
        // 弹出层用 OnDemand：拿到焦点时可 Esc/1-8/Enter，但不会在全屏范围抢键盘
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
        LayerShell.Window.activateOnShow: true
        LayerShell.Window.wantsToBeOnActiveScreen: true

        function forceBaseFocus() { base.forceActiveFocus() }

        Item {
            id: base
            anchors.fill: parent
            focus: true

            Keys.onPressed: function (event) {
                if (root.fired >= 0) { event.accepted = true; return }
                if (event.key >= Qt.Key_1 && event.key <= Qt.Key_8) {
                    const i = event.key - Qt.Key_1
                    if (i < root.items.length) { root.activate(i); event.accepted = true }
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
                onEntered: leaveTimer.stop()
                // 指针移出立即计时收起（不要等 openT 阈值：开菜单动画期间移出也要能收）
                onExited: {
                    root.brandHover = false
                    if (!root.closing && root.fired < 0)
                        leaveTimer.restart()
                }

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
                    var dx = mouse.x - menuRoot.width / 2
                    var dy = mouse.y - menuRoot.height / 2
                    var d = Math.sqrt(dx * dx + dy * dy)
                    if (d < root.innerR || d > root.outerR) { root.closeMenu(); return }
                    root.activate(root.cellAt(mouse.x, mouse.y))
                }
            }
        }
    }
    }

    // ================================================================
    // 设置面板（右键悬浮球打开；340×416 纸白卡，贴球旁）
    // 改动即时生效并写入 pie-menu/settings.json
    // ================================================================
    Component {
        id: settingsComp
    Window {
        id: setRoot
        width: root.panelW
        height: root.panelH
        visible: false
        color: "transparent"
        flags: Qt.FramelessWindowHint
        title: "PieMenu Settings"

        // 点了别的窗口/桌面 → 自动收起面板（不退出常驻）
        property bool everActive: false
        onActiveChanged: {
            if (active) { everActive = true; return }
            if (everActive && visible) {
                everActive = false
                root.closeSettings()
            }
        }

        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft
        LayerShell.Window.margins: ({ left: root.settingsX, top: root.settingsY, right: 0, bottom: 0 })
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.exclusionZone: 0
        LayerShell.Window.scope: "pie-menu-settings"
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
        LayerShell.Window.activateOnShow: true
        LayerShell.Window.wantsToBeOnActiveScreen: true

        function forceBaseFocus() { setBase.forceActiveFocus() }

        Item {
            id: setBase
            anchors.fill: parent
            focus: true

            Keys.onPressed: function (event) {
                if (event.key === Qt.Key_Escape) {
                    root.closeSettings()
                    event.accepted = true
                }
            }

            // 纸白卡面 + 墨描边 + 顶部亮黄条
            Rectangle {
                anchors.fill: parent
                color: root.cPaper
                border.width: 1
                border.color: root.cInk

                Rectangle {
                    x: 1; y: 1
                    width: parent.width - 2
                    height: 4
                    color: root.cYellow
                }
            }

            Column {
                id: setCol
                x: 16
                y: 16
                width: root.panelW - 32
                spacing: 0

                // ---- 标题栏 ----
                Item {
                    width: setCol.width
                    height: 42

                    Rectangle {
                        x: 0; y: 5
                        width: 8; height: 8
                        color: root.cYellow
                        border.width: 1
                        border.color: root.cInk
                    }
                    Text {
                        x: 16; y: 0
                        text: "PIE MENU"
                        color: root.cInk
                        font.family: fBold.name
                        font.pixelSize: 14
                        font.letterSpacing: 1.8
                    }
                    Text {
                        x: 16; y: 20
                        text: "SETTINGS  //  悬浮球设置"
                        color: root.cInkSoft
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 9
                        font.letterSpacing: 0.8
                    }

                    // 关闭按钮（叉号用两条矩形画，避免 HarmonyOS 子集字体缺 × 字形）
                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        width: 26; height: 26
                        color: closeMouse.containsMouse ? root.cYellow : "transparent"
                        border.width: 1
                        border.color: root.cInk
                        Rectangle {
                            anchors.centerIn: parent
                            width: 12; height: 1.5
                            color: root.cInk
                            rotation: 45
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: 12; height: 1.5
                            color: root.cInk
                            rotation: -45
                        }
                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closeSettings()
                        }
                    }
                }

                Rectangle {
                    width: setCol.width
                    height: 1
                    color: root.cInkFaint
                }

                Item { width: 1; height: 8 }

                // ---- 1. 球体大小 ----
                Item {
                    width: setCol.width
                    height: 46

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text {
                            text: "球体大小"
                            color: "#1c1c1c"
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 13
                            font.bold: true
                        }
                        Text {
                            text: "SIZE"
                            color: root.cInkFaint
                            font.family: fMed.name
                            font.pixelSize: 8
                            font.letterSpacing: 1.4
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: [{ t: "小", v: 84 }, { t: "标准", v: 108 }, { t: "大", v: 132 }]
                            Rectangle {
                                required property var modelData
                                readonly property bool sel: Math.round(root.ballSize) === modelData.v
                                width: 46; height: 26
                                radius: 2
                                color: sel ? root.cYellow : "transparent"
                                border.width: 1
                                border.color: sel ? root.cInk : root.cInkFaint

                                Text {
                                    anchors.centerIn: parent
                                    text: parent.modelData.t
                                    color: parent.sel ? "#111111" : root.cInk
                                    font.family: "Noto Sans CJK SC"
                                    font.pixelSize: 11
                                    font.bold: parent.sel
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setBallSize(parent.modelData.v)
                                }
                            }
                        }
                    }
                }

                // ---- 2. 不透明度 ----
                Item {
                    width: setCol.width
                    height: 46

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text {
                            text: "不透明度"
                            color: "#1c1c1c"
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 13
                            font.bold: true
                        }
                        Text {
                            text: "OPACITY"
                            color: root.cInkFaint
                            font.family: fMed.name
                            font.pixelSize: 8
                            font.letterSpacing: 1.4
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: [{ t: "100%", v: 1.0 }, { t: "85%", v: 0.85 }, { t: "70%", v: 0.7 }]
                            Rectangle {
                                required property var modelData
                                readonly property bool sel: Math.abs(root.ballOpacity - modelData.v) < 0.01
                                width: 46; height: 26
                                radius: 2
                                color: sel ? root.cYellow : "transparent"
                                border.width: 1
                                border.color: sel ? root.cInk : root.cInkFaint

                                Text {
                                    anchors.centerIn: parent
                                    text: parent.modelData.t
                                    color: parent.sel ? "#111111" : root.cInk
                                    font.family: fMed.name
                                    font.pixelSize: 11
                                    font.bold: parent.sel
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setBallOpacity(parent.modelData.v)
                                }
                            }
                        }
                    }
                }

                // ---- 3. 展开方式 ----
                Item {
                    width: setCol.width
                    height: 46

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text {
                            text: "展开方式"
                            color: "#1c1c1c"
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 13
                            font.bold: true
                        }
                        Text {
                            text: "TRIGGER"
                            color: root.cInkFaint
                            font.family: fMed.name
                            font.pixelSize: 8
                            font.letterSpacing: 1.4
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: [{ t: "单击", v: false }, { t: "双击", v: true }]
                            Rectangle {
                                required property var modelData
                                readonly property bool sel: root.doubleClickOpen === modelData.v
                                width: 56; height: 26
                                radius: 2
                                color: sel ? root.cYellow : "transparent"
                                border.width: 1
                                border.color: sel ? root.cInk : root.cInkFaint

                                Text {
                                    anchors.centerIn: parent
                                    text: parent.modelData.t
                                    color: parent.sel ? "#111111" : root.cInk
                                    font.family: "Noto Sans CJK SC"
                                    font.pixelSize: 11
                                    font.bold: parent.sel
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setDoubleClick(parent.modelData.v)
                                }
                            }
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 124
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.doubleClickOpen
                        text: "防误触"
                        color: root.cInkFaint
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 9
                    }
                }

                // ---- 4. 贴边吸附 ----
                Item {
                    width: setCol.width
                    height: 46

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text {
                            text: "贴边吸附"
                            color: "#1c1c1c"
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 13
                            font.bold: true
                        }
                        Text {
                            text: "SNAP TO EDGE"
                            color: root.cInkFaint
                            font.family: fMed.name
                            font.pixelSize: 8
                            font.letterSpacing: 1.4
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 42; height: 22
                        radius: 2
                        color: root.snapEdges ? root.cYellow : "transparent"
                        border.width: 1
                        border.color: root.snapEdges ? root.cInk : root.cInkFaint
                        Rectangle {
                            width: 16; height: 16
                            y: 2
                            x: root.snapEdges ? 24 : 2
                            color: root.cInk
                            Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setSnap(!root.snapEdges)
                        }
                    }
                }

                // ---- 5. 记住位置 ----
                Item {
                    width: setCol.width
                    height: 46

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text {
                            text: "记住位置"
                            color: "#1c1c1c"
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 13
                            font.bold: true
                        }
                        Text {
                            text: "REMEMBER POSITION"
                            color: root.cInkFaint
                            font.family: fMed.name
                            font.pixelSize: 8
                            font.letterSpacing: 1.4
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 42; height: 22
                        radius: 2
                        color: root.rememberPos ? root.cYellow : "transparent"
                        border.width: 1
                        border.color: root.rememberPos ? root.cInk : root.cInkFaint
                        Rectangle {
                            width: 16; height: 16
                            y: 2
                            x: root.rememberPos ? 24 : 2
                            color: root.cInk
                            Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setRemember(!root.rememberPos)
                        }
                    }
                }

                // ---- 6. 开机自启 ----
                Item {
                    width: setCol.width
                    height: 46

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text {
                            text: "开机自启"
                            color: "#1c1c1c"
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 13
                            font.bold: true
                        }
                        Text {
                            text: "AUTOSTART AT LOGIN"
                            color: root.cInkFaint
                            font.family: fMed.name
                            font.pixelSize: 8
                            font.letterSpacing: 1.4
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 42; height: 22
                        radius: 2
                        color: root.autostartOn ? root.cYellow : "transparent"
                        border.width: 1
                        border.color: root.autostartOn ? root.cInk : root.cInkFaint
                        Rectangle {
                            width: 16; height: 16
                            y: 2
                            x: root.autostartOn ? 24 : 2
                            color: root.cInk
                            Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleAutostart(!root.autostartOn)
                        }
                    }
                }

                // ---- 操作提示 ----
                Item {
                    width: setCol.width
                    height: 24
                    Text {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        text: "左键展开  ·  右键设置  ·  按住拖动"
                        color: root.cInkFaint
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 9
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        text: "v" + root.appVersion
                        color: root.cInkFaint
                        font.family: fMed.name
                        font.pixelSize: 9
                        font.letterSpacing: 0.6
                    }
                }

                // ---- 底部按钮 ----
                Row {
                    width: setCol.width
                    height: 32
                    spacing: 8

                    Rectangle {
                        width: 100
                        height: 32
                        radius: 2
                        color: resetMouse.containsMouse ? "#14000000" : "transparent"
                        border.width: 1
                        border.color: root.cInkFaint
                        Text {
                            anchors.centerIn: parent
                            text: "恢复默认"
                            color: root.cInk
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 11
                        }
                        MouseArea {
                            id: resetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.resetDefaults()
                        }
                    }

                    Rectangle {
                        width: 200
                        height: 32
                        radius: 2
                        color: quitMouse.containsMouse ? "#414141" : root.cInk
                        border.width: 1
                        border.color: root.cInk
                        Text {
                            anchors.centerIn: parent
                            text: "退出常驻  //  QUIT"
                            color: root.cYellow
                            font.family: fBold.name
                            font.pixelSize: 10
                            font.letterSpacing: 1.2
                        }
                        MouseArea {
                            id: quitMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Qt.quit()
                        }
                    }
                }
            }
        }
    }
    }
}
