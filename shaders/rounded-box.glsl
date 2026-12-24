// Signed distance to a rounded box centered on the origin.
// r = (topLeft, topRight, bottomRight, bottomLeft)
float sdRoundedBox(vec2 p, vec2 halfSize, vec4 r) {
    r.xy = (p.y > 0.0) ? r.wz : r.xy;
    r.x = (p.x > 0.0) ? r.y : r.x;
    r.x = min(r.x, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + r.x;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

// Coverage of the pixel at distance `d`. Dividing by the gradient keeps the
// edge one pixel wide, and the clamp suppresses the gradient spike where a
// shape is rejected early.
float coverage(float d) {
    float g = clamp(length(vec2(dFdx(d), dFdy(d))), 0.25, 2.0);
    return clamp(0.5 - d / g, 0.0, 1.0);
}
