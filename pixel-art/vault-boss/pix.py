"""Small fast drawing layer for the Vault build (numpy RGBA + PIL shapes).

Every op takes an optional `only` mask: None, "opaque", "empty", or a colour
(hex) — the op only paints pixels that currently have that colour.
"""
import math
import numpy as np
from PIL import Image, ImageDraw


def rgba(c):
    if c is None:
        return (0, 0, 0, 0)
    if isinstance(c, tuple):
        return c if len(c) == 4 else (*c, 255)
    c = c.lstrip("#")
    if len(c) == 6:
        return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), int(c[6:8], 16))


class Layer:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), np.uint8)

    # --- masks -------------------------------------------------------------
    def _only(self, only):
        if only is None:
            return np.ones((self.h, self.w), bool)
        if only == "opaque":
            return self.a[..., 3] > 0
        if only == "empty":
            return self.a[..., 3] == 0
        cols = only if isinstance(only, (list, set)) else [only]
        m = np.zeros((self.h, self.w), bool)
        for c in cols:
            c = rgba(c)
            m |= np.all(self.a[..., :3] == c[:3], axis=-1) & (self.a[..., 3] > 0)
        return m

    def paint(self, mask, color, only=None):
        m = mask & self._only(only)
        self.a[m] = rgba(color)

    def mask_of(self, color):
        return self._only(color)

    # --- shapes -------------------------------------------------------------
    def _pil(self, fn):
        im = Image.new("L", (self.w, self.h), 0)
        fn(ImageDraw.Draw(im))
        return np.array(im) > 0

    def px(self, x, y, color, only=None):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            m = np.zeros((self.h, self.w), bool)
            m[y, x] = True
            self.paint(m, color, only)

    def rect(self, x0, y0, x1, y1, color, fill=True, only=None):
        x0, x1 = sorted((int(x0), int(x1)))
        y0, y1 = sorted((int(y0), int(y1)))
        m = np.zeros((self.h, self.w), bool)
        cx0, cy0 = max(x0, 0), max(y0, 0)
        cx1, cy1 = min(x1, self.w - 1), min(y1, self.h - 1)
        if cx0 > cx1 or cy0 > cy1:
            return
        if fill:
            m[cy0:cy1 + 1, cx0:cx1 + 1] = True
        else:
            m[cy0:cy1 + 1, cx0:cx1 + 1] = True
            if x1 - x0 >= 2 and y1 - y0 >= 2:
                m[max(y0 + 1, 0):min(y1, self.h), max(x0 + 1, 0):min(x1, self.w)] = False
        self.paint(m, color, only)

    def poly(self, pts, color, only=None):
        pts = [(int(round(x)), int(round(y))) for x, y in pts]
        self.paint(self._pil(lambda d: d.polygon(pts, fill=255, outline=255)), color, only)

    def ellipse(self, x0, y0, x1, y1, color, fill=True, only=None):
        box = [int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))]
        if fill:
            m = self._pil(lambda d: d.ellipse(box, fill=255))
        else:
            m = self._pil(lambda d: d.ellipse(box, outline=255, width=1))
        self.paint(m, color, only)

    def circle(self, cx, cy, r, color, fill=True, only=None):
        """Midpoint circle (diameter 2r+1), crisp at small sizes."""
        cx, cy, r = int(round(cx)), int(round(cy)), int(r)
        pts = set()
        x, y, d = r, 0, 3 - 2 * r
        while y <= x:
            for a, b in ((x, y), (y, x), (-x, y), (-y, x), (x, -y), (y, -x), (-x, -y), (-y, -x)):
                pts.add((cx + a, cy + b))
            if d <= 0:
                d += 4 * y + 6
            else:
                d += 4 * (y - x) + 10
                x -= 1
            y += 1
        m = np.zeros((self.h, self.w), bool)
        if fill:
            rows = {}
            for a, b in pts:
                lo, hi = rows.get(b, (a, a))
                rows[b] = (min(lo, a), max(hi, a))
            for b, (lo, hi) in rows.items():
                if 0 <= b < self.h:
                    m[b, max(lo, 0):min(hi, self.w - 1) + 1] = True
        else:
            for a, b in pts:
                if 0 <= a < self.w and 0 <= b < self.h:
                    m[b, a] = True
        self.paint(m, color, only)

    def line(self, x0, y0, x1, y1, color, only=None):
        x0, y0, x1, y1 = (int(round(v)) for v in (x0, y0, x1, y1))
        m = np.zeros((self.h, self.w), bool)
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            if 0 <= x0 < self.w and 0 <= y0 < self.h:
                m[y0, x0] = True
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy
        self.paint(m, color, only)

    def bar(self, p0, p1, w0, w1, color, only=None):
        """A tapered thick segment from p0 (width w0) to p1 (width w1)."""
        (x0, y0), (x1, y1) = p0, p1
        dx, dy = x1 - x0, y1 - y0
        L = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / L, dx / L
        h0, h1 = (w0 - 1) / 2.0, (w1 - 1) / 2.0
        pts = [(x0 + nx * h0, y0 + ny * h0), (x1 + nx * h1, y1 + ny * h1),
               (x1 - nx * h1, y1 - ny * h1), (x0 - nx * h0, y0 - ny * h0)]
        self.poly(pts, color, only)

    # --- pixel-art ops ------------------------------------------------------
    def outline(self, color, diagonals=False):
        """Outside outline: paint empty pixels touching opaque ones."""
        op = self.a[..., 3] > 0
        n = np.zeros_like(op)
        n[1:, :] |= op[:-1, :]
        n[:-1, :] |= op[1:, :]
        n[:, 1:] |= op[:, :-1]
        n[:, :-1] |= op[:, 1:]
        if diagonals:
            n[1:, 1:] |= op[:-1, :-1]
            n[1:, :-1] |= op[:-1, 1:]
            n[:-1, 1:] |= op[1:, :-1]
            n[:-1, :-1] |= op[1:, 1:]
        self.a[n & ~op] = rgba(color)

    def shift(self, dx, dy):
        out = np.zeros_like(self.a)
        h, w = self.h, self.w
        xs0, xd0 = max(0, -dx), max(0, dx)
        ys0, yd0 = max(0, -dy), max(0, dy)
        cw, ch = w - abs(dx), h - abs(dy)
        out[yd0:yd0 + ch, xd0:xd0 + cw] = self.a[ys0:ys0 + ch, xs0:xs0 + cw]
        self.a = out

    def flip_x(self):
        self.a = self.a[:, ::-1].copy()

    def over(self, other):
        """Composite `other` on top of this layer (hard alpha, plus soft shadow alpha)."""
        src = other.a.astype(np.float32) / 255.0
        dst = self.a.astype(np.float32) / 255.0
        sa, da = src[..., 3:4], dst[..., 3:4]
        oa = sa + da * (1 - sa)
        rgb = np.where(oa > 0, (src[..., :3] * sa + dst[..., :3] * da * (1 - sa)) / np.maximum(oa, 1e-6), 0)
        self.a = (np.concatenate([rgb, oa], -1) * 255 + 0.5).astype(np.uint8)
        return self

    def image(self):
        return Image.fromarray(self.a, "RGBA")


def compose(layers, w, h):
    out = Layer(w, h)
    for l in layers:
        out.over(l)
    return out
