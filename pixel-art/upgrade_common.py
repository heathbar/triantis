"""Photo-real pass for hand-made props and characters (the user's art), for
every act: each is lit as one scene (docs/meadow-art-pass.md, "Composition
pass") and has its own settings in pixel-art/<act>/upgrade.py, which is what
the act's scripts import.

Keeps every shape and colour of the original and adds what the photo-real
ground has:
  - soft edges: the dark outline ring becomes a darkened version of the
    colour just inside it (so the prop sits in the scene, not on it)
  - surface relief: the picture's own light and dark read as a height field
    and lit from the top left, a subtle emboss that brings out texture
  - grime: fine mottling, and dirt collecting toward the base
  - props only: a contact shadow on the ground to the bottom right,
    see-through (their long shadow is separate: cast_shadows.py)
The result then goes through the act's grade (harmonize.py does that).

photo_upgrade(rgba uint8) -> rgba uint8 (ungraded): props
actor_upgrade(rgba uint8) -> rgba uint8 (ungraded): enemies and the boss;
                             keeps each sprite's alpha exactly
tint_outline(rgba uint8)  -> rgba uint8: art that's finished but for its black
                             outline

The act's palette and grade are imported by name, so they are the calling
act's own.
"""
import numpy as np
from scipy import ndimage

from palette import INK, hex_rgb

LIGHT = np.array([-0.55, -0.6, 0.58])
LIGHT /= np.linalg.norm(LIGHT)
ACTOR_LIGHT = np.array([-0.2, -0.8, 0.58])  # characters: see actor_upgrade
ACTOR_LIGHT /= np.linalg.norm(ACTOR_LIGHT)


def _luma(rgb):
    return (0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]) / 255.0


def photo_upgrade(img, dirt, rim_max=0.4, seed=0, relief=0.32, grime=0.05, base_dirt=0.16, shadow_alpha=0.45,
                  grain=0.0, grain_sigma=(1.5, 0.4), outline=None, halo=False, volume=0.0):
    """dirt: the ground's colour, collecting toward the base (hex).
    grain: extra material texture for flat-colour art, noise stretched by
    grain_sigma (y, x): long along y for bark, round for leaves or stone. It
    also feeds the relief, so it catches the light.
    outline (top, bottom): for art with a thick black line round it, that
    line tinted like a character's (see actor_upgrade; rim_max too), instead
    of only its outer pixels softened. halo: bright specks on the silhouette,
    left over from cutting it out, take the colour just inside. volume: how
    much the whole prop is lit as one round body, for art shaded the same on
    both sides."""
    rng = np.random.default_rng(seed)
    a = img[..., 3] >= 128
    rgb = img[..., :3].astype(float)
    h, w = a.shape
    if halo:
        specks = _specks(rgb, a)
        rgb[specks] = _near_mean(rgb, a & ~_edge(a))[0][specks]
    L = _luma(rgb)
    line = behind = np.zeros_like(a)
    if outline:
        edge = _edge(a)
        line = edge & (L < 0.24)
        behind = _edge(a & ~edge) & (L < 0.24) & ndimage.binary_dilation(line)
        inside, found = _near_mean(rgb, a & ~line & ~behind)
        line, behind = line & found, behind & found
        rgb[line | behind] = inside[line | behind]
        L = _luma(rgb)
    # Soft edges: dark silhouette pixels take the colour just inside, darkened.
    for _ in range(2):
        pad = np.pad(a, 1)
        edge = a & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
        dark_edge = edge & (L < 0.2)
        if not dark_edge.any():
            break
        inner = a & ~dark_edge
        acc = np.zeros_like(rgb)
        cnt = np.zeros((h, w))
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == dy == 0:
                    continue
                src = np.roll(np.roll(inner, dy, 0), dx, 1)
                col = np.roll(np.roll(rgb, dy, 0), dx, 1)
                acc += col * src[..., None]
                cnt += src
        fill = dark_edge & (cnt > 0)
        rgb[fill] = acc[fill] / cnt[fill][:, None] * 0.58
        L = _luma(rgb)
        if not (dark_edge & ~fill).any():
            break
    if grain:
        g = ndimage.gaussian_filter(rng.standard_normal((h, w)), grain_sigma)
        g /= g.std() + 1e-9
        rgb *= (1 + grain * g)[..., None]
        L = _luma(rgb)
    if volume:
        nv = _slope(ndimage.gaussian_filter(np.sqrt(ndimage.distance_transform_edt(a)) * 2.0, 1.0))
        rgb *= (1 + volume * ((nv * LIGHT).sum(-1) - LIGHT[2]))[..., None]
        L = _luma(rgb)
    # Surface relief from the picture's own shading.
    height = ndimage.gaussian_filter(L, 0.7) * 3.0
    gx = np.gradient(height, axis=1)
    gy = np.gradient(height, axis=0)
    n = np.stack([-gx, -gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    lambert = (n * LIGHT).sum(-1)
    flat = LIGHT[2]
    rgb *= (1 + relief * (lambert - flat))[..., None]
    # Grime: fine mottling, and dirt toward the base of the prop.
    mott = ndimage.gaussian_filter(rng.standard_normal((h, w)), 0.8)
    mott /= mott.std() + 1e-9
    rgb *= (1 + grime * mott)[..., None]
    ys = np.nonzero(a.any(1))[0]
    if len(ys):
        top, bottom = ys.min(), ys.max()
        t = np.clip((np.arange(h) - (bottom - (bottom - top) * 0.3)) / max((bottom - top) * 0.3, 1), 0, 1)
        cover = (t[:, None] * np.clip(0.6 + 0.5 * mott, 0, 1)) * base_dirt
        rgb = rgb * (1 - cover[..., None]) + np.array(hex_rgb(dirt), float) * cover[..., None]
    if outline:
        shaded, _ = _near_mean(rgb, a & ~line & ~behind)
        up = np.clip(0.5 + _slope(ndimage.gaussian_filter(np.sqrt(ndimage.distance_transform_edt(a)) * 2.0, 1.0))[..., 1]
                     / 1.4, 0, 1)
        rgb[line] = _outline(shaded, outline[0] * (1 - up) + outline[1] * up, 0.1, rim_max)[line]
        rgb[behind] = (shaded * 0.88)[behind]
    out = np.zeros_like(img)
    out[..., :3] = np.clip(np.round(rgb), 0, 255)
    out[..., 3] = np.where(a, 255, 0)
    # Contact shadow: the prop's lower part, shifted down-right and softened.
    if len(ys):
        low = a & (np.arange(h)[:, None] > top + (bottom - top) * 0.55)
        sh = np.zeros((h, w))
        sh[2:, 3:] = low[:-2, :-3]
        sh = ndimage.gaussian_filter(sh.astype(float), 1.1) * 1.3
        sh = np.clip(sh, 0, 1) * (~a)
        put = sh > 0.05
        out[put, :3] = hex_rgb(INK)
        out[put, 3] = np.clip(sh[put] * shadow_alpha * 255, 0, 255).astype(np.uint8)
    return out


def _part_domes(orig, a):
    """Each part (a connected run of similar colours: colours binned by
    lightness and hue, so the same part gets the same bin in every frame)
    as its own rounded bump."""
    from grade import to_oklab
    lab = to_oklab(orig.reshape(-1, 3).astype(float)).reshape(orig.shape)
    hue = np.arctan2(lab[..., 2], lab[..., 1])
    chroma = np.hypot(lab[..., 1], lab[..., 2])
    lbin = np.clip((lab[..., 0] * 5).astype(int), 0, 4)
    hbin = np.where(chroma < 0.03, 8, ((hue + np.pi) / (2 * np.pi) * 8).astype(int) % 8)
    label = np.where(a, lbin * 9 + hbin, -1)
    dome = np.zeros(a.shape)
    for v in np.unique(label[a]):
        comps, n = ndimage.label(label == v)
        for k in range(1, n + 1):
            part = comps == k
            if part.sum() < 4:
                continue
            d = ndimage.distance_transform_edt(part)
            dome = np.where(part, np.sqrt(d), dome)
    return ndimage.gaussian_filter(dome, 0.5)


def _edge(a):
    """The opaque pixels with a clear one above, below, left or right."""
    pad = np.pad(a, 1)
    return a & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])


def _near_mean(rgb, known, sigma=0.9):
    """Every pixel's average of the `known` colours round it (the nearest
    count most), and where there were any to average."""
    seen = ndimage.gaussian_filter(known.astype(float), sigma, mode="constant")
    mean = np.stack([ndimage.gaussian_filter(rgb[..., i] * known, sigma, mode="constant") for i in range(3)], -1)
    return mean / np.maximum(seen, 1e-9)[..., None], seen > 1e-6


def _specks(rgb, a, lamps=False):
    """Silhouette pixels clearly brighter than the art behind them, or paler
    (a white fleck on a cream belly): what cutting the art out left behind.
    `lamps`: strongly coloured ones aren't, they're part of the art."""
    from grade import to_oklab
    edge = _edge(a)
    core, has_core = _near_mean(rgb, a & ~edge)
    here, there = to_oklab(rgb), to_oklab(core)
    chroma, core_chroma = np.hypot(here[..., 1], here[..., 2]), np.hypot(there[..., 1], there[..., 2])
    bright = here[..., 0] > there[..., 0] * 1.1
    pale = (here[..., 0] > there[..., 0] + 0.02) & (core_chroma > 0.03) & (chroma < core_chroma * 0.6)
    if lamps:
        bright &= chroma < 0.08
    return edge & has_core & (bright | pale)


def _outline(shaded, dark, ink, lightest):
    """An outline's colour: `shaded` at `dark` of its lightness (at most
    `lightest`, so a cream face still gets a line round it), leant toward the
    act's ink by `ink`."""
    from grade import to_oklab, from_oklab
    lab = to_oklab(np.clip(shaded, 0, 255))
    L = np.maximum(lab[..., 0], 1e-3)
    k = np.minimum(L * dark, lightest) / L
    lab = lab * np.stack([k, k ** 0.5, k ** 0.5], -1)
    return from_oklab(lab * (1 - ink) + to_oklab(np.array(hex_rgb(INK), float)) * ink)


def _slope(height):
    """Unit surface normals of a height field."""
    gx, gy = np.gradient(height, axis=1), np.gradient(height, axis=0)
    n = np.stack([-gx, -gy, np.ones_like(gx)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def actor_upgrade(img, dirt, sky_tint, rim_max=0.4, added_line=None, rim=(0.8, 0.66), second_rim=0.9, rim_ink=0.12,
                  halo=True, lamps=False, close=True, black=0.2, volume=0.38, relief=0.5, grime=0.06, base_dirt=0.12,
                  spec=0.7, sky=0.14, occlusion=0.24, texture=0.07, parts=0.3, still=False):
    """Photo-real pass for animated characters (enemies, the boss).

    Like photo_upgrade, but made to survive animation and stay readable:
      - the outline stays, but tinted: each outline pixel becomes the shaded
        colour just inside it, darkened by `rim` (top edge, bottom edge) and
        leant toward the act's ink by `rim_ink`, at most `rim_max` light
        (OKLab; a little darker than the act's ground). Dark enough to stand
        out from the busy ground, but a brown line on the ram and a green
        one on the frog, not the same black round everything. A second dark
        ring inside the first is lighter: `second_rim`. `added_line`: the
        exact colour of an outline added to some of the art, whose pixels
        are never specks (below). `close`: one that runs most of the way
        round gets its gaps closed (not on something with thin pale parts,
        like a rat's tail). `black`: how light (0-1) its pixels can be; lower
        for art whose thin limbs are nearly as dark as their outline
      - bright specks on the silhouette (`halo`, left over from cutting the
        art out) join the outline. `lamps`: not the coloured ones, on art with
        little lights there (a robot's antenna)
      - volume: the silhouette read as a rounded body (its distance from the
        edge as height), so it looks solid
      - light mostly from above (ACTOR_LIGHT) and a lift on the parts that
        face the sky, in the sun's colour (`sky_tint`): enemies are mirrored
        to face left, and light from the side would swap sides with them.
        One that's never mirrored or turned (`still`: a building) is lit from
        the top left, like the scenery
      - relief from the art's own shading, glints on bare metal (never on
        the silhouette, where they read as white specks)
      - grime keyed to each pixel's original colour, not its position, so it
        moves with the body from frame to frame instead of shimmering
      - no baked shadow: enemies flip and their hitboxes come from their
        opaque pixels, so their shadows are drawn in the game instead
    """
    light = LIGHT if still else ACTOR_LIGHT
    a = img[..., 3] >= 128
    rgb = img[..., :3].astype(float)
    orig = img[..., :3].astype(np.int64)
    h, w = a.shape
    L = _luma(rgb)
    # The outline: dark silhouette pixels, the dark ring right behind them,
    # and bright specks. It is painted last; till then it takes the colour
    # just inside, so its black doesn't shade what it surrounds.
    edge = _edge(a)
    line = edge & (L < black)
    if close and line.sum() > 0.6 * edge.sum():
        line = edge.copy()  # an outline drawn all the way round: close its gaps
    behind = _edge(a & ~edge) & (L < black) & ndimage.binary_dilation(line)
    if halo:
        body = a if added_line is None else a & ~(edge & (orig == np.array(added_line)).all(-1))
        specks = _specks(rgb, body, lamps)
        specks |= _specks(rgb, body & ~specks, lamps) & ndimage.binary_dilation(specks, np.ones((3, 3)))
        line |= specks & edge
        behind |= specks & ~edge
    inside, found = _near_mean(rgb, a & ~line & ~behind)
    line &= found
    behind &= found
    ring = line | behind
    rgb[ring] = inside[ring]
    # Dark lines inside the art soften the same way, by a third, so they
    # don't end up heavier than the outline.
    inner_line = a & ~ring & (L < black)
    around, near = _near_mean(rgb, a & ~ring & (L >= black))
    soften = inner_line & near
    rgb[soften] = rgb[soften] * 0.67 + around[soften] * 0.5 * 0.33
    base = np.where(a[..., None], rgb, 0)
    # Volume from the silhouette.
    dist = ndimage.distance_transform_edt(a)
    nv = _slope(ndimage.gaussian_filter(np.sqrt(dist) * 2.0, 1.0))
    rgb *= (1 + volume * ((nv * light).sum(-1) - light[2]))[..., None]
    # Each part rounded on its own (panels, bands, limbs).
    if parts:
        n = _slope(_part_domes(np.round(base).astype(np.int64), a) * 2.0)
        rgb *= (1 + parts * ((n * light).sum(-1) - light[2]))[..., None]
    # Occlusion: the underside and the narrow bits near the ground (legs,
    # gaps between them) sit in shade.
    near_edge = np.clip(1 - dist / 3.0, 0, 1)
    lower = np.clip((np.arange(h)[:, None] - h * 0.5) / (h * 0.5), 0, 1)
    rgb *= (1 - occlusion * near_edge * (0.25 + 0.75 * lower))[..., None]
    # The sky: parts facing up near the silhouette catch a little sunlight.
    up = np.clip(-nv[..., 1] / 0.8, 0, 1) * np.clip(1.6 - dist / 3.0, 0, 1)
    rgb *= 1 + sky * up[..., None] * np.array(sky_tint)
    # Relief and metal glints from the art's own shading.
    n = _slope(ndimage.gaussian_filter(_luma(np.where(a[..., None], rgb, inside)), 0.6) * 3.0)
    rgb *= (1 + relief * ((n * light).sum(-1) - light[2]))[..., None]
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = (mx - mn) / np.maximum(mx, 1)
    metal = a & ~edge & (sat < 0.22) & (mx > 110)
    half = (light + np.array([0, 0, 1.0])) / np.linalg.norm(light + np.array([0, 0, 1.0]))
    glint = np.clip((n * half).sum(-1), 0, 1) ** 18 * spec * 255 * metal
    rgb += glint[..., None]
    # Grime keyed to the original colour (stable across animation frames),
    # and surface texture keyed to the colour and its neighbours' (so it
    # follows the parts it belongs to as they move).
    key = (orig[..., 0] * 73856093) ^ (orig[..., 1] * 19349663) ^ (orig[..., 2] * 83492791)
    jitter = (np.mod(key, 1000) / 1000.0 - 0.5) * 2
    rgb *= (1 + grime * jitter)[..., None]
    up_px = np.roll(orig, 1, 0)
    left = np.roll(orig, 1, 1)
    key2 = key ^ (up_px[..., 0] * 2654435761 + up_px[..., 2] * 97) ^ (left[..., 1] * 40503)
    tex = (np.mod(np.abs(key2), 997) / 997.0 - 0.5) * 2
    rgb *= (1 + texture * tex)[..., None]
    ys = np.nonzero(a.any(1))[0]
    if len(ys):
        top, bottom = ys.min(), ys.max()
        t = np.clip((np.arange(h) - (bottom - (bottom - top) * 0.25)) / max((bottom - top) * 0.25, 1), 0, 1)
        cover = t[:, None] * base_dirt * np.ones((1, w))
        rgb = rgb * (1 - cover[..., None]) + np.array(hex_rgb(dirt), float) * cover[..., None]
    # The outline, last: the finished colours inside it, darkened.
    shaded, _ = _near_mean(rgb, a & ~ring)
    t = np.clip(0.5 + nv[..., 1] / 1.4, 0, 1)      # 0 on a top edge, 1 on a bottom one
    rgb[line] = _outline(shaded, rim[0] * (1 - t) + rim[1] * t, rim_ink, rim_max)[line]
    rgb[behind] = (shaded * second_rim)[behind]
    out = np.zeros_like(img)
    out[..., :3] = np.clip(np.round(rgb), 0, 255)
    out[..., 3] = img[..., 3]   # never change an enemy's alpha (hitboxes come from it)
    return out


def tint_outline(img, rim_max=0.4, rim=(0.8, 0.66), rim_ink=0.12, black=0.2):
    """Art that has been through all this already (graded and all), with its
    outline tinted the way actor_upgrade does it and nothing else changed."""
    a = img[..., 3] == 255
    rgb = img[..., :3].astype(float)
    line = _edge(a) & (_luma(rgb) < black)
    shaded, found = _near_mean(rgb, a & ~line)
    nv = _slope(ndimage.gaussian_filter(np.sqrt(ndimage.distance_transform_edt(a)) * 2.0, 1.0))
    t = np.clip(0.5 + nv[..., 1] / 1.4, 0, 1)      # 0 on a top edge, 1 on a bottom one
    out = img.copy()
    line &= found
    out[line, :3] = np.clip(np.round(_outline(shaded, rim[0] * (1 - t) + rim[1] * t, rim_ink, rim_max)), 0, 255)[line]
    return out
