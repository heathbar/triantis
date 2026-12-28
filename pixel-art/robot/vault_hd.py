"""The Vault's sheets (scripts/bosses/vault_art.gd), 128 px a frame: closed,
standing up, standing and walking.

The art is finished: drawn by ../vault-boss/build.py, put through this act's
photo-real pass and grade, and the walks corrected by hand after that (the top
of the box). orig/boss has it like that, so all this does is fit it into the
scene:
  - the flat shadow drawn into it straight under the box goes. It gets one of
    its own, falling away from the sun like everything else's
    (vault_walk_s_shadow.png for vault_walk_s.png, the same frames in the same
    order), worked out from the shape build.py draws it from, a box on four
    legs: shadows_common.cast_slices
  - its black outline is tinted, like the enemies'

The shadows are white: the game draws them in the act's shade. A frame is
CELL px, from TOP px down the art's.

python3 vault_hd.py -> out/boss/vault_*.png
"""
import glob, importlib.util, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from shadows_common import cast_slices, shade
from upgrade_common import tint_outline
from upgrade import RIM_MAX

ORIG = os.path.join(HERE, "orig", "boss")
OUT = os.path.join(HERE, "out", "boss")
FRAME = 128
CELL = (148, 80)
TOP = 66


def _shape():
    """../vault-boss/build.py, whose numbers these are."""
    folder = os.path.join(HERE, "..", "vault-boss")
    sys.path.append(folder)
    spec = importlib.util.spec_from_file_location("vault_build", os.path.join(folder, "build.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


V = _shape()


def ring(x, y, wide):
    """A round thing `wide` px across lying on the ground, as it's seen."""
    a = np.linspace(0, 2 * np.pi, 12, endpoint=False)
    return list(zip(x + np.cos(a) * wide / 2, y + np.sin(a) * wide / 2 * V.KY))


def slices(lift, legs, facing="S", dx=0):
    """The Vault cut into flat slices (cast_slices): its box, `lift` px off the
    ground, on its `legs` (name -> (how far grown, forward, up), as in
    walker_frame). `dx`: shaken that far to the side."""
    out = []
    left, right, front = 30 + dx, 98 + dx, V.GY + V.HALF * V.KY + 1
    for up in range(V.BOX_H + 1):
        out.append((lift + up, [(left, front - V.HALF), (right, front - V.HALF), (right, front), (left, front)]))
    for name, (grow, off, up) in legs.items():
        if grow <= 0:
            continue
        thick = max(grow, 0.35)
        hip, knee, foot = V.leg_points(facing, name, lift, grow, off, up)
        for a, b, wide, narrow in ((hip, knee, 9 * thick, 8 * thick), (knee, foot, 7 * thick, 5 * thick)):
            a, b = np.array(a), np.array(b)
            steps = max(int(np.linalg.norm(b - a) * 2), 1)
            for t in np.linspace(0, 1, steps + 1):
                x, y, z = a + (b - a) * t
                out.append((max(z, 0.0), ring(V.CX + 0.5 + x + dx, V.GY + 0.5 + y * V.KY, wide + (narrow - wide) * t)))
        fx, fy = V.CX + 0.5 + foot[0] + dx, V.GY + 1 + foot[1] * V.KY
        half = 5 * thick + 1
        for z in (0.0, 1.5, 3.0):
            out.append((up + z, [(fx - half, fy - 3), (fx + half, fy - 3), (fx + half, fy), (fx - half, fy)]))
    if facing == "W":        # (drawn as east, then flipped)
        out = [(z, [(FRAME - x, y) for x, y in shape]) for z, shape in out]
    return out


def frames():
    """Every sheet's frames, cut into slices."""
    out = {"closed": [slices(0, {})]}      # (all its frames throw the same one)
    out["rise"] = [slices(lift, {n: (grow, 0.0, 0.0) for n in V.LEGS}, dx=dx) for _ms, grow, lift, dx, _gun in V.RISE]
    for facing in "SNEW":
        walk = [V.gait(k) for k in range(8)]
        out["walk_" + facing.lower()] = [slices(V.STAND + bob, legs, facing) for legs, bob in walk]
        out["stand_" + facing.lower()] = [slices(V.STAND + breath, {n: (1.0, 0.0, 0.0) for n in V.LEGS}, facing)
                                          for breath in (0, 0, -1, -1)]
    return out


def shadow_sheet(cuts):
    w, h = CELL
    sheet = np.zeros((h, w * len(cuts), 4), np.uint8)
    for i, cut in enumerate(cuts):
        alpha = cast_slices(cut, (w, TOP + h))
        assert alpha[:TOP].max() < 0.02 and alpha[-1].max() < 0.02 and alpha[:, -1].max() < 0.02, "it doesn't fit"
        sheet[:, i * w:(i + 1) * w] = shade(alpha[TOP:], "#ffffff")
    return sheet


def fit_in(sheet):
    """The art without the shadow drawn into it, its outline tinted."""
    out = sheet.copy()
    out[sheet[..., 3] < 255] = 0
    for x in range(0, sheet.shape[1], FRAME):
        out[:, x:x + FRAME] = tint_outline(out[:, x:x + FRAME], rim_max=RIM_MAX)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(ORIG, "vault_*.png"))):
        art = np.array(Image.open(path).convert("RGBA"))
        Image.fromarray(fit_in(art), "RGBA").save(os.path.join(OUT, os.path.basename(path)))
    for name, cuts in frames().items():
        Image.fromarray(shadow_sheet(cuts), "RGBA").save(os.path.join(OUT, "vault_%s_shadow.png" % name))
    print("fitted the Vault's sheets into the act")


if __name__ == "__main__":
    main()
