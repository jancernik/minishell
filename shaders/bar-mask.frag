#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 sceneSize;
    float smoothing;
    vec4 screenRadii;
    float screenBleed;
    int shapeCount;
    vec4 box0; vec4 radii0; vec4 warp0;
    vec4 box1; vec4 radii1; vec4 warp1;
    vec4 box2; vec4 radii2; vec4 warp2;
    vec4 box3; vec4 radii3; vec4 warp3;
    vec4 box4; vec4 radii4; vec4 warp4;
    vec4 box5; vec4 radii5; vec4 warp5;
    vec4 box6; vec4 radii6; vec4 warp6;
    vec4 box7; vec4 radii7; vec4 warp7;
    float edge0; float edge1; float edge2; float edge3;
    float edge4; float edge5; float edge6; float edge7;
    // Per shape: (bulge vector in pixels, join radius scale, unused).
    vec4 flow0; vec4 flow1; vec4 flow2; vec4 flow3;
    vec4 flow4; vec4 flow5; vec4 flow6; vec4 flow7;
};

layout(binding = 1) uniform sampler2D source;

float sdRoundedBox(vec2 p, vec2 halfSize, vec4 r) {
    r.xy = (p.y > 0.0) ? r.wz : r.xy;
    r.x = (p.x > 0.0) ? r.y : r.x;
    r.x = min(r.x, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + r.x;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

float smin(float a, float b, float k) {
    if (k <= 0.0)
        return min(a, b);
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

// Bows the two faces across `axis` outward by up to `amount` pixels, most at
// the middle of each face and none at its ends. Only the along-axis coordinate
// moves, so the side faces stay where they are.
vec2 bow(vec2 p, vec2 halfSize, vec2 axis, float amount) {
    vec2 across = vec2(-axis.y, axis.x);
    float halfAlong = dot(abs(axis), halfSize);
    float halfAcross = dot(abs(across), halfSize);
    float along = dot(p, axis);
    float c = clamp(dot(p, across) / halfAcross, -1.0, 1.0);
    float profile = (1.0 - c * c) * (1.0 - c * c);
    float depth = clamp(abs(along) / halfAlong, 0.0, 1.0);
    return p - axis * sign(along) * amount * profile * depth;
}

float shapeDist(vec2 p, vec4 box, vec4 radii, vec4 warp, vec4 flow) {
    float spread = max(warp.w, 0.01);
    float bulge = length(flow.xy);
    // The largest stretch is the inverse of the inverse matrix's smallest
    // eigenvalue. A stretch that does not keep its area needs it.
    float inverseMean = (warp.x + warp.z) * 0.5;
    float inverseSpread = length(vec2((warp.x - warp.z) * 0.5, warp.y));
    float grow = max(1.0 / max(inverseMean - inverseSpread, 0.01), 1.0 / spread);
    vec2 reach = (box.zw + vec2(smoothing * flow.z + bulge + 2.0) / spread) * grow;
    vec2 delta = p - box.xy;
    if (abs(delta.x) > reach.x || abs(delta.y) > reach.y)
        return 1e9;
    mat2 inverseDeform = mat2(warp.x, warp.y, warp.y, warp.z);
    vec2 local = inverseDeform * delta;
    if (bulge > 0.01)
        local = bow(local, box.zw, flow.xy / bulge, bulge);
    return sdRoundedBox(local, box.zw, radii) * warp.w;
}

void addShape(vec2 p, vec4 box, vec4 radii, vec4 warp, vec4 flow, float edgeRadius,
        float dEdge, inout float merged, inout float joined) {
    float d = shapeDist(p, box, radii, warp, flow);
    merged = smin(merged, d, smoothing * flow.z);
    if (edgeRadius <= 0.0)
        return;
    float k = min(edgeRadius * flow.z, min(box.z, box.w) * 2.0);
    joined = min(joined, smin(d, dEdge, k));
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 screenHalf = sceneSize * 0.5;
    float dEdge = -sdRoundedBox(p - screenHalf, screenHalf, vec4(0.0));
    float merged = 1e9;
    float joined = 1e9;

    if (shapeCount > 0) addShape(p, box0, radii0, warp0, flow0, edge0, dEdge, merged, joined);
    if (shapeCount > 1) addShape(p, box1, radii1, warp1, flow1, edge1, dEdge, merged, joined);
    if (shapeCount > 2) addShape(p, box2, radii2, warp2, flow2, edge2, dEdge, merged, joined);
    if (shapeCount > 3) addShape(p, box3, radii3, warp3, flow3, edge3, dEdge, merged, joined);
    if (shapeCount > 4) addShape(p, box4, radii4, warp4, flow4, edge4, dEdge, merged, joined);
    if (shapeCount > 5) addShape(p, box5, radii5, warp5, flow5, edge5, dEdge, merged, joined);
    if (shapeCount > 6) addShape(p, box6, radii6, warp6, flow6, edge6, dEdge, merged, joined);
    if (shapeCount > 7) addShape(p, box7, radii7, warp7, flow7, edge7, dEdge, merged, joined);

    float d = max(min(merged, joined),
        sdRoundedBox(p - screenHalf, screenHalf, screenRadii) - screenBleed);
    float g = min(length(vec2(dFdx(d), dFdy(d))), 2.0);
    float alpha = clamp(0.5 - d / max(g, 1e-4), 0.0, 1.0);
    fragColor = texture(source, qt_TexCoord0) * (1.0 - alpha) * qt_Opacity;
}
