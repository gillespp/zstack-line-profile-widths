"""Make the synthetic example stack: 4 cells x 3 rows of blurred disks of known diameter.

Rows 1, 2 and 3 are in focus in planes 1, 2 and 3. Needs numpy, scipy and tifffile.
"""
import csv
import numpy as np
import tifffile
from scipy.ndimage import gaussian_filter

PX = 0.0313                       # um per pixel
BLUR = 0.209                      # FWHM of the blur, um
F = 5                             # oversampling
ROWS = {1: (0.42, 0.70), 2: (0.36, 0.58), 3: (0.22, 0.45)}   # true diameter, spacing (um)
H, W = 260, 300
rng = np.random.default_rng(1)

stack = np.zeros((3, H, W))
lines, truth = [], []
for cell in range(4):
    x0, y0 = 75 + 150 * (cell % 2), 40 + 130 * (cell // 2)
    for row, (d, sp) in ROWS.items():
        y = y0 + 30 * (row - 1)
        big = np.zeros((H * F, W * F), dtype=np.float32)
        yy, xx = np.mgrid[0:H * F, 0:W * F]
        for k in range(-2, 3):
            cx, cy = (x0 + k * sp / PX + 0.5) * F, (y + 0.5) * F
            big[(xx - cx) ** 2 + (yy - cy) ** 2 <= (d / 2 / PX * F) ** 2] = 1
        big = gaussian_filter(big, BLUR / 2.3548 / PX * F)
        img = big.reshape(H, F, W, F).mean((1, 3))
        for z in range(3):
            stack[z] += img * 9000 * (1 if z == row - 1 else 0.05)
        half = 1.45 * sp / PX
        lines.append((f"C{cell + 1}R{row}", row, round(x0 - half, 1), y, round(x0 + half, 1), y))
        truth.append((f"C{cell + 1}R{row}", d, sp))
stack = rng.poisson(stack / 2) * 2.0
tifffile.imwrite("example_stack.tif", stack.clip(0, 65535).astype(np.uint16), imagej=True,
                 resolution=(1 / PX, 1 / PX), metadata={"unit": "micron", "axes": "ZYX"})
for name, head, data in (("example_lines.csv", "Line_Label,Slice,X1,Y1,X2,Y2", lines),
                         ("example_truth.csv", "Line_Label,True_diameter_um,Spacing_um", truth)):
    with open(name, "w", newline="") as f:
        f.write(head + "\n")
        csv.writer(f, lineterminator="\n").writerows(data)
