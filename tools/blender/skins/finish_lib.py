"""Shared maths and bake helpers for the Coin finish skins (no monster data here; background Blender only).

The finishes use the Velvet Moth method (docs/art/vampire/skins/README.md) adapted to the defaults that carry no
vertex-colour paint: the default's baked Color texture IS the painted structure (strands, edge light, cavity, AO), so
it is translated region by region to a new palette in Oklab (soft assignment between anchor colours, gamut-mapped),
then a per-skin detail pass is added using the mesh's own UV-space geometry maps (world position and normal baked
onto the existing UVs). Mesh, UVs, rig and weights are never touched.
"""

import numpy as np

# ---- colour -----------------------------------------------------------------------------------------------

_M1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929], [0.2119034982, 0.6806995451, 0.1073969566], [0.0883024619, 0.2817188376, 0.6299787005]])
_M2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468], [1.9779984951, -2.4285922050, 0.4505937099], [0.0259040371, 0.7827717662, -0.8086757660]])
_M2I = np.array([[1.0, 0.3963377774, 0.2158037573], [1.0, -0.1055613458, -0.0638541728], [1.0, -0.0894841775, -1.2914855480]])
_M1I = np.array([[4.0767416621, -3.3077115913, 0.2309699292], [-1.2684380046, 2.6097574011, -0.3413193965], [-0.0041960863, -0.7034186147, 1.7076147010]])


def srgb_to_lin(c):
    c = np.asarray(c, dtype=np.float64)
    return np.where(c <= 0.04045, c / 12.92, ((np.clip(c, 0, None) + 0.055) / 1.055) ** 2.4)


def lin_to_srgb(c):
    c = np.clip(np.asarray(c, dtype=np.float64), 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def hex_lin(h):
    h = h.lstrip("#")
    return srgb_to_lin(np.array([int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]))


def lin_hex(rgb):
    s = np.round(lin_to_srgb(rgb) * 255).astype(int)
    return "#%02X%02X%02X" % tuple(s)


def to_oklab(rgb):
    return np.cbrt(np.asarray(rgb, dtype=np.float64) @ _M1.T) @ _M2.T


def from_oklab(lab):
    return np.clip(((np.asarray(lab, dtype=np.float64) @ _M2I.T) ** 3) @ _M1I.T, 0.0, 1.0)


def translate(rgb_lin, anchors, sigma=0.075, tame=0.05):
    """Oklab soft-assignment translation. anchors = [(old_hex, new_hex), ...] (old = a colour of the default
    texture, new = the finish colour). Each texel takes new + (texel - old) of the nearby anchors, weighted by
    closeness, so gradients, edge light and AO structure survive in the new palette."""
    lab = to_oklab(rgb_lin)
    olds = [to_oklab(hex_lin(o)) for o, _ in anchors]
    news = [to_oklab(hex_lin(n)) for _, n in anchors]
    d = np.stack([np.linalg.norm(lab - o, axis=1) for o in olds], axis=1)
    e = (d / sigma) ** 2
    w = np.exp(-(e - e.min(axis=1, keepdims=True)))
    w /= w.sum(axis=1, keepdims=True)

    def soft(delta):
        c = np.linalg.norm(delta[:, 1:], axis=1, keepdims=True)
        k = np.tanh(c / tame) * tame / np.maximum(c, 1e-9)
        return np.concatenate([delta[:, :1], delta[:, 1:] * k], axis=1)

    out = sum(w[:, i : i + 1] * (news[i] + soft(lab - olds[i])) for i in range(len(olds)))
    out[:, 0] = np.clip(out[:, 0], 0.0, 1.0)
    for _ in range(12):  # gamut map: pull chroma toward grey until every channel is inside [0, 1]
        raw = ((out @ _M2I.T) ** 3) @ _M1I.T
        bad = ((raw < 0) | (raw > 1)).any(axis=1)
        if not bad.any():
            break
        out[bad, 1:] *= 0.85
    return from_oklab(out)


def kmeans_oklab(rgb_lin, k=10, iters=18, seed=3):
    lab = to_oklab(rgb_lin)
    rng = np.random.default_rng(seed)
    cen = lab[rng.choice(len(lab), k, replace=False)]
    for _ in range(iters):
        d = ((lab[:, None, :] - cen[None]) ** 2).sum(-1)
        a = d.argmin(1)
        for i in range(k):
            if (a == i).any():
                cen[i] = lab[a == i].mean(0)
    frac = np.bincount(a, minlength=k) / len(a)
    return [(lin_hex(from_oklab(cen[i : i + 1])[0]), float(frac[i])) for i in np.argsort(-frac)]


# ---- procedural fields (pure numpy, deterministic) ----------------------------------------------------------

_MASK = 0xFFFFFFFF


def _hash(ix, iy, iz, seed):
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + iz.astype(np.int64) * 2147483629 + seed * 1442695041) & _MASK
    h = ((h ^ (h >> 13)) * 1274126177) & _MASK
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF) / float(0xFFFFFF)


def vnoise(p, freq=1.0, seed=0, aniso=(1.0, 1.0, 1.0)):
    """Smooth value noise in [0,1]; p is (N,3)."""
    q = p * (np.asarray(aniso) * freq)
    i = np.floor(q)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                wgt = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + wgt * _hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return out


def fbm(p, freq=1.0, octaves=3, seed=0, aniso=(1.0, 1.0, 1.0)):
    s, a, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        s = s + a * vnoise(p, freq * 2**o, seed + o * 17, aniso)
        tot += a
        a *= 0.5
    return s / tot


def voronoi(p, scale=1.0, seed=0, jitter=0.9):
    """F1, F2 distances (in cell units / scale) and the random value of the nearest cell."""
    q = p * scale
    i = np.floor(q)
    f1 = np.full(len(q), 9.0)
    f2 = np.full(len(q), 9.0)
    rid = np.zeros(len(q))
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i + np.array([dx, dy, dz])
                jit = np.stack([_hash(c[:, 0], c[:, 1], c[:, 2], seed + k) for k in (1, 2, 3)], axis=1)
                pt = c + 0.5 + (jit - 0.5) * jitter
                d = np.linalg.norm(q - pt, axis=1)
                r = _hash(c[:, 0], c[:, 1], c[:, 2], seed + 9)
                closer = d < f1
                f2 = np.where(closer, f1, np.minimum(f2, d))
                rid = np.where(closer, r, rid)
                f1 = np.where(closer, d, f1)
    return f1 / scale, f2 / scale, rid


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(base, color, amt):
    """base (N,3) linear rgb, color hex or (3,), amt (N,) 0..1."""
    c = hex_lin(color) if isinstance(color, str) else np.asarray(color)
    return base + (c[None, :] - base) * np.clip(amt, 0, 1)[:, None]
