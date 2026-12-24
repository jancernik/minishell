#version 440
#extension GL_GOOGLE_include_directive : enable

// Paints the shell's surfaces on one screen in a single color.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

#include "outline.glsl"

void main() {
    float alpha = coverage(outlineAt(qt_TexCoord0 * size));
    fragColor = vec4(color.rgb * alpha, alpha) * qt_Opacity;
}
