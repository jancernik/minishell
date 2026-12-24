#version 440

// One direction of a separable Gaussian blur. Taps spread with the radius,
// so the blur grows continuously from a sharp image.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 direction;
    float radius;
};

layout(binding = 1) uniform sampler2D source;

const int taps = 16;

void main() {
    vec4 color = texture(source, qt_TexCoord0);
    if (radius < 0.5) {
        fragColor = color * qt_Opacity;
        return;
    }

    float sigma = radius / 2.0;
    float spacing = radius / float(taps);
    vec4 sum = color;
    float total = 1.0;
    for (int i = 1; i <= taps; ++i) {
        float offset = float(i) * spacing;
        float weight = exp(-0.5 * offset * offset / (sigma * sigma));
        vec2 delta = direction * offset;
        sum += (texture(source, qt_TexCoord0 + delta) + texture(source, qt_TexCoord0 - delta)) * weight;
        total += 2.0 * weight;
    }
    fragColor = sum / total * qt_Opacity;
}
