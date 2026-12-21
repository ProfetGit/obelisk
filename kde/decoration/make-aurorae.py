#!/usr/bin/env python3
import json, os, sys, math

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.local/share/aurorae/themes/Obelisk")
NAME = "Obelisk"

BASE = "#161619"
HOVER = "#2a2a30"
PRESS = "#24242a"
TEXT = "#e7e7ea"
DIM = "#a0a0a8"
FAINT = "#62626a"
DANGER = "#d0605e"
DANGER_PRESS = "#b4504e"

P = 24
T = 36
R = 10
CW = 8
SHADOW = 0.42
SHADOW_INACTIVE = 0.26
OUTLINE = 0.065

LW = P + R
TOPH = P + T
BOTH = P
W = LW + CW + LW
H = TOPH + CW + BOTH

GLYPH = {
    "minimize": "M7 12h10",
    "maximize": "M8.5 7h7a1.5 1.5 0 0 1 1.5 1.5v7a1.5 1.5 0 0 1-1.5 1.5h-7A1.5 1.5 0 0 1 7 15.5v-7A1.5 1.5 0 0 1 8.5 7z",
    "restore": "M7.5 10h6a1.5 1.5 0 0 1 1.5 1.5v5a1.5 1.5 0 0 1-1.5 1.5h-6A1.5 1.5 0 0 1 6 16.5v-5A1.5 1.5 0 0 1 7.5 10z M10 7h6.5A1.5 1.5 0 0 1 18 8.5V14",
    "close": "M6.5 6.5l11 11 M17.5 6.5l-11 11",
    "keepabove": "M7 14.5l5-5 5 5",
    "keepbelow": "M7 9.5l5 5 5-5",
    "alldesktops": "M12 8.5a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7z",
    "help": "M9.5 9.5a2.5 2.5 0 1 1 3.6 2.2c-.7.4-1.1.9-1.1 1.8 M12 16.6v.1",
    "shade": "M7 9h10 M9.5 13h5",
}


def stops(a, n=9, lo=0.0):
    out = []
    for i in range(n + 1):
        t = i / n
        v = a * (1 - t) ** 2.6
        out.append(f'<stop offset="{lo + (1 - lo) * t:.4f}" stop-color="#000" stop-opacity="{v:.4f}"/>')
    return "".join(out)


def tile_defs(pre, a):
    d = []
    d.append(f'<linearGradient id="{pre}-gl" x1="{P}" y1="0" x2="0" y2="0" gradientUnits="userSpaceOnUse">{stops(a)}</linearGradient>')
    d.append(f'<linearGradient id="{pre}-gr" x1="{P}" y1="0" x2="0" y2="0" gradientUnits="userSpaceOnUse">{stops(a)}</linearGradient>')
    d.append(f'<linearGradient id="{pre}-gt" x1="0" y1="{P}" x2="0" y2="0" gradientUnits="userSpaceOnUse">{stops(a)}</linearGradient>')
    d.append(f'<linearGradient id="{pre}-gb" x1="0" y1="0" x2="0" y2="{P}" gradientUnits="userSpaceOnUse">{stops(a)}</linearGradient>')
    lo = R / (R + P)
    inner = f'<stop offset="0" stop-color="#000" stop-opacity="{a:.4f}"/>'
    d.append(f'<radialGradient id="{pre}-rc" cx="{P + R}" cy="{P + R}" r="{P + R}" gradientUnits="userSpaceOnUse">{inner}{stops(a, lo=lo)}</radialGradient>')
    d.append(f'<radialGradient id="{pre}-rs" cx="{P}" cy="0" r="{P}" gradientUnits="userSpaceOnUse">{stops(a)}</radialGradient>')
    return "".join(d)


def group(gid, ox, oy, w, h, body, mirror=False):
    tf = f"matrix(-1,0,0,1,{ox + w},{oy})" if mirror else f"translate({ox},{oy})"
    return (f'<g id="{gid}" transform="{tf}"><rect width="{w}" height="{h}" fill="#000" fill-opacity="0"/>{body}</g>')


def ol():
    return f'fill="#fff" fill-opacity="{OUTLINE}"'


def tiles(prefix, a, defs_pre):
    g = defs_pre
    topleft = (
        f'<rect x="0" y="0" width="{P + R}" height="{P + R}" fill="url(#{g}-rc)"/>'
        f'<rect x="0" y="{P + R}" width="{P}" height="{T - R}" fill="url(#{g}-gl)"/>'
        f'<path d="M{P + R} {P} A{R} {R} 0 0 0 {P} {P + R} L{P} {TOPH} L{P + R} {TOPH}Z" fill="{BASE}"/>'
        f'<path d="M{P + R} {P - 1} A{R + 1} {R + 1} 0 0 0 {P - 1} {P + R} L{P - 1} {TOPH} L{P} {TOPH} L{P} {P + R} A{R} {R} 0 0 1 {P + R} {P}Z" {ol()}/>'
    )
    top = (
        f'<rect x="0" y="0" width="{CW}" height="{P}" fill="url(#{g}-gt)"/>'
        f'<rect x="0" y="{P}" width="{CW}" height="{T}" fill="{BASE}"/>'
        f'<rect x="0" y="{P - 1}" width="{CW}" height="1" {ol()}/>'
    )
    left = (
        f'<rect x="0" y="0" width="{P}" height="{CW}" fill="url(#{g}-gl)"/>'
        f'<rect x="{P - 1}" y="0" width="1" height="{CW}" {ol()}/>'
    )
    center = f'<rect x="0" y="0" width="{CW}" height="{CW}" fill="{BASE}"/>'
    bottomleft = (
        f'<rect x="0" y="0" width="{P}" height="{P}" fill="url(#{g}-rs)"/>'
        f'<rect x="{P}" y="0" width="{R}" height="{P}" fill="url(#{g}-gb)"/>'
        f'<rect x="{P - 1}" y="0" width="{R + 1}" height="1" {ol()}/>'
    )
    bottom = (
        f'<rect x="0" y="0" width="{CW}" height="{P}" fill="url(#{g}-gb)"/>'
        f'<rect x="0" y="0" width="{CW}" height="1" {ol()}/>'
    )
    xs = [0, LW, LW + CW]
    ys = [0, TOPH, TOPH + CW]
    out = []
    out.append(group(f"{prefix}-topleft", xs[0], ys[0], LW, TOPH, topleft))
    out.append(group(f"{prefix}-top", xs[1], ys[0], CW, TOPH, top))
    out.append(group(f"{prefix}-topright", xs[2], ys[0], LW, TOPH, topleft, mirror=True))
    out.append(group(f"{prefix}-left", xs[0], ys[1], LW, CW, left))
    out.append(group(f"{prefix}-center", xs[1], ys[1], CW, CW, center))
    out.append(group(f"{prefix}-right", xs[2], ys[1], LW, CW, left, mirror=True))
    out.append(group(f"{prefix}-bottomleft", xs[0], ys[2], LW, BOTH, bottomleft))
    out.append(group(f"{prefix}-bottom", xs[1], ys[2], CW, BOTH, bottom))
    out.append(group(f"{prefix}-bottomright", xs[2], ys[2], LW, BOTH, bottomleft, mirror=True))
    return "".join(out)


def decoration_svg():
    defs = tile_defs("a", SHADOW) + tile_defs("i", SHADOW_INACTIVE)
    body = tiles("decoration", SHADOW, "a") + tiles("decoration-inactive", SHADOW_INACTIVE, "i")
    for pre in ("decoration", "decoration-inactive"):
        body += f'<rect id="{pre}-hint-stretch-borders" x="0" y="{H + 12}" width="1" height="1" fill="#000" fill-opacity="0"/>'
    mx_y = H + 4
    body += group("decoration-maximized-center", 0, mx_y, CW, CW, f'<rect width="{CW}" height="{CW}" fill="{BASE}"/>')
    body += group("decoration-maximized-inactive-center", CW + 4, mx_y, CW, CW, f'<rect width="{CW}" height="{CW}" fill="{BASE}"/>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H + 20}" viewBox="0 0 {W} {H + 20}">'
            f'<defs>{defs}</defs>{body}</svg>\n')


def glyph(d, color, sw=1.9, opacity=1):
    return (f'<g transform="translate(7 7) scale(0.66667)" fill="none" stroke="{color}" stroke-opacity="{opacity}" '
            f'stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"><path d="{d}"/></g>')


def button_svg(kind, danger=False):
    d = GLYPH[kind]
    bg = lambda c: f'<rect width="30" height="30" rx="6" ry="6" fill="{c}"/>'
    states = {
        "active": glyph(d, DIM),
        "hover": bg(DANGER if danger else HOVER) + glyph(d, "#ffffff" if danger else TEXT),
        "pressed": bg(DANGER_PRESS if danger else PRESS) + glyph(d, "#ffffff" if danger else TEXT),
        "inactive": glyph(d, FAINT),
        "deactivated": glyph(d, FAINT, opacity=0.5),
        "hover-inactive": bg(DANGER if danger else HOVER) + glyph(d, "#ffffff" if danger else DIM),
        "pressed-inactive": bg(DANGER_PRESS if danger else PRESS) + glyph(d, "#ffffff" if danger else DIM),
    }
    out = ""
    y = 0
    for k, v in states.items():
        out += f'<g id="{k}-center" transform="translate(0 {y})"><rect width="30" height="30" fill="#000" fill-opacity="0"/>{v}</g>'
        y += 30
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="30" height="{y}" viewBox="0 0 30 {y}">{out}</svg>\n'


def rc():
    return f"""[General]
ActiveTextColor=231,231,234
InactiveTextColor=160,160,168
ActiveFocusedTabColor=22,22,25
ActiveUnfocusedTabColor=22,22,25
InactiveFocusedTabColor=22,22,25
InactiveUnfocusedTabColor=22,22,25
TitleAlignment=Left
TitleVerticalAlignment=Center
UseTextShadow=false
ActiveTextShadowColor=0,0,0
InactiveTextShadowColor=0,0,0
TextShadowOffsetX=0
TextShadowOffsetY=0
Shadow=true
Animation=120
LeftButtons=
RightButtons=IAX

[Layout]
BorderLeft=0
BorderRight=0
BorderBottom=0
TitleEdgeTop=3
TitleEdgeBottom=3
TitleEdgeLeft=0
TitleEdgeRight=9
TitleBorderLeft=16
TitleBorderRight=10
TitleHeight=30
ButtonWidth=30
ButtonHeight=30
ButtonSpacing=2
ButtonMarginTop=0
ButtonMarginLeft=0
ButtonMarginRight=0
ExplicitButtonSpacer=0
PaddingTop={P}
PaddingBottom={P}
PaddingRight={P}
PaddingLeft={P}
TitleEdgeTopMaximized=3
TitleEdgeBottomMaximized=3
TitleEdgeLeftMaximized=0
TitleEdgeRightMaximized=9
ButtonMarginTopMaximized=0
"""


def meta():
    return {
        "KPackageStructure": "aurorae",
        "KPlugin": {
            "Authors": [{"Name": "Obelisk"}],
            "Category": "Plasma 6 Window Decorations",
            "ServiceTypes": ["aurorae"],
            "EnabledByDefault": True,
            "Name": NAME,
            "Description": "Obelisk window decoration",
            "Id": NAME,
            "License": "GPL v3",
            "Version": "1.0",
            "X-KDE-PluginInfo-blur": False,
            "X-KPackage-Dependencies": [],
        },
    }


os.makedirs(OUT, exist_ok=True)
w = lambda n, s: open(os.path.join(OUT, n), "w").write(s)
w("decoration.svg", decoration_svg())
w("close.svg", button_svg("close", danger=True))
w("minimize.svg", button_svg("minimize"))
w("maximize.svg", button_svg("maximize"))
w("restore.svg", button_svg("restore"))
w("alldesktops.svg", button_svg("alldesktops"))
w("keepabove.svg", button_svg("keepabove"))
w("keepbelow.svg", button_svg("keepbelow"))
w("shade.svg", button_svg("shade"))
w("help.svg", button_svg("help"))
w(f"{NAME}rc", rc())
w("metadata.json", json.dumps(meta(), indent=4) + "\n")
w("metadata.desktop", f"[Desktop Entry]\nName={NAME}\nX-KDE-PluginInfo-Author=Obelisk\nX-KDE-PluginInfo-Name={NAME}\nX-KDE-PluginInfo-Version=1.0\nX-KDE-PluginInfo-License=GPL_V3\nX-KDE-PluginInfo-EnabledByDefault=true\n")
print(OUT)
