#!/usr/bin/env python3
# appcal.py <screenshot> <V1|V2> : finds the coloured box (30-40 % of the display in both directions) and prints origin and size of the remote picture on the controller's screen
import sys, numpy as np
from PIL import Image
a = np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(int); r, g, b = a[..., 0], a[..., 1], a[..., 2]
m = (r > 200) & (abs(g - 128) < 45) & (b < 70) if sys.argv[2] == 'V1' else (abs(r - 128) < 45) & (g < 70) & (b > 200)
ys, xs = np.nonzero(m)
if len(xs) < 200: print('none', len(xs)); sys.exit(1)
cx, cy = m.sum(0), m.sum(1); X, Y = np.nonzero(cx > cx.max() * .5)[0], np.nonzero(cy > cy.max() * .5)[0]; x0, x1, y0, y1 = X[0], X[-1], Y[0], Y[-1]
W, H = (x1 - x0 + 1) / .1, (y1 - y0 + 1) / .1; print('%.1f %.1f %.1f %.1f' % (x0 - .3 * W, y0 - .3 * H, W, H))
