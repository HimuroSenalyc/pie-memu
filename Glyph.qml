// PieMenu v4 — 墨色矢量图标（32×32 网格，路径取自 HyprEndfield EfGlyph 思路 + 自绘补充）
// 纯 Shape/PathSvg，零位图、零外部图标主题依赖
import QtQuick
import QtQuick.Shapes

Item {
    id: root
    property string kind: ""
    property color ink: "#313131"

    function box(x, y, w, h) {
        return "M" + x + " " + y + "h" + w + "v" + h + "h" + (-w) + "Z"
    }
    function roundBox(x, y, w, h, r) {
        return "M" + (x + r) + " " + y + "h" + (w - 2 * r) + "a" + r + " " + r + " 0 0 1 " + r + " " + r
                + "v" + (h - 2 * r) + "a" + r + " " + r + " 0 0 1 " + (-r) + " " + r
                + "h" + (2 * r - w) + "a" + r + " " + r + " 0 0 1 " + (-r) + " " + (-r)
                + "v" + (2 * r - h) + "a" + r + " " + r + " 0 0 1 " + r + " " + (-r) + "Z"
    }
    function circle(cx, cy, r) {
        return "M" + (cx - r) + " " + cy + "a" + r + " " + r + " 0 1 0 " + (2 * r) + " 0a" + r + " " + r + " 0 1 0 " + (-2 * r) + " 0Z"
    }

    function silhouette() {
        switch (kind) {
        case "terminal":
            // 外框 + >_ 提示符（奇偶填充：外框挖空，内部字符再填实）
            return roundBox(2, 5, 28, 22, 2) + box(5, 8, 22, 16)
                    + "M8 12L13 16L8 20V18L10.6 16L8 14Z" + box(15, 18.5, 7, 2)
        case "files":
            // 文件夹
            return "M2 6h10l3 3h15v17H2Z" + box(5, 12, 22, 11)
        case "edit":
            // 钢笔 + 基线
            return "M22 4l6 6L12.5 25.5L5.2 26.8L6.5 19.5Z" + box(4, 28.5, 24, 2)
        case "browser":
            // 罗盘：外环 + 指针
            return circle(16, 16, 13) + circle(16, 16, 10.4) + "M16 7.5L20 16L16 24.5L12 16Z"
        case "media":
            // 圆环 + 播放三角
            return circle(16, 16, 13) + circle(16, 16, 10.4) + "M13 10.5L23.5 16L13 21.5Z"
        case "calc":
            // 计算器：屏幕 + 四键
            return roundBox(6, 2, 20, 28, 3) + box(9.5, 6, 13, 7)
                    + box(10, 17, 3.5, 3.5) + box(18.5, 17, 3.5, 3.5)
                    + box(10, 23, 3.5, 3.5) + box(18.5, 23, 3.5, 3.5)
        case "settings":
            // 芯片式系统图标（EfGlyph "system"）
            var p = box(7, 7, 18, 18) + box(12, 12, 8, 8)
            ;[9, 19].forEach(function (v) {
                p += box(v, 1, 4, 5) + box(v, 26, 4, 5) + box(1, v, 5, 4) + box(26, v, 5, 4)
            })
            return p
        case "capture":
            // 取景四角 + 中心点
            return "M3 12V3h9v3H6v6Z" + "M29 12V3h-9v3h6v6Z"
                    + "M3 20v9h9v-3H6v-6Z" + "M29 20v9h-9v-3h6v-6Z"
                    + circle(16, 16, 3.6)
        default:
            return circle(16, 16, 11) + circle(16, 16, 8.6)
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: root.ink
            strokeColor: "transparent"
            PathSvg { path: root.silhouette() }
        }
    }
}
