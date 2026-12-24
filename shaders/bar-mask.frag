#version 440
#extension GL_GOOGLE_include_directive : enable

// Hides the bar's content where a surface above it is painted.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;

#include "outline.glsl"

void main() {
    float alpha = coverage(outlineAt(qt_TexCoord0 * size));
    fragColor = texture(source, qt_TexCoord0) * (1.0 - alpha) * qt_Opacity;
}
