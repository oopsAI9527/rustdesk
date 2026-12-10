"""Measurements on a screenshot of the remote page (#17517 e2e).

  shot.py measure <png> <dpr>   one line: screen size, the black safe-area strips, the wheel's vertical
                                border columns and the white mouse icons of the left/right buttons,
                                in the bottom part and in the top part of the screen
  shot.py rightbtn <png> <dpr>  "x y" center of the rightmost mouse-button icon

The remote page paints the SafeArea's padding black (kColorCanvas) and the canvas around the remote
image #212121; the host's desktop is blue. The wheel's borders are white at 70% over a dark fill.
"""
import sys

from PIL import Image


def load(path):
    im = Image.open(path).convert("RGB")
    return im, im.load(), im.size


def black(p):
    return max(p) <= 3


def strips(px, w, h):
    y = h // 5
    left = next((x for x in range(w) if not black(px[x, y])), w)
    right = next((x for x in range(w) if not black(px[w - 1 - x, y])), w)
    x = w // 5
    top = next((y for y in range(h) if not black(px[x, y])), h)
    return left, right, top


def groups(cols):
    out = []
    for c in cols:
        if out and c == out[-1][1] + 1:
            out[-1][1] = c
        else:
            out.append([c, c])
    return out


def wheel(px, w, h, dpr):
    # The wheel's side borders are straight vertical lines about 112 dp long (162 dp minus the rounded
    # ends); keep the columns in the right half whose longest light run is at least 90 dp.
    def light(p):
        return min(p) >= 140 and max(p) - min(p) <= 40

    cols = []
    for x in range(w // 2, w):
        best = run = 0
        for y in range(h):
            run = run + 1 if light(px[x, y]) else 0
            best = max(best, run)
        if best >= 90 * dpr:
            cols.append(x)
    return groups(cols)


def icons(px, w, h, dpr, top=False):
    # The mouse icons are solid white blocks about 25 x 30 dp, looked for in the bottom part of the
    # screen, or with top=True in the top part.
    y0, y1 = (0, int(h * 0.4)) if top else (int(h * 0.6), h)

    def white(p):
        return min(p) >= 245

    cols = [x for x in range(w) if 12 * dpr <= sum(white(px[x, y]) for y in range(y0, y1)) <= 34 * dpr]
    out = []
    for g in groups(cols):
        ys = [y for x in range(g[0], g[1] + 1) for y in range(y0, y1) if white(px[x, y])]
        out.append((g[0], g[1], min(ys), max(ys)))
    return out


def main():
    cmd, path, dpr = sys.argv[1], sys.argv[2], float(sys.argv[3])
    _, px, (w, h) = load(path)
    if cmd == "measure":
        left, right, top = strips(px, w, h)
        wg = wheel(px, w, h, dpr)
        ig = icons(px, w, h, dpr)
        dp = lambda v: f"{v / dpr:.1f}dp"
        wheel_s = ",".join(f"{a}-{b}" for a, b in wg) or "none"
        wheel_gap = f" wheel_right_gap={dp(w - 1 - wg[-1][1])}" if len(wg) >= 2 else ""
        icon_s = ",".join(f"x{a}-{b}/y{c}-{d}" for a, b, c, d in ig) or "none"
        icon_gap = f" icon_bottom_gap={dp(h - 1 - max(d for *_, d in ig))}" if ig else ""
        tg = icons(px, w, h, dpr, top=True)
        top_s = ",".join(f"x{a}-{b}/y{c}-{d}" for a, b, c, d in tg) or "none"
        print(f"screen={w}x{h} black_left={left}({dp(left)}) black_right={right}({dp(right)}) "
              f"black_top={top}({dp(top)}) wheel_border_cols={wheel_s}{wheel_gap} "
              f"mouse_icons={icon_s}{icon_gap} top_mouse_icons={top_s}")
        return 0
    if cmd in ("rightbtn", "leftbtn"):
        ig = icons(px, w, h, dpr)
        if not ig:
            return 1
        a, b, c, d = max(ig) if cmd == "rightbtn" else min(ig)
        print((a + b) // 2, (c + d) // 2)
        return 0
    return 2


if __name__ == "__main__":
    sys.exit(main())
