#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float radius;
    vec4 startColor;
    vec4 endColor;
};

float sdRoundedBox(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - halfSize + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
    vec4 color = mix(startColor, endColor, qt_TexCoord0.x);
    // Interleaved gradient noise of half an 8-bit step. Dark gradients span
    // only a few levels, and without it each level shows as a band.
    float noise = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
    color.rgb += (noise - 0.5) / 255.0 * color.a;

    vec2 halfSize = size * 0.5;
    float d = sdRoundedBox(qt_TexCoord0 * size - halfSize, halfSize, min(radius, min(halfSize.x, halfSize.y)));
    float g = max(length(vec2(dFdx(d), dFdy(d))), 1e-4);
    float coverage = clamp(0.5 - d / g, 0.0, 1.0);
    fragColor = color * coverage * qt_Opacity;
}
