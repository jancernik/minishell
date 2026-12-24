#version 440
#extension GL_GOOGLE_include_directive : enable

// Cuts a panel's content to the panel's frame while it moves.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;   // this item
    vec4 frame;  // (centerX, centerY, halfW, halfH) of the frame in this item
    vec4 radii;
};

#include "rounded-box.glsl"

void main() {
    float d = sdRoundedBox(qt_TexCoord0 * size - frame.xy, frame.zw, radii);
    fragColor = texture(source, qt_TexCoord0) * coverage(d) * qt_Opacity;
}
