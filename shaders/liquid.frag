#version 440

// Draws the shell surfaces as rounded-rectangle signed distance fields, combined
// with a circular smooth union so neighbors fuse and separate.
//
// The screen edge takes part twice and draws nothing of its own. The region
// just outside the display joins the union, so a shape reaching an edge grows a
// concave fillet into it. That region's own body is off-screen, so no frame is
// ever visible. The rounded display rectangle then clips the result, so chrome
// never spills into the rounded corners and a shape sitting in a corner takes
// the display's own radius.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 color;
    float smoothing;
    vec4 screenRadii;
    float screenBleed;
    int shapeCount;
    // Per shape: box = (centerX, centerY, halfW, halfH),
    // radii = (topLeft, topRight, bottomRight, bottomLeft),
    // warp = (inverse deform m00, m01, m11, distance correction).
    vec4 box0; vec4 radii0; vec4 warp0;
    vec4 box1; vec4 radii1; vec4 warp1;
    vec4 box2; vec4 radii2; vec4 warp2;
    vec4 box3; vec4 radii3; vec4 warp3;
    vec4 box4; vec4 radii4; vec4 warp4;
    vec4 box5; vec4 radii5; vec4 warp5;
    vec4 box6; vec4 radii6; vec4 warp6;
    vec4 box7; vec4 radii7; vec4 warp7;
    // Per shape: the radius it joins a screen edge at, or 0 to opt out because
    // that corner is drawn as geometry beneath the field instead.
    float edge0; float edge1; float edge2; float edge3;
    float edge4; float edge5; float edge6; float edge7;
    // Per shape: (bulge vector in pixels, join radius scale, unused).
    vec4 flow0; vec4 flow1; vec4 flow2; vec4 flow3;
    vec4 flow4; vec4 flow5; vec4 flow6; vec4 flow7;
};

float sdRoundedBox(vec2 p, vec2 halfSize, vec4 r) {
    // r = (topLeft, topRight, bottomRight, bottomLeft)
    r.xy = (p.y > 0.0) ? r.wz : r.xy;
    r.x = (p.x > 0.0) ? r.y : r.x;
    r.x = min(r.x, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + r.x;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

// Circular smooth union. The join is a true arc of radius exactly k, tangent to
// both surfaces: for two surfaces meeting at a right angle the zero set solves
// (k - a)^2 + (k - b)^2 = k^2. So k is the fillet radius in pixels, directly
// comparable with any drawn corner radius. It departs from min() only where
// both distances are below k, which keeps shapes independent until they are
// genuinely close.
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
    vec2 center = box.xy;
    // A join never reaches further than its radius past a shape, so farther
    // pixels are rejected early. The box is its resting size while delta is in
    // screen space, so both the reach and the distance are widened by the
    // deformation. Without that a fast drag shaves the far end of a stretched
    // surface flat. warp.w is 1 at rest, so this is identity when still.
    float spread = max(warp.w, 0.01);
    float bulge = length(flow.xy);
    // The largest stretch is the inverse of the inverse matrix's smallest
    // eigenvalue. A stretch that does not keep its area needs it.
    float inverseMean = (warp.x + warp.z) * 0.5;
    float inverseSpread = length(vec2((warp.x - warp.z) * 0.5, warp.y));
    float grow = max(1.0 / max(inverseMean - inverseSpread, 0.01), 1.0 / spread);
    vec2 reach = (box.zw + vec2(smoothing * flow.z + bulge + 2.0) / spread) * grow;
    vec2 delta = p - center;
    if (abs(delta.x) > reach.x || abs(delta.y) > reach.y)
        return 1e9;

    mat2 inverseDeform = mat2(warp.x, warp.y, warp.y, warp.z);
    vec2 local = inverseDeform * delta;
    if (bulge > 0.01)
        local = bow(local, box.zw, flow.xy / bulge, bulge);
    // The deformed field is no longer unit-gradient. warp.w rescales it so the
    // fillet radius and the antialiased edge stay correct under deformation.
    return sdRoundedBox(local, box.zw, radii) * warp.w;
}

// Merges one shape into the field, and separately joins it to the screen edge.
// Both use the one join radius: meeting a screen edge and meeting another
// surface are the same event, so they must look the same.
//
// flow.z widens the joins of a moving shape. Both its merge with the field so
// far and its screen-edge join take the wider radius.
void addShape(vec2 p, vec4 box, vec4 radii, vec4 warp, vec4 flow, float edgeRadius,
        float dEdge, inout float merged, inout float joined) {
    float d = shapeDist(p, box, radii, warp, flow);
    merged = smin(merged, d, smoothing * flow.z);

    // 0 means this surface does not join screen edges in the field at all. Its
    // edge corners are drawn as geometry underneath.
    if (edgeRadius <= 0.0)
        return;

    // A join curves out of the surface it joins, so it cannot be deeper than
    // that surface is thick without flaring down the edge instead.
    float k = min(edgeRadius * flow.z, min(box.z, box.w) * 2.0);
    joined = min(joined, smin(d, dEdge, k));
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 screenHalf = size * 0.5;
    vec2 fromCenter = p - screenHalf;

    // The region outside the display. Its boundary is the screen rectangle
    // exactly, which is also where the clip below cuts, so a join against it is
    // still tangent at the last pixel the clip keeps and meets the edge without
    // a kink. Insetting or inflating this rectangle breaks that.
    float dEdge = -sdRoundedBox(fromCenter, screenHalf, vec4(0.0));

    // Surfaces merge with one another at the morph radius. Each one separately
    // joins the screen edge at its own radius. The two never mix.
    //
    // Every term in `joined` contains the whole off-screen body, so the terms,
    // and the two accumulators, are combined with min and never with smin. A
    // circular smin is not idempotent: smin(E, E, k) has its zero at
    // 0.29 * k, so fusing that body with itself once per surface would paint a
    // solid band that far inside every screen edge, widening with each surface
    // added. min is exactly idempotent on a shared body. Do not "simplify"
    // these into one smin.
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

    float d = min(merged, joined);

    // Grown past the outline so the corner masks cover the transition. The
    // surplus falls outside the display and is never seen.
    d = max(d, sdRoundedBox(fromCenter, screenHalf, screenRadii) - screenBleed);

    // Normalizing by the gradient keeps the edge one pixel wide everywhere,
    // including inside deformed shapes where the field is stretched. The clamp
    // suppresses the gradient spike at a rejection boundary.
    float g = min(length(vec2(dFdx(d), dFdy(d))), 2.0);
    float alpha = clamp(0.5 - d / max(g, 1e-4), 0.0, 1.0);

    fragColor = vec4(color.rgb * alpha, alpha) * qt_Opacity;
}
