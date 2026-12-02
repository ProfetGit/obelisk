#!/usr/bin/env python3
"""Writes ~/.config/fastfetch/obelisk.txt: a lit/shadow obelisk drawn with
cell-exact block and diagonal glyphs (Alacritty draws these itself)."""
import os

C = 9
SHAFT = 12
TAPER = 4
LEFT8 = " ▏▎▍▌▋▊▉█"
CUT_L, CUT_R = "\ue0bc", "\ue0be"


def row(cells):
    out, col = ["$1"], 0
    for x, colour, ch in sorted(cells):
        out.append(" " * (x - col) + "$" + str(colour) + ch)
        col = x + 1
    return "".join(out) + "$1"


rows = [
    row([(C - 1, 6, CUT_L), (C, 7, CUT_R)]),
    row([(C - 2, 6, CUT_L), (C - 1, 3, "█"), (C, 8, "█"), (C + 1, 7, CUT_R)]),
]
for i in range(SHAFT):
    e = round(TAPER * i / (SHAFT - 1))
    cells = [(C - 2, 1, "█"), (C - 1, 1, "█"), (C, 2, "█"), (C + 1, 2, "█")]
    if e:
        cells += [(C - 3, 5, LEFT8[8 - e]), (C + 2, 2, LEFT8[e])]
    rows.append(row(cells))
rows.append(row([(x, 1 if x < C else 2, "█") for x in range(C - 3, C + 3)]))
rows.append(row([(C - 4, 1, "▄")] + [(x, 1 if x < C else 2, "█") for x in range(C - 3, C + 3)] + [(C + 3, 2, "▄")]))
rows.append(row([(x, 4, "▔") for x in range(C - 8, C + 8)]))

path = os.path.expanduser("~/.config/fastfetch/obelisk.txt")
with open(path, "w") as f:
    f.write("\n".join(rows) + "\n")
print(path)
