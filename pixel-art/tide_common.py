"""Helpers shared by every act's tide art (pixel-art/<act>/tide_hd.py; the
tide's looks are scripts/braid/tide_looks/). Import it with the pixel-art
folder on the path:  sys.path.insert(0, os.path.join(HERE, ".."))"""
import numpy as np

SS = 4  # supersampling


def periodic_noise(shape, beta, rng, low_cut=1.0):
    """Fractal noise that wraps in both axes (FFT-filtered white noise), -1..1-ish."""
    h, w = shape
    fy = np.fft.fftfreq(h)[:, None] * h
    fx = np.fft.fftfreq(w)[None, :] * w
    f = np.hypot(fx, fy)
    f[0, 0] = 1.0
    amp = 1.0 / np.maximum(f, low_cut) ** beta
    amp[0, 0] = 0.0
    spec = amp * np.exp(2j * np.pi * rng.random((h, w)))
    n = np.real(np.fft.ifft2(spec))
    return n / (np.abs(n).max() + 1e-9)


def sample(field, ys, xs):
    """Bilinear, wrapping lookup of `field` at float coordinates."""
    h, w = field.shape
    y0 = np.floor(ys).astype(int)
    x0 = np.floor(xs).astype(int)
    fy, fx = ys - y0, xs - x0
    y0 %= h
    x0 %= w
    y1, x1 = (y0 + 1) % h, (x0 + 1) % w
    return (field[y0, x0] * (1 - fy) * (1 - fx) + field[y0, x1] * (1 - fy) * fx
            + field[y1, x0] * fy * (1 - fx) + field[y1, x1] * fy * fx)


def ramp(t, stops):
    """Colour at `t` (0..1, any shape) along `stops`: [(t, (r, g, b)), ...]."""
    t = np.clip(t, 0, 1)
    xs = [s[0] for s in stops]
    return np.stack([np.interp(t, xs, [s[1][c] for s in stops]) for c in range(3)], -1)


def lit(height, strength):
    """Lambert-ish shade of a wrapping height field, lit from the top left
    like every act: ~1 flat, more on slopes facing the light."""
    gy, gx = np.gradient(np.pad(height, 1, mode="wrap"))
    gy, gx = gy[1:-1, 1:-1], gx[1:-1, 1:-1]
    return 1.0 - (gx + gy) * strength


def down(rgba, ss=SS):
    """Supersampled float RGBA (alpha 0..1) -> uint8, colour averaged over
    the covered subpixels."""
    H, W, _ = rgba.shape
    h, w = H // ss, W // ss
    a = rgba[..., 3]
    cov = a.reshape(h, ss, w, ss).mean((1, 3))
    col = (rgba[..., :3] * a[..., None]).reshape(h, ss, w, ss, 3).sum((1, 3))
    col /= np.maximum(a.reshape(h, ss, w, ss).sum((1, 3))[..., None], 1e-6)
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = np.clip(np.round(col), 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(np.round(cov * 255), 0, 255).astype(np.uint8)
    return out


def opaque(rgb):
    out = np.zeros(rgb.shape[:2] + (4,), np.uint8)
    out[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
    out[..., 3] = 255
    return out
