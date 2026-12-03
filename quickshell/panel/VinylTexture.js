// The vinyl record's texture (panel/Art.qml), worked out off the shell's main thread: value noise
// in the palette's colours, between the label and the rim, n x n RGBA. 20-50 ms of arithmetic
// that used to run where the panel draws, so the turning disc stopped for a moment at every new
// track; here it runs in a WorkerScript and only the finished pixels go back.
// in:  {key, n, texture, seed, a, b, d}   a/b/d: accent, accent2, dim as [r, g, b] in 0..1
// out: {key, px}                         px: n*n*4 bytes, RGBA
WorkerScript.onMessage = function (m) {
    const n = m.n;
    const px = new Array(n * n * 4), acc = new Float32Array(n * n * 4);
    const A = m.a, B = m.b, D = m.d, W = [1, 1, 1];
    // hashed lattice value noise, smoothed, summed over octaves
    const hash = (x, y, s) => {
        let h = (x * 374761393 + y * 668265263 + s * 2147483647) | 0;
        h = (h ^ (h >>> 13)) * 1274126177 | 0;
        return ((h ^ (h >>> 16)) >>> 0) / 4294967295;
    };
    const noise = (x, y, s) => {
        const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi;
        const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
        const a = hash(xi, yi, s), b = hash(xi + 1, yi, s), c = hash(xi, yi + 1, s), d = hash(xi + 1, yi + 1, s);
        return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
    };
    const fbm = (x, y, oct, s, veins) => {
        let t = 0, amp = 0.5, f = 1;
        for (let o = 0; o < oct; o++, amp /= 2, f *= 2) {
            const v = noise(x * f, y * f, s + o);
            t += amp * (veins ? Math.abs(v * 2 - 1) : v);
        }
        return t;
    };
    // one layer: noise -> alpha (gain g, bias o) in colour col, painted over the rest
    const layer = (col, freq, oct, g, o, s, op, veins) => {
        for (let y = 0; y < n; y++)
            for (let x = 0; x < n; x++) {
                const al = Math.max(0, Math.min(1, g * fbm(x * freq, y * freq, oct, s, veins) + o)) * op;
                const i = (y * n + x) * 4;
                for (let k = 0; k < 3; k++)
                    acc[i + k] = acc[i + k] * (1 - al) + col[k] * al;
                acc[i + 3] = acc[i + 3] * (1 - al) + al;
            }
    };
    const s = m.seed % 97, k = 180 / n;   // frequencies are the demo's, for its 180px record
    switch (m.texture) {
    case "smoke":
        layer(W, 0.03 * k, 4, 1.6, -0.75, s, 0.55, false);
        break;
    case "nebula":
        layer(B, 0.022 * k, 4, 3, -1.1, s, 1, false);
        layer(D, 0.035 * k, 3, 3, -1.3, s + 7, 0.9, false);
        layer(W, 0.05 * k, 3, 4, -2.3, s + 11, 0.7, false);
        for (let i = 0; i < 40; i++) {   // stars
            const x = Math.floor(hash(i, 1, s) * n), y = Math.floor(hash(i, 2, s) * n), j = (y * n + x) * 4;
            acc[j] = acc[j + 1] = acc[j + 2] = 1;
            acc[j + 3] = 0.5 + hash(i, 3, s) * 0.5;
        }
        break;
    case "ink":
        layer(D, 0.018 * k, 3, -5, 1.5, s, 0.9, true);
        layer(A, 0.03 * k, 4, 2, -0.9, s + 3, 0.6, false);
        break;
    case "lava":
        layer(A, 0.016 * k, 3, -5, 1.6, s, 1, true);
        layer(B, 0.02 * k, 3, -7, 1.4, s, 0.9, true);
        break;
    case "frost":
        layer(W, 0.14 * k, 2, 3, -1.7, s, 0.7, false);
        layer(B, 0.025 * k, 3, 2, -0.9, s + 2, 0.6, false);
        break;
    }
    // keep the ring between the label and the rim
    const c = n / 2;
    for (let y = 0; y < n; y++)
        for (let x = 0; x < n; x++) {
            const r = Math.hypot(x + 0.5 - c, y + 0.5 - c) / c, i = (y * n + x) * 4;
            const al = r > 0.97 || r < 0.42 ? 0 : acc[i + 3];
            px[i] = Math.round(acc[i] * 255);
            px[i + 1] = Math.round(acc[i + 1] * 255);
            px[i + 2] = Math.round(acc[i + 2] * 255);
            px[i + 3] = Math.round(al * 255);
        }
    WorkerScript.sendMessage({ key: m.key, px: px });
};
