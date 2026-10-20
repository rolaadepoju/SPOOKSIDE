"""Pure numpy helpers for the MASTERED finish (no bpy). Everything works on full (S, S, ...) UV-space arrays.

The look: a night-gold / candle-gilt treatment in the Midnight Paper & Ink language. The default's painted structure is
kept (it drives the gilt ramp and the highlight mask) but pulled to an ink-dark, low-chroma base; warm antique gold is
laid on edges, painted rim light, named trim regions, fine pinstripe bands and one embossed candle-flame roundel.
"""

import numpy as np

import finish_lib as fl
from finish_lib import hex_lin, smooth

# antique gilt ramp, linear sRGB: shadowed leaf -> body gold -> candle highlight -> pale spark (never flat yellow)
GILT_STOPS = [(0.00, "#2E1E0A"), (0.30, "#7A5418"), (0.62, "#B8862B"), (0.85, "#D9A441"), (1.00, "#EBC56A")]
INLAY_INK = "#120D1B"  # the dark inlay inside gilded shapes (ink plum-black)


def ramp(t, stops=GILT_STOPS):
    t = np.clip(t, 0.0, 1.0)
    xs = [s[0] for s in stops]
    cols = np.stack([hex_lin(s[1]) for s in stops])
    out = np.zeros(t.shape + (3,))
    for c in range(3):
        out[..., c] = np.interp(t, xs, cols[:, c])
    return out


def blur(a, r):
    """Separable box blur, radius r px (wrap at the borders is harmless: the borders are bleed or empty)."""
    if r <= 0:
        return a
    k = 2 * r + 1
    for ax in (0, 1):
        c = np.cumsum(np.concatenate([np.take(a, [0] * (r + 1), axis=ax), a, np.take(a, [-1] * r, axis=ax)], axis=ax), axis=ax)
        hi = np.take(c, range(k, c.shape[ax]), axis=ax)
        lo = np.take(c, range(0, c.shape[ax] - k), axis=ax)
        a = (hi - lo) / k
    return a


def blur2(a, r):
    return blur(blur(a, r), r)


def erode(mask, n):
    m = mask.copy()
    for _ in range(n):
        m = m & np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1)
    return m


def edge_mask(nrm, cov, px):
    """Soft 0..1 mask of geometric edges: where the baked world normal turns fastest (convex or concave)."""
    g = np.zeros(cov.shape)
    for ax in (0, 1):
        d = np.roll(nrm, -1, ax) - np.roll(nrm, 1, ax)
        g += (d**2).sum(-1)
    g = np.sqrt(g)
    valid = erode(cov, max(2, int(round(3 * px))))
    g = blur2(g, max(1, int(round(1.5 * px))))
    p = np.percentile(g[valid], 96) if valid.any() else 1.0
    e = smooth(g / max(p, 1e-6), 0.30, 1.0)
    return e * valid


def rim_mask(lum, cov, px):
    """Where the default's painted light is brighter than its neighbourhood (its own edge light / highlights)."""
    base = blur2(lum, int(round(12 * px)))
    d = np.clip(lum - base, 0, None)
    valid = erode(cov, 3)
    p = np.percentile(d[valid], 97) if valid.any() else 1.0
    return smooth(d / max(p, 1e-6), 0.35, 1.0) * valid


def near(old_lab, hex_, r=0.07, soft=0.04):
    d = np.linalg.norm(old_lab - fl.to_oklab(hex_lin(hex_))[None, None, :], axis=-1)
    return smooth(r + soft - d, 0.0, soft * 2)


def near_ab(lab, hex_, r=0.015, lrange=(0.0, 1.0), soft=0.008):
    """Colour match on hue/chroma (Oklab a,b) with a lightness window: separates e.g. cool-grey spikes from brown fur."""
    t = fl.to_oklab(hex_lin(hex_))
    d = np.linalg.norm(lab[..., 1:] - t[None, None, 1:], axis=-1)
    L = lab[..., 0]
    return smooth(r + soft - d, 0.0, soft * 2) * smooth(L, lrange[0] - 0.03, lrange[0]) * smooth(L, lrange[1] + 0.03, lrange[1])


# ---- ink base ------------------------------------------------------------------------------------------------


def ink_base(old_lin, spec):
    """Pull the default to an ink-dark, low-chroma base that still carries its painted structure."""
    lab = fl.to_oklab(old_lin.reshape(-1, 3))
    L = lab[:, 0]
    Ln = np.clip(spec["off"] + spec["gain"] * L ** spec.get("gamma", 1.0), 0.0, 1.0)
    ta, tb = spec["tint"]
    dark = np.clip(1.0 - Ln * 1.6, 0.0, 1.0)  # the tint is strongest in the shadows
    a = lab[:, 1] * spec["ck"] + ta * (0.35 + dark)
    b = lab[:, 2] * spec["ck"] + tb * (0.35 + dark)
    out = fl.from_oklab(np.stack([Ln, a, b], axis=1))
    return out.reshape(old_lin.shape)


# ---- candle-flame roundel ------------------------------------------------------------------------------------


def _flame(u, v, lean, curl=0.05):
    """Signed distance-ish (positive inside) of a teardrop candle flame; base at v=0, tip at v=1, unit height."""
    t = np.clip(v, 0.0, 1.0)
    hw = 0.30 * np.sin(np.pi * t**0.62) ** 0.95 * (1.0 - 0.30 * t)
    c = lean * t**2.2 + curl * np.sin(t * np.pi * 2.0)
    d = hw - np.abs(u - c)
    out_v = np.abs(v - t)
    return np.where(out_v > 0, -np.hypot(out_v, np.maximum(np.abs(u - c) - hw, 0.0)), d)


def emblem(u, v, ring=True, lean=0.10):
    """(outer_d, inner_d, core_d, ring_d) in flame units. Centre of the emblem is (0, 0.5); flame height 1 (v 0..1)."""
    # the unit flame occupies v in [-0.5, 0.5] around the emblem centre
    outer = _flame(u, v + 0.5, lean)
    inner = _flame(u / 0.50, (v + 0.5 - 0.10) / 0.62, lean) * 0.50
    core = _flame(u / 0.26, (v + 0.5 - 0.08) / 0.32, 0.0) * 0.26
    r = np.sqrt(u**2 + v**2)
    ring_d = 0.050 - np.abs(r - 0.80) if ring else np.full(u.shape, -1.0)
    return outer, inner, core, ring_d


def emblem_frame(W, nrm, spec, bb):
    """In-plane emblem coordinates (u right as the viewer sees it, v up) and the gate of texels that face the viewer.
    spec keys: fx, fz (bbox fractions of the centre), s (unit size as a fraction of the bbox height), face ('front' or
    'back'), y (normalised depth slab), ring (bool), lean."""
    bbmin, bbsize = bb
    front = spec.get("face", "front") == "front"
    cz = bbmin[2] + spec["fz"] * bbsize[2]
    size = spec["s"] * bbsize[2]
    facing = -nrm[..., 1] if front else nrm[..., 1]
    y = (W[..., 1] - bbmin[1]) / bbsize[1]
    lo, hi = spec.get("y", (0.0, 0.6) if front else (0.4, 1.0))
    if spec.get("fx", "auto") == "auto":  # centre on the body: median x of the viewer-facing surface at this height
        band = (facing > 0.5) & (np.abs(W[..., 2] - cz) < 0.07 * bbsize[2]) & (y > lo) & (y < hi) & (nrm.any(-1))
        cx = float(np.median(W[..., 0][band])) if band.sum() > 50 else bbmin[0] + 0.5 * bbsize[0]
    else:
        cx = bbmin[0] + spec["fx"] * bbsize[0]
    # a viewer in front (camera at -Y looking +Y) has +X on the right; a viewer behind has -X on the right
    u = (W[..., 0] - cx) / size * (1.0 if front else -1.0)
    v = (W[..., 2] - cz) / size
    gate = smooth(facing, 0.30, 0.65) * smooth(y, lo - 0.02, lo + 0.02) * smooth(y, hi + 0.02, hi - 0.02)
    return u, v, gate


def emblem_layers(W, nrm, spec, bb):
    u, v, gate = emblem_frame(W, nrm, spec, bb)
    ring = spec.get("ring", True)
    lean = spec.get("lean", 0.10)
    f = lambda uu, vv: emblem(uu, vv, ring, lean)  # noqa: E731
    outer, inner, core, ring_d = f(u, v)
    e = 0.012
    # bevel height field from the outer flame + ring; light from the upper left
    def height(uu, vv):
        o, _, _, r = f(uu, vv)
        return np.clip(np.maximum(o, r) / 0.045, 0.0, 1.0)

    hx = height(u + e, v) - height(u - e, v)
    hy = height(u, v + e) - height(u, v - e)
    shade = np.clip(-(hx * -0.7 + hy * 0.7) * 1.6, -1.0, 1.0)  # +: upper-left rims catch light, -: lower-right in shade
    aa = 0.012
    return dict(
        gate=gate,
        outer=smooth(outer, -aa, aa) * gate,
        inner=smooth(inner, -aa, aa) * gate,
        core=smooth(core, -aa, aa) * gate,
        ring=smooth(ring_d, -aa, aa) * gate,
        shade=shade * gate,
    )


def pinstripe(H, h, w, soft=0.0025):
    return smooth(w + soft - np.abs(H - h), 0.0, 2 * soft)
