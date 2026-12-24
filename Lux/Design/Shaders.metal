#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// MARK: Noise

static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float noise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * f * (f * (f * 6 - 15) + 10);
    float a = hash21(i), b = hash21(i + float2(1, 0));
    float c = hash21(i + float2(0, 1)), d = hash21(i + float2(1, 1));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

static float fbm(float2 p) {
    float value = 0, scale = 0.5;
    for (int i = 0; i < 3; i++) {
        value += scale * noise(p);
        p = float2x2(1.6, 1.2, -1.2, 1.6) * p;
        scale *= 0.5;
    }
    return value / 0.875;
}

// MARK: Colour fade

/// A room's colour: three shades that melt into each other, deep at the top and
/// pale at the bottom, like light falling down a wall. `p` runs -1 to 1 both
/// ways. The deep part leans from side to side, too slowly to notice.
static float3 fade(float2 p, float time, float seed, device const float *tint) {
    float3 deep = float3(tint[0], tint[1], tint[2]);
    float3 mid = float3(tint[3], tint[4], tint[5]);
    float3 light = float3(tint[6], tint[7], tint[8]);
    float2 from = float2(0.3 * sin(time * 0.16 + seed * 1.9), -1.2);
    float d = length((p - from) * float2(0.55, 1.0)) / 2.3;
    float3 color = mix(deep, mid, smoothstep(0.0, 0.62, d));
    return mix(color, light, smoothstep(0.48, 1.06, d));
}

// MARK: Room ring

static float roundedBox(float2 p, float2 half_, float corner) {
    float2 q = abs(p) - half_ + corner;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
}

/// The rooms, as curved cards standing in a ring, or as a row of balls, or
/// anywhere in between, along one line of sight. It looks through a pinhole
/// camera at each card, a rounded piece of a cylinder, and puts what it meets in
/// order at every point, so cards can pass in front of each other cleanly.
/// `RingLayout` works out where they are, 13 numbers each. `tints` has 11 for
/// each: its three shades, which way its fade starts out leaning, and how much
/// it's the card with the plus. `words` is how clear the print is. `sheet` is the
/// size of what it prints from, and how far down that the balls' pictures start.
static float4 ringAt(float2 s, float time, float words, float3 sheet, device const float *cards, int cardCount,
                     device const float *tints, texture2d<half> labels) {
    constexpr sampler smooth_(filter::linear, address::clamp_to_zero);
    const float camera = 900;
    const int most = 8;
    float depth[most];
    float4 layer[most];
    int found = 0;
    float3 glow = 0;
    float glowing = 0;

    for (int k = 0; k + 12 < cardCount; k += 13) {
        device const float *c = cards + k;
        float ct = cos(c[3]), st = sin(c[3]), ca = cos(c[4]), sa = sin(c[4]);
        float3 X = float3(ct, -st * sa, -st * ca), Y = float3(0, ca, -sa), N = float3(st, ct * sa, ct * ca);
        float3 o = float3(0, 0, camera) - float3(c[0], c[1], c[2]);
        float3 d = float3(s, -camera);
        float3 lo = float3(dot(o, X), dot(o, Y), dot(o, N));
        float3 ld = float3(dot(d, X), dot(d, Y), dot(d, N));
        float R = c[5];
        float2 half_ = float2(c[6], c[7]);
        float round_ = c[9], selected = c[10];

        // Nowhere near it.
        if (length(cross(lo, normalize(ld))) > length(half_) + 4 + 70 * selected * round_) { continue; }

        float A = ld.x * ld.x + ld.z * ld.z;
        float B = lo.x * ld.x + (lo.z + R) * ld.z;
        float C = lo.x * lo.x + lo.z * lo.z + 2 * lo.z * R;
        float disc = B * B - A * C;
        if (disc <= 0 || A < 1e-3) { continue; }
        float root = sqrt(disc);
        // How far inside the cylinder's outline this is, to soften that edge.
        float inside = R - abs(lo.x * ld.z - (lo.z + R) * ld.x) / sqrt(A);

        int room = int(c[12]);
        device const float *tint = tints + room * 11;
        float plusCard = tint[10];

        // The line of sight can meet a card twice, where it curves away.
        for (int side = 0; side < 2; side++) {
            float t = (-B + (side == 0 ? -root : root)) / A;
            if (t <= 0) { continue; }
            float3 hit = lo + t * ld;
            float angle = atan2(hit.x, hit.z + R);
            float2 at = float2(angle * R, hit.y);
            float distance_ = roundedBox(at, half_, c[8]);

            // The chosen ball glows, like the logo.
            if (side == 0) {
                float halo = selected * round_ * 0.6 * exp(-max(distance_, 0.0) / 11);
                glow += float3(tint[3], tint[4], tint[5]) * halo;
                glowing = max(glowing, halo);
            }

            float facing = -dot(float3(sin(angle), 0, cos(angle)), normalize(ld));
            float soft = 0.55 * t / max(abs(facing), 0.22);
            float alpha = smoothstep(soft, -soft, distance_) * smoothstep(0.0, 0.9 * t, inside);
            if (alpha <= 0.002) { continue; }

            float3 face = fade(at / half_, time, tint[9], tint);
            face *= mix(0.55, 1.0, saturate(abs(facing)));
            if (facing < 0) { face *= 0.62; }

            // The last one has a plus instead of a name, with round ends and
            // the same proportions as every other plus (see `Plus`).
            if (plusCard > 0) {
                float arm = mix(15.0, half_.x * 0.365, round_), thick = arm * 0.15;
                float2 q = abs(at);
                float plus = min(length(float2(max(q.x - arm + thick, 0.0), q.y)), length(float2(q.x, max(q.y - arm + thick, 0.0)))) - thick;
                face = mix(face, float3(1), smoothstep(soft, -soft, plus) * plusCard);
            }

            // Name and status, printed on the front.
            float print = c[11] * words * (1 - plusCard);
            if (facing > 0 && print > 0.01) {
                float2 uv = clamp((at / half_ + 1) / 2, 0.002, 0.998);
                float2 tile = float2(room % 3, room / 3);
                half4 ink = labels.sample(smooth_, (tile + uv) * float2(208, 262) / sheet.xy);
                face = face * (1 - float(ink.a) * print) + float3(ink.rgb) * print;
            }

            // The room's picture, once the card is nearly a ball.
            float picture = smoothstep(0.3, 1.0, round_) * mix(0.88, 1.0, selected) * (1 - plusCard);
            if (facing > 0 && picture > 0.01) {
                float2 uv = clamp((at / half_ + 1) / 2, 0.01, 0.99);
                float2 tile = float2(room % 12, room / 12);
                half4 ink = labels.sample(smooth_, (float2(0, sheet.z) + (tile + uv) * 52) / sheet.xy);
                face = face * (1 - float(ink.a) * picture) + float3(ink.rgb) * picture;
            }

            // Into its place, nearest first.
            int place = min(found, most);
            while (place > 0 && depth[place - 1] > t) { place--; }
            if (place >= most) { continue; }
            for (int m = min(found, most - 1); m > place; m--) { depth[m] = depth[m - 1]; layer[m] = layer[m - 1]; }
            depth[place] = t;
            layer[place] = float4(face, alpha);
            found = min(found + 1, most);
        }
    }

    float3 out = glow;
    float alphaOut = glowing;
    for (int m = found - 1; m >= 0; m--) {
        out = mix(out, layer[m].rgb, layer[m].a);
        alphaOut = mix(alphaOut, 1.0, layer[m].a);
    }
    return float4(out, saturate(alphaOut));
}

/// The sides of the screen bend like the edge of a thick piece of glass: cards
/// stretch and flare as they slide off.
static float2 bend(float2 s, float halfWidth, float power) {
    float edge = saturate((abs(s.x) / halfWidth - 0.55) / 0.45);
    float amount = power * edge * edge;
    return float2(s.x - sign(s.x) * halfWidth * 0.12 * amount, s.y / (1 + 0.2 * amount));
}

[[ stitchable ]] half4 roomRing(float2 position, half4 color, float2 centre, float time, float3 sheet, float lens,
                                device const float *cards, int cardCount,
                                device const float *tints, int tintCount,
                                texture2d<half> labels) {
    float2 s = position - centre;
    // The words are gone before they'd be pulled out of shape.
    float words = 1 - lens * smoothstep(0.66, 0.9, abs(s.x) / centre.x);
    float4 out = ringAt(bend(s, centre.x, lens), time, words, sheet, cards, cardCount, tints, labels);
    if (lens > 0.01 && abs(s.x) > centre.x * 0.62) {
        // Red and blue bend by slightly different amounts, as they do in glass.
        float4 red = ringAt(bend(s, centre.x, lens * 0.955), time, words, sheet, cards, cardCount, tints, labels);
        float4 blue = ringAt(bend(s, centre.x, lens * 1.045), time, words, sheet, cards, cardCount, tints, labels);
        out = float4(red.r, out.g, blue.b, max(out.a, max(red.a, blue.a)));
    }
    // A grain too fine to see, so the fades don't band.
    out.rgb += (hash21(position) - 0.5) / 200 * step(0.01, out.a);
    return half4(half3(saturate(out.rgb)), half(out.a));
}

// MARK: Pairing light

/// Light pouring in from the bottom edge, and running around the edges.
/// - lift: how far the button has been raised, 0 to 1.
/// - floorPower: brightness of the light from the bottom.
/// - head, tail: how far the light around the edges has grown, and where it
///   has gone out again behind that. Both go from the bottom middle (0) up both
///   sides to the top middle (1).
/// - pulse: where one swell of light is on that same path. Below 0 it hasn't
///   set off, and well past 1 it has gone.
[[ stitchable ]] half4 pairingLight(float2 position, half4 color, float4 bounds, float corner, float time,
                                    float lift, float floorPower, float head, float tail, float edgePower,
                                    float pulse, half4 tint) {
    float2 size = bounds.zw;
    float2 p = position - bounds.xy;
    float x = p.x / size.x * 2 - 1;
    float up = 1 - p.y / size.y;
    float inside = max(0.0, -roundedBox(p - size / 2, size / 2, corner));
    float3 hue = float3(tint.rgb);
    float3 out = 0;

    if (floorPower > 0.001) {
        // Slow curtains, leaning toward the middle as they rise.
        float lean = x * (1 + up * 0.7);
        float curtain = fbm(float2(lean * 2.3 + 4, up * 0.7 - time * 0.10));
        float fine = fbm(float2(lean * 6.5 - 9, up * 0.4 + time * 0.07));
        float streak = mix(0.55, 1.35, smoothstep(0.28, 0.72, curtain)) * mix(0.85, 1.12, fine);

        float reach = mix(0.30, 0.66, lift) * (0.72 + 0.28 * abs(x)) * mix(0.8, 1.15, curtain);
        float fall = saturate(1 - up / reach);
        float body = pow(fall, 2.3) * streak * mix(0.5, 0.72, lift);
        // The hot line along the very bottom, thickest in the middle.
        float hot = exp(-up * size.y / mix(11.0, 30.0, lift) / (0.65 + 0.35 * cos(x * 2.6)));
        // The sides catch it too.
        float sides = exp(-inside / 9) * pow(saturate(1 - up / (reach * 1.35)), 1.4);
        // A beam under the raised button.
        float beam = exp(-pow(x / (0.16 + 0.35 * (1 - up)), 2)) * lift * pow(fall, 1.1) * 0.32;

        float light = (body + 0.9 * hot + 0.75 * sides + beam) * floorPower;
        out += hue * light + pow(saturate(light), 2.6) * 0.75;
    }

    if (edgePower > 0.001) {
        float across = abs(x) * size.x / 2;
        // Out along the bottom, up the side, then back in along the top.
        float top = 1 - smoothstep(0.0, 0.12, 1 - up);
        float path = (across + up * size.y + top * (size.x - 2 * across)) / (size.x + size.y);
        float lit = (1 - smoothstep(head - 0.18, head, path)) * smoothstep(tail - 0.22, tail, path + 0.001);
        float shimmer = 0.75 + 0.5 * fbm(float2(path * 5 - time * 0.5, inside * 0.02));
        // Sharp at the front, with a long tail.
        float behind = pulse - path;
        float swell = exp(-pow(behind / (behind < 0 ? 0.12 : 0.4), 2));
        float glow = (0.95 * exp(-inside / (7 + 5 * swell)) + 0.42 * exp(-inside / (26 + 34 * swell)))
            * shimmer * lit * edgePower * (1 + swell);
        out += hue * glow + pow(saturate(glow), 3.0) * 0.7;
    }

    // A grain too fine to see, so the fades don't band on black.
    out += (hash21(position + fract(time)) - 0.5) / 160 * step(0.004, max(out.r, max(out.g, out.b)));
    out = saturate(out);
    return half4(half3(out), half(max(out.r, max(out.g, out.b))));
}

// MARK: Orb

/// The white button that turns into a glowing, slowly shifting drop of light.
/// - morph: 0 is a plain white circle, 1 is fully liquid.
/// - power: how bright its glow is.
/// - blue: how much stronger the blue in its folds is. 0 as it is in setting up,
///   more where it's small and has to hold its own, as in the logo.
/// - voice: how loud it is while it listens, 0 to 1.
/// - flow: how far that has moved its surface on.
[[ stitchable ]] half4 pairingOrb(float2 position, half4 color, float4 bounds, float time, float radius,
                                  float morph, float power, float blue, float voice, float flow, half4 tint) {
    float2 p = position - bounds.xy - bounds.zw / 2;
    float r = length(p);
    float2 way = r > 0.001 ? p / r : float2(0);

    // Round, but not a perfect circle: the outline is always shifting a little.
    float a = atan2(way.y, way.x);
    float swell = 0.026 * sin(2 * a + time * 0.7) + 0.017 * sin(3 * a - time * 0.95 + 1.7);
    // A voice moves it more, like water in a glass.
    swell += voice * (0.030 * sin(2 * a - flow * 1.3 + 0.6) + 0.026 * sin(3 * a + flow * 1.7) + 0.012 * sin(5 * a - flow * 2.3 + 2.1));
    float edge = radius * (1 + mix(0.5, 1.0, morph) * swell);
    float outside = r - edge;

    float3 body = 1;
    if (outside < 1) {
        // Inside: white, with soft folds of blue drifting through it.
        float2 q = p / radius;
        float2 drift = float2(fbm(q * 0.9 + time * 0.22 + flow * 0.16), fbm(q * 0.9 + 7 - time * 0.19 - flow * 0.13));
        float fold = fbm(q * 1.1 + 2.4 * drift);
        float depth = saturate(-outside / (radius * 0.9));
        body = mix(mix(float3(tint.rgb), float3(1), 0.32) * 0.93, float3(1), smoothstep(0.24, 0.68, fold));
        // Brightest at the rim and toward the top left, so it reads as round.
        body = mix(body, float3(1), pow(1 - depth, 2.0) * 0.75);
        body += 0.18 * smoothstep(0.9, 0.0, length(q - float2(-0.32, -0.42)));
        body = mix(float3(0.97), saturate(body), morph * 0.9);
        body -= (1 - body.r) * blue * float3(1, 0.55, 0) * smoothstep(1.0, 0.8, r / radius);
    }
    float alpha = smoothstep(0.6, -0.6, outside);

    float away = max(outside, 0.0);
    // Tight against the orb, then a wide soft bloom.
    float halo = power * (0.62 * exp(-away / (radius * 0.26)) + 0.38 * exp(-away / (radius * 0.85))
                          + 0.17 * exp(-away / (radius * 2.0)));
    // Gone before the edge of the view, so there's never a visible box.
    halo *= smoothstep(1.0, 0.55, r / min(bounds.z, bounds.w) * 2);
    float3 glow = mix(float3(tint.rgb), float3(1), 0.35 * exp(-away / (radius * 0.12))) * halo;

    float3 out = saturate(mix(glow, body, alpha));
    return half4(half3(out), half(saturate(max(alpha, halo))));
}
