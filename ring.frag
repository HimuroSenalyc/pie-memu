#version 440
// PieMenu v4 — Endfield 纸白 + 墨黑 + 亮黄 径向启动器（单 fragment shader，GPU 过程化绘制）
// 视觉取自工作区 endfield-launcher / HyprEndfield 的实机素材：
//   - tile-face.svg：米白卡面 + 3.3px 横向微扫描线 + 左上亮右下暗渐变
//   - card-*-face.png：墨色描边、外沿 45° 斜纹带
//   - 警示带 / 刻度环：亮黄 #FFFA00 与 #FAD41F、琥珀 #F08D36
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uSize;       // logical px, square
    float uCount;     // sector count (<= 8)
    float uOpen;      // 0..1 open progress
    float uSweep;     // 0..1 boot sweep progress
    float uHoverIdx;
    float uFired;     // fired sector index, -1 = none
    float uFire;      // 0..1 confirm flash
    vec4 uHlA;        // highlight amounts for sectors 0..3
    vec4 uHlB;        // highlight amounts for sectors 4..7
    float uInner;
    float uOuter;
    float uGap;       // radians, full gap between sectors
    float uHub;       // hub radius
    vec4 uHlC;        // highlight amounts for sectors 8..11（v1.2 菜单项上限 12）
    vec3 uCA;         // 主题主色
    vec3 uCB;         // 主题辅色
    vec3 uCC;         // 主题第三色
} ubuf;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

// Endfield palette (EndfieldTheme.qml + 素材取色)
const vec3 PAPER_HI = vec3(0.996, 0.995, 0.988); // #FEFDFC
const vec3 PAPER_LO = vec3(0.933, 0.929, 0.910); // #EEEDE8
const vec3 INK      = vec3(0.192, 0.192, 0.192); // #313131
const vec3 INK_D    = vec3(0.075, 0.075, 0.075);

float hlAt(float idx) {
    if (idx < 0.5) return ubuf.uHlA.x;
    if (idx < 1.5) return ubuf.uHlA.y;
    if (idx < 2.5) return ubuf.uHlA.z;
    if (idx < 3.5) return ubuf.uHlA.w;
    if (idx < 4.5) return ubuf.uHlB.x;
    if (idx < 5.5) return ubuf.uHlB.y;
    if (idx < 6.5) return ubuf.uHlB.z;
    if (idx < 7.5) return ubuf.uHlB.w;
    if (idx < 8.5) return ubuf.uHlC.x;
    if (idx < 9.5) return ubuf.uHlC.y;
    if (idx < 10.5) return ubuf.uHlC.z;
    if (idx < 11.5) return ubuf.uHlC.w;
    return 0.0;
}

float angDiff(float a, float b) {
    return mod(a - b + PI, TAU) - PI;
}

float easeOutCubic(float x) {
    float t = clamp(x, 0.0, 1.0);
    float u = 1.0 - t;
    return 1.0 - u * u * u;
}

vec4 blendOver(vec4 dst, vec3 c, float a) {
    a = clamp(a, 0.0, 1.0);
    if (a <= 0.0001) return dst;
    float outA = a + dst.a * (1.0 - a);
    vec3 outC = (c * a + dst.rgb * dst.a * (1.0 - a)) / max(outA, 1e-5);
    return vec4(outC, outA);
}

float lineBand(float x, float center, float halfW, float aa) {
    return 1.0 - smoothstep(halfW - aa, halfW + aa, abs(x - center));
}

float sdRoundBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * ubuf.uSize;

    float open = clamp(ubuf.uOpen, 0.0, 1.0);
    if (open < 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float eo = easeOutCubic(open);
    float vis = smoothstep(0.0, 0.50, open);
    float scl = mix(0.84, 1.0, eo);
    vec2 ps = p / scl;
    float r = length(ps);
    float a = atan(ps.x, -ps.y);
    if (a < 0.0) a += TAU;

    float N = max(ubuf.uCount, 1.0);
    float seg = TAU / N;
    float idx = clamp(floor(a / seg), 0.0, N - 1.0);
    float mid = (idx + 0.5) * seg;
    float dA = abs(angDiff(a, mid));
    float hl = clamp(hlAt(idx), 0.0, 1.0);
    float fire = (abs(idx - ubuf.uFired) < 0.5) ? clamp(ubuf.uFire, 0.0, 1.0) : 0.0;
    float R = ubuf.uOuter;
    float rIn = ubuf.uInner;
    float aa = 1.2;

    vec4 res = vec4(0.0, 0.0, 0.0, 0.0);

    // ---------- soft light + warm glow behind hovered / fired sector ----------
    {
        float halo = smoothstep(rIn - 24.0, rIn - 6.0, r)
                   * (1.0 - smoothstep(R - 2.0, R + 16.0, r));
        res = blendOver(res, vec3(1.0, 0.97, 0.90), halo * 0.085 * vis);

        float g = exp(-pow(dA / (0.52 * seg), 2.0));
        float gb = smoothstep(rIn - 30.0, rIn - 4.0, r)
                 * (1.0 - smoothstep(R + 4.0, R + 56.0, r));
        res = blendOver(res, ubuf.uCA, g * gb * (hl * 0.22 + fire * 0.30) * vis);
    }

    // ---------- outer gauge: amber rings, 5°/15° ticks, yellow arc indicators ----------
    {
        float gauge = smoothstep(0.35, 0.90, open);

        // thin amber hairline just outside the ring
        float ringA = lineBand(r, R + 15.0, 0.6, aa);
        res = blendOver(res, ubuf.uCC, ringA * 0.60 * gauge);

        // minor ticks every 5deg
        float deg = a * 180.0 / PI;
        float d5 = abs(fract(deg / 5.0 + 0.5) - 0.5) * 5.0 * (PI / 180.0) * r;
        float tick = (1.0 - smoothstep(0.45, 1.05, d5))
                   * smoothstep(R + 21.0, R + 22.0, r) * (1.0 - smoothstep(R + 28.0, R + 29.0, r));
        res = blendOver(res, PAPER_HI, tick * 0.22 * gauge);

        // major ticks every 15deg
        float d15 = abs(fract(deg / 15.0 + 0.5) - 0.5) * 15.0 * (PI / 180.0) * r;
        float tickB = (1.0 - smoothstep(0.55, 1.15, d15))
                    * smoothstep(R + 21.0, R + 22.0, r) * (1.0 - smoothstep(R + 34.0, R + 35.0, r));
        res = blendOver(res, ubuf.uCB, tickB * 0.55 * gauge);

        // per-sector arc indicator (idle: dim yellow, hover: thick bright yellow)
        float arcW = mix(4.2, 6.8, hl);
        float arcR = R + 46.0;
        float arc = (1.0 - smoothstep(arcW * 0.5 - 0.6, arcW * 0.5 + 0.6, abs(r - arcR)))
                  * (1.0 - smoothstep(0.285 * seg * r - 1.0, 0.285 * seg * r + 1.0, dA * r));
        res = blendOver(res, mix(ubuf.uCB, ubuf.uCA, hl), arc * mix(0.55, 1.0, hl) * smoothstep(0.5, 0.95, open));

        // hover marker: yellow wedge pointing inward at the hovered sector
        if (hl > 0.01) {
            float rad = r - (R + 58.0);
            if (rad > 0.0 && rad < 13.0) {
                float halfW = rad * 0.62;
                float tri = 1.0 - smoothstep(halfW - 0.8, halfW + 0.8, dA * r);
                tri *= smoothstep(0.0, 1.2, rad) * (1.0 - smoothstep(11.5, 13.0, rad));
                res = blendOver(res, ubuf.uCA, tri * hl * gauge);
            }
        }
    }

    // ---------- paper-white sectors (rounded annular cards) ----------
    {
        float boom = 1.0 + 0.030 * hl + 0.022 * fire;
        float rMid = (rIn + R) * 0.5;
        float ht = (R - rIn) * 0.5;
        float ha = rMid * (seg - ubuf.uGap) * 0.5;
        // 极坐标局部化：y 取中径弧长（恒定角度间隔，避免内外半径处缝隙畸变）
        vec2 q = vec2(r - rMid, angDiff(a, mid) * rMid) / boom;
        float d = sdRoundBox(q, vec2(ht, ha), 12.0) * boom;
        float inside = 1.0 - smoothstep(-aa, aa, d);

        if (inside > 0.001) {
            float topL = clamp(0.5 - 0.5 * p.y / (R * 1.05), 0.0, 1.0);
            vec3 col = mix(PAPER_LO, PAPER_HI, clamp(0.38 + 0.62 * topL, 0.0, 1.0));
            col *= mix(0.935, 1.0, hl);

            // horizontal micro scanlines (tile-face.svg: 1px @2.6% every 3.3px)
            float scan = step(0.80, fract(p.y / 3.3));
            col *= 1.0 - 0.038 * scan;

            // diagonal hatch along the outer rim (card face texture)
            float rim = smoothstep(R - 27.0, R - 19.0, r);
            float hatch = step(0.52, fract((p.x + p.y) / 5.5));
            col *= 1.0 - 0.070 * hatch * rim;

            // hovered: yellow/black hazard band on the outer rim
            float bandIn = smoothstep(R - 16.5, R - 14.8, r);
            if (bandIn > 0.001 && hl > 0.001) {
                float stripe = step(0.5, fract((p.x - p.y) / 7.5));
                vec3 haz = mix(ubuf.uCA, INK_D, stripe * 0.94);
                col = mix(col, haz, bandIn * hl);
            }

            // fired: whole card floods yellow
            col = mix(col, ubuf.uCA, fire);

            // ink border (~1.8px)
            float core = 1.0 - smoothstep(-aa, aa, d + 1.8);
            col = mix(col, INK, clamp(inside - core, 0.0, 1.0) * 0.94);

            res = blendOver(res, col, inside * vis * 0.99);
        }
    }

    // ---------- paper-white hub disc (ink dial, contour lines, yellow ring) ----------
    {
        float RR = ubuf.uHub;
        float hubVis = smoothstep(0.20, 0.60, open);
        if (hubVis > 0.001) {
            float anyF = (ubuf.uFired > -0.5) ? clamp(ubuf.uFire * 4.0, 0.0, 1.0) : 0.0;

            // yellow outer ring + paper hairline
            res = blendOver(res, mix(ubuf.uCB, ubuf.uCA, 0.65), lineBand(r, RR + 7.0, 1.35, aa) * 0.92 * hubVis);
            res = blendOver(res, PAPER_HI, lineBand(r, RR + 12.0, 0.5, aa) * 0.26 * hubVis);

            float hs = mix(0.90, 1.0, easeOutCubic(hubVis));
            float rh = r / hs;
            float dh = rh - RR;
            float inside = 1.0 - smoothstep(-aa, aa, dh);
            if (inside > 0.001) {
                float topL = clamp(0.5 - 0.5 * p.y / (RR * 1.1), 0.0, 1.0);
                vec3 col = mix(PAPER_LO, PAPER_HI, 0.35 + 0.65 * topL);

                // faint topographic contours (Endfield logo motif)
                float cr = rh + 5.0 * sin(a * 3.0 + rh * 0.045) + 2.5 * sin(a * 5.0 - rh * 0.07);
                float cc = abs(fract(cr / 9.5) - 0.5);
                float contour = 1.0 - smoothstep(0.030, 0.080, cc);
                col = mix(col, INK, contour * 0.055);

                // ink dial ticks inside hub rim
                float deg = a * 180.0 / PI;
                float d5 = abs(fract(deg / 5.0 + 0.5) - 0.5) * 5.0 * (PI / 180.0) * rh;
                float d15 = abs(fract(deg / 15.0 + 0.5) - 0.5) * 15.0 * (PI / 180.0) * rh;
                float t1 = (1.0 - smoothstep(0.45, 1.0, d5))
                         * smoothstep(RR - 15.0, RR - 14.0, rh) * (1.0 - smoothstep(RR - 9.0, RR - 8.0, rh));
                float t2 = (1.0 - smoothstep(0.55, 1.1, d15))
                         * smoothstep(RR - 17.5, RR - 16.5, rh) * (1.0 - smoothstep(RR - 9.0, RR - 8.0, rh));
                col = mix(col, INK, clamp(t1 * 0.28 + t2 * 0.52, 0.0, 1.0));

                // fired: hub floods yellow
                col = mix(col, ubuf.uCA, anyF * 0.96);

                // ink border (~2.2px)
                float core = 1.0 - smoothstep(-aa, aa, dh + 2.2);
                col = mix(col, INK, clamp(inside - core, 0.0, 1.0) * 0.95);

                res = blendOver(res, col, inside * hubVis);
            }
        }
    }

    // ---------- one-shot boot sweep ----------
    if (ubuf.uSweep > 0.001 && ubuf.uSweep < 0.999) {
        float sA = ubuf.uSweep * TAU;
        float fade = 1.0 - smoothstep(0.80, 1.0, ubuf.uSweep);
        float ringRad = smoothstep(rIn - aa, rIn + aa, r)
                      * (1.0 - smoothstep(R - aa, R + aa, r));
        if (ringRad > 0.001) {
            float dAng = angDiff(a, sA);
            float lead = (1.0 - smoothstep(0.8, 2.0, abs(dAng) * r)) * ringRad;
            float trailAng = mod(sA - a, TAU);
            float trail = (trailAng < 0.9 ? pow(1.0 - trailAng / 0.9, 2.0) : 0.0) * ringRad;
            res = blendOver(res, ubuf.uCA, trail * 0.28 * fade);
            res = blendOver(res, vec3(1.0, 0.98, 0.55), lead * 0.80 * fade);
        }
    }

    fragColor = vec4(res.rgb * res.a, res.a) * ubuf.qt_Opacity;
}
