#version 440

// One fused shape for the whole shell: the screen border, the bar, and the
// open panel are three signed distance fields merged with a circular smooth
// minimum, so where they meet you get a true tangent fillet instead of two
// rectangles overlapping. This is the technique the reference shell uses; it
// needs no C++, only a shader compiled with qsb.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 resolution;    // w, h, unused, unused
    vec4 barRect;       // centre x, centre y, half width, half height
    vec4 panelRect;
    vec4 frameInner;
    vec4 radii;         // bar, panel, frame, unused
    vec4 params;        // smoothing, panelPresent, borderEnabled, borderThickness
    vec4 fillColor;
    vec4 frameColor;
    vec4 strokeColor;
    vec4 osdRect;       // the OSD's tab under the clock; half height < 0.5 = absent
    vec4 fromFill;      // the previous theme's fill, during a theme wipe
    vec4 wipeParams;    // progress 0..1, angle (rad), edge softness, active
};

float sdRoundBox(vec2 p, vec2 centre, vec2 halfSize, float r) {
    r = min(r, min(halfSize.x, halfSize.y));

    vec2 d = abs(p - centre) - halfSize + r;
    return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
}

// Circular smooth minimum: the fillet is a true circular arc tangent to both
// surfaces, and it only deviates from min() where both fields are within k.
float smin(float a, float b, float k) {
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

float smax(float a, float b, float k) {
    return min(-k, max(a, b)) + length(max(vec2(a, b) + vec2(k), vec2(0.0)));
}

void main() {
    vec2 p = qt_TexCoord0 * resolution.xy;
    float k = params.x;

    float dBlob = sdRoundBox(p, barRect.xy, barRect.zw, radii.x);
    float dPanel = 1e5;

    if (params.y > 0.5) {
        dPanel = sdRoundBox(p, panelRect.xy, panelRect.zw, radii.y);
        dBlob = smin(dBlob, dPanel, k);
    }

    // The OSD is a second, smaller tab that drops out of the bar the same way
    // a panel does, so it shares the fillet and the hairline.
    if (osdRect.w > 0.5) {
        float dOsd = sdRoundBox(p, osdRect.xy, osdRect.zw, radii.y);
        dBlob = smin(dBlob, dOsd, k);
        dPanel = min(dPanel, dOsd);
    }

    float d = dBlob;
    vec4 tint = fillColor;

    if (params.z > 0.5) {
        // The frame is everything outside the inner rounded rect but inside
        // the screen: an inverted rounded box.
        //
        // The fillet radius must be clamped to the border thickness. A blend
        // wider than the border cannot complete inside it, and smax then
        // rounds the whole frame away — with a 5px border and a 22px blend
        // the frame simply never renders.
        float kFrame = clamp(min(k, params.w - 1.0), 1.0, k);

        float dOuter = sdRoundBox(p, resolution.xy * 0.5, resolution.xy * 0.5, 0.0);
        float dInner = sdRoundBox(p, frameInner.xy, frameInner.zw, radii.z);
        float dFrame = smax(dOuter, -dInner, kFrame);
        d = smin(dBlob, dFrame, kFrame);

        // The frame carries its own colour. Sharing the bar's near-black made
        // it invisible against a dark wallpaper at any thickness, so blend by
        // whichever field owns the pixel and let the junction fade between.
        float own = smoothstep(-kFrame, kFrame, dFrame - dBlob);
        tint = mix(frameColor, fillColor, own);
    }

    float fw = fwidth(d);
    float alpha = (1.0 - smoothstep(-fw, fw, d)) * tint.a;

    // A hairline just inside the outline. Without it the whole shell is one
    // flat block of colour and an opening panel reads as a plain slab.
    //
    // Only the open panel carries it. Along the frame's inner edge and the
    // bar's underside, Hyprland's own window border sits a gap away, and a
    // second line there read as two concentric borders that never matched.
    //
    // It is drawn only where the shape faces the desktop. Along the screen's
    // own edge there is nothing to be outlined against, and a line there reads
    // as a second border wrapped around the outside of the frame.
    float strokeWidth = radii.w;
    float inner = smoothstep(-strokeWidth - fw, -strokeWidth + fw, d);
    float edge = inner * (1.0 - smoothstep(-fw, fw, d));

    float insideScreen = -sdRoundBox(p, resolution.xy * 0.5, resolution.xy * 0.5, 0.0);
    edge *= smoothstep(0.0, strokeWidth + 2.0, insideScreen);
    edge *= 1.0 - smoothstep(0.0, k, dPanel - d);

    vec3 rgb = mix(tint.rgb, strokeColor.rgb, edge * strokeColor.a);

    // Theme wipe, matching awww's wipe: the new colour sweeps in from the
    // side the angle points away from (0° = right to left, 90° = top down).
    if (wipeParams.w > 0.5) {
        vec2 dir = vec2(-cos(wipeParams.y), sin(wipeParams.y));
        vec2 res = resolution.xy;
        float c0 = dot(vec2(0.0), dir), c1 = dot(vec2(res.x, 0.0), dir);
        float c2 = dot(vec2(0.0, res.y), dir), c3 = dot(res, dir);
        float lo = min(min(c0, c1), min(c2, c3));
        float hi = max(max(c0, c1), max(c2, c3));
        float t = (dot(p, dir) - lo) / max(hi - lo, 1.0);
        float soft = wipeParams.z;
        float fresh = 1.0 - smoothstep(wipeParams.x * (1.0 + soft) - soft, wipeParams.x * (1.0 + soft), t);
        rgb = mix(fromFill.rgb, rgb, fresh);
    }

    fragColor = vec4(rgb * alpha, alpha) * qt_Opacity;
}
