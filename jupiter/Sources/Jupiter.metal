#include <metal_stdlib>
using namespace metal;

// ---------- helpers ----------

static float2 rot(float2 p, float a) {
    float c = cos(a), s = sin(a);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}

static float hash21(float2 p) {
    p = fract(p * float2(234.34, 435.345));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

static float2 hash22(float2 p) {
    return float2(hash21(p), hash21(p + 19.19));
}

static float vnoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + float2(1, 0));
    float c = hash21(i + float2(0, 1));
    float d = hash21(i + float2(1, 1));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

static float fbm(float2 p) {
    float v = 0.0, amp = 0.5;
    for (int i = 0; i < 4; i++) {
        v += amp * vnoise(p);
        p = p * 2.03 + 17.1;
        amp *= 0.5;
    }
    return v;
}

// Wrap an angle into -pi..pi so longitudes compare across the seam.
static float wrapPi(float a) {
    return a - 6.28318531 * floor((a + 3.14159265) * 0.15915494);
}

// Small storm ovals riding the bands: a jittered grid in cloud space where each
// cell may hold an oval stretched along the flow. Neighbours are sampled so the
// ovals cross cell borders cleanly.
static float ovals(float2 cp) {
    float2 id = floor(cp), gv = fract(cp);
    float acc = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            float2 o = float2(x, y);
            float2 rnd = hash22(id + o + 7.3);
            float present = step(0.82, rnd.x);          // ~18% of cells storm
            float2 c = o + 0.2 + rnd * 0.6;
            float2 dv = (gv - c) / float2(0.34 + rnd.y * 0.16, 0.14);
            acc = max(acc, smoothstep(1.0, 0.25, length(dv)) * present);
        }
    }
    return acc;
}

// Two parallax layers of faint, slowly twinkling stars.
static float3 starField(float2 uv, float time) {
    float3 acc = float3(0.0);
    for (int i = 0; i < 2; i++) {
        float fi = float(i);
        float2 w = uv * (30.0 + 38.0 * fi);
        float2 id = floor(w), gv = fract(w) - 0.5;
        float2 rnd = hash22(id + 41.3 * fi);
        float present = step(0.93 - 0.02 * fi, rnd.x);
        float d = length(gv - (rnd - 0.5) * 0.7);
        float tw = 0.55 + 0.45 * sin(time * (1.2 + rnd.y * 2.8) + rnd.x * 6.2831);
        float3 tint = mix(float3(0.72, 0.80, 1.00), float3(1.00, 0.88, 0.72), rnd.y);
        acc += tint * smoothstep(0.05 - 0.02 * fi, 0.0, d) * present * tw;
    }
    return acc;
}

// ---------- the effect ----------
//
// SwiftUI colorEffect entry point. Jupiter turning in deep space: creamy zones
// and brown belts sheared by opposing zonal jets, curling storm filaments from
// domain-warped fbm, the Great Red Spot rolling around the limb, a small moon
// crossing in front with its shadow on the cloud tops, and a soft haze at the
// edge of the atmosphere. Touch the planet to stir up a bright new storm that
// swirls the clouds under your finger.

[[ stitchable ]] half4 jupiter(float2 position, half4 color, float2 size,
                               float time, float2 touch, float touchActive) {
    float mn = min(size.x, size.y);
    float2 uv = position / mn;                     // aspect-correct
    float2 p  = position / size;                   // 0..1 screen space (y down)

    const float R    = 0.46;                       // planet radius, uv units
    const float tilt = -0.11;                      // small axial tilt
    const float spin = 0.17;                       // rotation rate
    float3 L = normalize(float3(-0.42, 0.33, 0.84));   // sunlight, upper-left front

    float2 pc = float2(size.x * 0.5, size.y * 0.44) / mn;   // planet centre
    float2 d2 = uv - pc;
    float  d  = length(d2);

    // ---- deep space + stars ----
    float3 col = mix(float3(0.014, 0.015, 0.030), float3(0.028, 0.020, 0.030), p.y);
    col += float3(0.05, 0.04, 0.07) * fbm(uv * 2.0 + 3.7) * 0.22;
    col += starField(uv, time) * 0.9;

    // ---- atmospheric haze hugging the lit limb ----
    float sunSide = 0.30 + 0.70 * max(0.0, dot(normalize(d2 + 1e-5), L.xy * float2(1.0, -1.0)));
    col += float3(0.62, 0.44, 0.28) * exp(-max(d - R, 0.0) * 24.0) * sunSide * 0.30;

    // ---- where the finger lands on the globe (clamped onto the disc) ----
    float2 td  = touch / mn - pc;
    float2 tdc = td * min(1.0, R * 0.97 / max(length(td), 1e-5));
    float3 tn  = normalize(float3(tdc.x, -tdc.y, sqrt(max(R * R - dot(tdc, tdc), 1e-6))));
    tn.xy = rot(tn.xy, tilt);
    float tlat = asin(clamp(tn.y, -1.0, 1.0));
    float tlon = atan2(tn.x, tn.z) + time * spin;

    // ---- a small moon on an orbit tilted toward the viewer: it crosses in
    //      front along the bottom of the ellipse and hides behind the top ----
    const float rm = 0.026;
    float  ma = time * 0.19 + 1.2;
    float3 mo = float3(cos(ma) * R * 1.06, -sin(ma) * R * 0.58, sin(ma) * R * 0.89);
    float2 mp = pc + float2(mo.x, -mo.y);                    // screen position

    // where its shadow lands: the ray from the moon away from the sun, met
    // with the globe. Nothing to draw when it misses or falls on the far side.
    float  mb = dot(mo, L);
    float  mdet = mb * mb - dot(mo, mo) + R * R;
    float  ms = mb - sqrt(max(mdet, 0.0));
    float3 shadowPt = mo - L * ms;
    float  shadowOn = step(0.0, mdet) * step(0.0, ms) * step(0.0, shadowPt.z);

    // ---- the planet ----
    float disc = smoothstep(R, R - 0.0035, d);
    if (disc > 0.0) {
        float z = sqrt(max(R * R - d * d, 0.0));
        float3 n = normalize(float3(d2.x, -d2.y, z));
        n.xy = rot(n.xy, tilt);

        float lat  = asin(clamp(n.y, -1.0, 1.0));
        float slon = atan2(n.x, n.z) + time * spin;    // longitude fixed to the clouds

        // a touch spins the cloud coordinates around the finger. Both visible
        // longitudes carry the same time*spin, so the difference never wraps;
        // cs keeps the round trip exact (identity when nothing is touching).
        float  cs  = max(cos(lat), 0.25);
        float2 dlt = float2((slon - tlon) * cs, lat - tlat);
        float  rr  = length(dlt);
        float  sw  = touchActive * 2.6 * exp(-rr * 7.0);
        dlt  = rot(dlt, sw);
        slon = tlon + dlt.x / cs;
        float latN = (tlat + dlt.y) / 1.5707963;       // -1..1, warped

        // zonal jets: neighbouring bands stream in opposite directions
        float jet = 0.60 * sin(latN * 13.0) + 0.22 * sin(latN * 5.5 - 0.6);
        float2 tc = float2(slon * 0.95 + time * jet * 0.035, latN * 6.2);

        // domain-warped turbulence — the curls and festoons along the belts
        float2 q  = float2(fbm(tc * 2.2), fbm(tc * 2.2 + float2(5.2, 1.3)));
        float2 q2 = float2(fbm(tc * 3.6 + q * 1.4 + float2(1.7, 9.2) + time * 0.02),
                           fbm(tc * 3.6 + q * 1.4 + float2(8.3, 2.8) - time * 0.02));
        float turb = fbm(tc * 4.4 + q2 * 1.2);

        // banding, kneaded by the turbulence so the edges ripple. The extra
        // sines remap latitude first, so the belts come out unevenly spaced.
        float bl = latN + (turb - 0.5) * 0.055 + (q.y - 0.5) * 0.030;
        bl += 0.055 * sin(bl * 3.3 + 1.7) + 0.030 * sin(bl * 7.7 - 0.4);
        float bands = 0.50 * sin(bl * 13.0) + 0.28 * sin(bl * 22.0 + 1.1)
                    + 0.22 * sin(bl * 5.5 - 0.6);
        bands = bands * 0.5 + 0.5;

        float3 cloud = mix(float3(0.26, 0.14, 0.11), float3(0.55, 0.34, 0.21),
                           smoothstep(0.12, 0.46, bands));                 // belts
        cloud = mix(cloud, float3(0.78, 0.64, 0.46), smoothstep(0.42, 0.64, bands));
        cloud = mix(cloud, float3(0.93, 0.85, 0.71), smoothstep(0.62, 0.86, bands)); // zones

        // fine filaments stretched along the flow
        float fil = fbm(float2(tc.x * 4.0, tc.y * 11.0) + q2 * 0.8);
        cloud *= 0.86 + 0.28 * fil;
        cloud += float3(0.14, 0.10, 0.07) * smoothstep(0.60, 0.92, fil);

        // cool blue-grey festoons where the belts churn hardest
        float fest = smoothstep(0.55, 0.16, bands) * smoothstep(0.42, 0.72, turb);
        cloud = mix(cloud, float3(0.31, 0.29, 0.32), fest * 0.45);

        // white storm ovals drifting along the zones
        float ov = ovals(float2(tc.x * 5.0, tc.y * 0.8)) * smoothstep(0.34, 0.60, bands);
        cloud = mix(cloud, float3(0.96, 0.92, 0.83), ov * 0.65);

        // hazy polar hoods
        float pol = smoothstep(0.70, 1.0, abs(latN));
        cloud = mix(cloud, mix(cloud, float3(0.34, 0.28, 0.29), 0.8), pol);

        // ---- the Great Red Spot, anchored in the clouds ----
        float2 gd = float2(wrapPi(slon - 0.85) / 0.36, (latN + 0.30) / 0.125);
        float  gr = length(gd) + (turb - 0.5) * 0.16;
        float  ga = atan2(gd.y, gd.x) + time * 0.45 + (1.4 - gr) * 2.4;   // differential spin
        float  spir = fbm(float2(cos(ga), sin(ga)) * (0.4 + gr * 1.1) * 3.0 + 11.0);
        float  spot = smoothstep(1.0, 0.62, gr);
        cloud += float3(0.13, 0.10, 0.07) * max(smoothstep(1.5, 1.05, gr) - spot, 0.0);
        cloud = mix(cloud, mix(float3(0.58, 0.24, 0.16), float3(0.82, 0.45, 0.28), spir),
                    spot * 0.92);

        // ---- the storm under the finger ----
        float storm = touchActive * exp(-rr * 6.5);
        cloud = mix(cloud, mix(float3(0.92, 0.86, 0.76), float3(0.60, 0.40, 0.26), turb),
                    storm * 0.6);

        // ---- lighting: lambert + soft terminator + limb darkening ----
        float diff = dot(n, L);
        float lit  = smoothstep(-0.06, 0.42, diff) * (0.30 + 0.70 * max(diff, 0.0));
        float limb = mix(0.55, 1.0, pow(max(n.z, 0.0), 0.45));
        float3 pcol = cloud * (0.028 + lit) * limb;

        // forward-scattered haze along the terminator and lit edge
        pcol += float3(0.80, 0.56, 0.36) * pow(1.0 - max(n.z, 0.0), 3.0)
              * smoothstep(-0.15, 0.45, diff) * 0.40;

        // the moon's shadow on the cloud tops
        pcol *= 1.0 - 0.85 * shadowOn
              * smoothstep(rm * 1.25, rm * 0.55, length(float3(d2.x, -d2.y, z) - shadowPt));

        col = mix(col, pcol, disc);
    }

    // ---- draw the moon, hidden while it passes behind the globe ----
    float  vis = 1.0 - step(mo.z, 0.0) * smoothstep(R + 0.02, R - 0.02, length(mp - pc));
    float2 md = uv - mp;
    float  dm = length(md);
    float3 mnn = normalize(float3(md.x, -md.y, sqrt(max(rm * rm - dm * dm, 1e-6))));
    float  mlit = smoothstep(-0.05, 0.5, dot(mnn, L)) * (0.25 + 0.75 * max(dot(mnn, L), 0.0));
    float3 mcol = mix(float3(0.09, 0.08, 0.08), float3(0.54, 0.50, 0.44),
                      mlit * (0.75 + 0.25 * fbm(md * 90.0)));
    col = mix(col, mcol, smoothstep(rm, rm - 0.003, dm) * vis);

    // ---- grain, vignette, warm tonemap ----
    col += (hash21(position + fract(time) * 100.0) - 0.5) * 0.02;
    float2 sv = p - 0.5;
    col *= 1.0 - 0.45 * dot(sv, sv);
    col = 1.0 - exp(-col * 1.85);

    return half4(half3(col), 1.0);
}
