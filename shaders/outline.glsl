// The outline of the shell's surfaces on one screen: rounded boxes in a signed
// distance field, joined by a circular smooth union so neighbors fuse and
// separate. liquid.frag paints it and bar-mask.frag cuts it out of the bar.
//
// The screen edge takes part twice and draws nothing of its own. The region
// just outside the display joins the union, so a shape reaching an edge grows a
// concave fillet into it. That region's own body is off-screen, so no frame is
// ever visible. The rounded display rectangle then clips the result, so chrome
// never spills into the rounded corners and a shape sitting in a corner takes
// the display's own radius.

#include "rounded-box.glsl"

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;       // this item
    vec2 sceneSize;  // the screen
    vec4 color;
    vec4 screenRadii;
    float screenBleed;
    int shapeCount;
    // Per shape: box = (centerX, centerY, halfW, halfH),
    // radii = (topLeft, topRight, bottomRight, bottomLeft),
    // joins = (radius to other shapes, radius to a screen edge or 0 for none,
    //          pull on the bar's edge in pixels, what the shape is attached to).
    // Attachment: 0 nothing, 1 the shape is the bar, 2 the bar, and 3 to 6 the
    // top, right, bottom or left screen edge.
    vec4 box0; vec4 radii0; vec4 joins0;
    vec4 box1; vec4 radii1; vec4 joins1;
    vec4 box2; vec4 radii2; vec4 joins2;
    vec4 box3; vec4 radii3; vec4 joins3;
    vec4 box4; vec4 radii4; vec4 joins4;
    vec4 box5; vec4 radii5; vec4 joins5;
    vec4 box6; vec4 radii6; vec4 joins6;
    vec4 box7; vec4 radii7; vec4 joins7;
};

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

// How far the bar's edge at `x` follows a panel, fading out beside it.
float pullAt(float x, vec4 box, float amount) {
    if (amount == 0.0)
        return 0.0;
    float left = max(box.x - box.z, 0.0);
    float right = min(box.x + box.z, sceneSize.x);
    float t = (x - (left + right) * 0.5) / ((right - left) * 0.5 + 110.0);
    return amount * exp(-t * t * t * t);
}

// Adds one shape to the field, and joins it to what it is attached to and to
// the screen edges beside it.
//
// The bar comes first and becomes `bar`. A panel is joined to the bar or the
// edge it hangs from before the pair is joined to the edges beside it, so all
// three meet in one curve where a panel sits in a corner. `edges` holds the
// distances to the top, right, bottom and left screen edges.
void addShape(vec2 p, vec4 box, vec4 radii, vec4 joins, float pull, vec4 edges,
        inout float bar, inout float merged, inout float joined) {
    int attachment = int(joins.w + 0.5);
    // A join never reaches further than its radius past a shape. The bar is
    // always measured, because the joins of its panels reach further than its own.
    vec2 delta = p - box.xy;
    vec2 reach = box.zw + vec2(joins.x + joins.y + 4.0);
    if (attachment != 1 && (abs(delta.x) > reach.x || abs(delta.y) > reach.y))
        return;

    float d = sdRoundedBox(delta, box.zw, radii);
    if (attachment == 1) {
        d -= pull;
        bar = d;
    }
    merged = smin(merged, d, joins.x);

    // An edge the shape hangs from, or the top edge behind the bar, is not
    // beside it.
    float attached = d;
    if (attachment == 1) {
        edges.x = 1e9;
    } else if (attachment == 2) {
        attached = smin(bar, d, joins.x);
        edges.x = 1e9;
    } else if (attachment == 3) {
        attached = smin(edges.x, d, joins.x);
        edges.x = 1e9;
    } else if (attachment == 4) {
        attached = smin(edges.y, d, joins.x);
        edges.y = 1e9;
    } else if (attachment == 5) {
        attached = smin(edges.z, d, joins.x);
        edges.z = 1e9;
    } else if (attachment == 6) {
        attached = smin(edges.w, d, joins.x);
        edges.w = 1e9;
    }
    if (joins.y <= 0.0) {
        joined = min(joined, attached);
        return;
    }

    // A join curves out of the surface it joins, so it cannot be deeper than
    // that surface is thick without flaring down the edge instead.
    float k = min(joins.y, min(box.z, box.w) * 2.0);
    float beside = min(min(edges.x, edges.y), min(edges.z, edges.w));
    joined = min(joined, smin(attached, beside, k));
}

// Signed distance from `p`, in screen coordinates, to the painted outline.
float outlineAt(vec2 p) {
    vec2 screenHalf = sceneSize * 0.5;
    vec2 fromCenter = p - screenHalf;

    // Distances to the region outside the display. Its boundary is the screen
    // rectangle exactly, which is also where the clip below cuts, so a join
    // against it is still tangent at the last pixel the clip keeps and meets the
    // edge without a kink. Insetting or inflating this rectangle breaks that.
    vec4 edges = vec4(p.y, sceneSize.x - p.x, sceneSize.y - p.y, p.x);

    float pull = 0.0;
    if (shapeCount > 1) pull += pullAt(p.x, box1, joins1.z);
    if (shapeCount > 2) pull += pullAt(p.x, box2, joins2.z);
    if (shapeCount > 3) pull += pullAt(p.x, box3, joins3.z);
    if (shapeCount > 4) pull += pullAt(p.x, box4, joins4.z);
    if (shapeCount > 5) pull += pullAt(p.x, box5, joins5.z);
    if (shapeCount > 6) pull += pullAt(p.x, box6, joins6.z);
    if (shapeCount > 7) pull += pullAt(p.x, box7, joins7.z);

    // Every term in `joined` contains off-screen bodies, so the terms, and the
    // two accumulators, are combined with min and never with smin. A circular
    // smin is not idempotent: smin(E, E, k) has its zero at 0.29 * k, so fusing
    // a body with itself once per surface would paint a solid band that far
    // inside the screen edge, widening with each surface added. min is exactly
    // idempotent on a shared body. Do not "simplify" these into one smin.
    float bar = 1e9;
    float merged = 1e9;
    float joined = 1e9;
    if (shapeCount > 0) addShape(p, box0, radii0, joins0, pull, edges, bar, merged, joined);
    if (shapeCount > 1) addShape(p, box1, radii1, joins1, pull, edges, bar, merged, joined);
    if (shapeCount > 2) addShape(p, box2, radii2, joins2, pull, edges, bar, merged, joined);
    if (shapeCount > 3) addShape(p, box3, radii3, joins3, pull, edges, bar, merged, joined);
    if (shapeCount > 4) addShape(p, box4, radii4, joins4, pull, edges, bar, merged, joined);
    if (shapeCount > 5) addShape(p, box5, radii5, joins5, pull, edges, bar, merged, joined);
    if (shapeCount > 6) addShape(p, box6, radii6, joins6, pull, edges, bar, merged, joined);
    if (shapeCount > 7) addShape(p, box7, radii7, joins7, pull, edges, bar, merged, joined);

    // Grown past the outline so the corner masks cover the transition. The
    // surplus falls outside the display and is never seen.
    float display = sdRoundedBox(fromCenter, screenHalf, screenRadii) - screenBleed;
    return max(min(merged, joined), display);
}
