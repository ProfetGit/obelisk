#version 440
// Generated wallpapers. mode 0 = silk (domain-warped flow), 1 = aurora curtains,
// 2 = contour lines. Dark by design; colA/colB tint, base is the floor colour.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float mode;
    float seed;
    vec2 res;
    vec4 colA;
    vec4 colB;
    vec4 base;
};

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// Better spread for sparse things like stars (no grid pattern).
float hash2(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x),
               mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    mat2 r = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 5; i++) {
        v += a * noise(p);
        p = r * p * 2.02 + 17.1;
        a *= 0.5;
    }
    return v;
}

vec3 silk(vec2 p, float t) {
    vec2 s = p * 0.42;
    vec2 q = vec2(fbm(s + vec2(0.0, t * 0.020)), fbm(s + vec2(5.2, 1.3) - t * 0.016));
    vec2 r = vec2(fbm(s + 2.2 * q + vec2(1.7, 9.2) + t * 0.012), fbm(s + 2.2 * q + vec2(8.3, 2.8) - t * 0.010));
    float f = fbm(s + 2.0 * r);
    // Folded-fabric highlights: thin bright ridges riding the warped field.
    float folds = 0.5 + 0.5 * sin(f * 10.0 + r.x * 5.0);
    vec3 c = mix(base.rgb, colB.rgb, smoothstep(0.15, 0.95, f));
    c += colA.rgb * pow(folds, 8.0) * smoothstep(0.3, 0.85, f) * 0.32;
    c += colA.rgb * pow(smoothstep(0.55, 1.0, f), 2.0) * 0.12;
    return c;
}

vec3 aurora(vec2 p, vec2 uv, float t) {
    vec3 c = base.rgb + colB.rgb * 0.06 * smoothstep(0.2, 1.0, uv.y);
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float x = p.x * (0.55 + fi * 0.2) + fi * 3.1;
        float wave = fbm(vec2(x * 0.6, t * 0.035 + fi * 4.0));
        float edge = 0.30 + fi * 0.13 + (wave - 0.5) * 0.45;
        float y = edge - uv.y;                       // > 0 above the curtain's lower edge
        float fold = 0.5 + 0.5 * sin(x * 2.3 + wave * 6.0 + t * 0.06);
        float streak = 0.35 + pow(fbm(vec2(x * 10.0 + wave * 3.0, fi * 7.0 + t * 0.05)), 1.5) * 1.6;
        // Soft lower hem (no hard horizon), quick bright fall-off, long faint tail.
        float hem = smoothstep(-0.045, 0.015, y);
        float yy = max(y, 0.0);
        float shape = hem * (exp(-yy * 14.0) * 0.7 + exp(-yy * 3.5) * 0.2);
        vec3 tint = mix(colA.rgb, colB.rgb, clamp(yy * 3.0 + fi * 0.3, 0.0, 1.0));
        c += tint * shape * streak * fold * (0.9 - fi * 0.28);
    }
    vec2 g = floor(uv * res);
    float s = step(0.9993, hash2(g + seed * 17.0));
    c += s * (0.22 + 0.2 * sin(t * 0.7 + hash2(g.yx) * 40.0)) * smoothstep(0.6, 0.0, uv.y);
    return c;
}

vec3 contours(vec2 p, float t) {
    float f = fbm(p * 0.7 + vec2(t * 0.010, -t * 0.007)) + 0.3 * fbm(p * 1.8 - t * 0.008);
    float lines = f * 16.0;
    float w = fwidth(lines);
    float d = abs(fract(lines - 0.5) - 0.5);       // 0 on a line
    float l = 1.0 - smoothstep(0.0, w * 1.2, d);
    float major = abs(mod(floor(lines + 0.5), 5.0)) < 0.5 ? 1.0 : 0.0;
    vec3 c = base.rgb + colB.rgb * smoothstep(0.25, 1.05, f) * 0.45;
    c += mix(colB.rgb, colA.rgb, smoothstep(0.35, 1.0, f)) * l * (0.22 + 0.3 * major);
    return c;
}

void main() {
    vec2 uv = qt_TexCoord0;
    float aspect = res.x / max(res.y, 1.0);
    vec2 p = vec2(uv.x * aspect, uv.y) * 2.2 + seed;
    float t = time;

    vec3 c;
    if (mode < 0.5) c = silk(p, t);
    else if (mode < 1.5) c = aurora(p, uv, t);
    else c = contours(p, t);

    // Gentle vignette, then dither so dark gradients don't band.
    vec2 d = uv - 0.5;
    c *= 1.0 - dot(d, d) * 0.55;
    c += (hash(uv * res + fract(t)) - 0.5) / 255.0;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
