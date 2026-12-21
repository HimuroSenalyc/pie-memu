#version 440
// PieMenu v5 — 悬浮球（Endfield 纸白盘 + 墨边 + 琥珀/亮黄环 + hover 黄黑警示带）
// 104×104? 实际 108×108 逻辑像素窗口内过程化绘制，纯 GPU，静止零动画
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uSize;     // 窗口逻辑尺寸（正方形）
    float uHover;   // 0..1 悬停进度
    float uPress;   // 0..1 按下进度（按压泛黄）
    float uSpin;    // 0..TAU 悬停时警示带 / 小饼图缓转相位
} ubuf;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

// Endfield palette（与 Main.qml / ring.frag 一致）
const vec3 PAPER_HI = vec3(0.996, 0.995, 0.988); // #FEFDFC
const vec3 PAPER_LO = vec3(0.933, 0.929, 0.910); // #EEEDE8
const vec3 INK      = vec3(0.192, 0.192, 0.192); // #313131
const vec3 INK_D    = vec3(0.075, 0.075, 0.075);
const vec3 YELLOW   = vec3(1.000, 0.980, 0.000); // #FFFA00
const vec3 ACCENT   = vec3(0.980, 0.831, 0.122); // #FAD41F

// 预乘 alpha 叠加：dst 已是预乘颜色
vec4 over(vec4 dst, vec3 c, float a) {
    a = clamp(a, 0.0, 1.0);
    return vec4(c * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a));
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * ubuf.uSize;
    float r = length(p);
    float hover = clamp(ubuf.uHover, 0.0, 1.0);
    float press = clamp(ubuf.uPress, 0.0, 1.0);
    float spin = ubuf.uSpin;

    vec4 col = vec4(0.0);

    // 1. 投影（让纸白球在亮壁纸上也有边界）
    float shadow = (1.0 - smoothstep(37.0, 53.0, r)) * (0.26 + 0.10 * hover);
    col = over(col, INK_D, shadow);

    // 2. hover 亮黄外发光
    float glow = exp(-pow((r - 41.5) / 6.0, 2.0));
    col = over(col, YELLOW, glow * 0.42 * hover);

    // 3. hover 外沿：黄黑 45° 警示斜纹带（旋转相位 spin）
    float band = smoothstep(39.6, 40.4, r) * (1.0 - smoothstep(45.4, 46.2, r));
    float ph = fract((p.x + p.y) / 8.0 + spin * 0.45);
    float yel = step(0.5, ph);
    col = over(col, mix(INK_D, YELLOW, yel), band * hover);

    // 4. 常驻外细环：琥珀 → hover 变亮黄
    float ring = smoothstep(35.9, 36.5, r) * (1.0 - smoothstep(38.0, 38.6, r));
    col = over(col, mix(ACCENT, YELLOW, hover), ring);

    // 5. 纸白盘面（左上亮右下暗 + 横向微扫描线；按压泛黄）
    float disc = 1.0 - smoothstep(32.4, 33.2, r);
    float lum = clamp(0.5 - (p.x + p.y) / (33.0 * 4.5), 0.0, 1.0);
    vec3 paper = mix(PAPER_LO, PAPER_HI, lum);
    float scan = step(0.78, fract(p.y / 4.0 + 0.5));
    paper = mix(paper, INK, 0.045 * scan);
    paper = mix(paper, YELLOW, press * 0.92);
    col = over(col, paper, disc);

    // 6. 墨色描边（落在纸白盘沿上）
    float inkB = smoothstep(31.4, 32.2, r) * (1.0 - smoothstep(33.4, 34.2, r));
    col = over(col, INK, inkB);

    // 7. 中心小饼图：8 个墨色扇块（hover 时随 spin 缓转）
    float ang = atan(p.y, p.x) + PI + spin * 0.30 * hover;
    float seg = TAU / 8.0;
    float ad = abs(mod(ang, seg) - seg * 0.5);
    float aaA = 0.9 / max(r, 5.0);
    float inA = 1.0 - smoothstep(0.292 - aaA, 0.292 + aaA, ad);
    float inR = smoothstep(12.2, 13.0, r) * (1.0 - smoothstep(22.6, 23.4, r));
    col = over(col, INK, inA * inR);

    // 8. 中心亮黄菱形（墨边）
    float q1 = abs(p.x) + abs(p.y);
    float dmOuter = 1.0 - smoothstep(5.8, 6.7, q1);
    float dmInner = 1.0 - smoothstep(4.1, 5.0, q1);
    col = over(col, INK, dmOuter);
    col = over(col, YELLOW, dmInner);

    fragColor = col * ubuf.qt_Opacity;
}
