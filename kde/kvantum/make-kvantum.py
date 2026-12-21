#!/usr/bin/env python3
"""Writes the Obelisk Kvantum theme (Qt widget style for KDE apps).

  make-kvantum.py [--accent #rrggbb] [--out DIR]

Colours come from obelisk/theme/Theme.qml; the accent defaults to kdeglobals
[General] AccentColor (what tools/recolour sets from the wallpaper).
Every rounded shape is drawn as a 9-patch whose corner size equals its frame
width, so Kvantum never scales the corners (scaling leaves seams).
"""
import argparse, os, subprocess

BASE, SURFACE, SURFACE2, SURFACE3 = "#0e0e10", "#161619", "#1c1c20", "#24242a"
HOVER, PRESSED, BORDER, BORDER_HI = "#2a2a30", "#303037", "#2b2b31", "#3a3a42"
CARD = "#19191c"
TEXT, DIM, FAINT, DANGER = "#e7e7ea", "#a0a0a8", "#62626a", "#d0605e"


def kde_accent():
    try:
        v = subprocess.run(["kreadconfig6", "--file", "kdeglobals", "--group", "General", "--key", "AccentColor"],
                           capture_output=True, text=True, timeout=5).stdout.strip()
        r, g, b = (int(x) for x in v.split(",")[:3])
        return f"#{r:02x}{g:02x}{b:02x}"
    except Exception:
        return "#9aa0ad"


def on_accent(hexc):
    r, g, b = (int(hexc[i:i + 2], 16) / 255 for i in (1, 3, 5))
    lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    return "#0e0e10" if lum > 0.55 else "#ffffff"


class Svg:
    def __init__(self):
        self.parts = []
        self.x = 0
        self.y = 0
        self.rowh = 0

    def slot(self, w, h):
        if self.x + w > 1600:
            self.x = 0
            self.y += self.rowh + 8
            self.rowh = 0
        x, y = self.x, self.y
        self.x += w + 8
        self.rowh = max(self.rowh, h)
        return x, y

    @staticmethod
    def paint(c):
        if c is None:
            return 'fill="none"'
        if isinstance(c, tuple):
            return f'fill="{c[0]}" fill-opacity="{c[1]}"'
        return f'fill="{c}"'

    def nine(self, name, w, fill, border=None):
        """Frame (8 pieces, size w) + interior for one state. Radius = w."""
        M = 20
        X, Y = self.slot(2 * w + M, 2 * w + M)
        P = self.paint
        o = []
        bound = '<rect width="{0}" height="{1}" fill="#000" opacity="0"/>'
        # corner: top-left quadrant, circle centre (w,w); other corners rotate it
        q = f'M{w},{w} L0,{w} A{w},{w} 0 0 1 {w},0 Z'
        ring = (f'M0,{w} A{w},{w} 0 0 1 {w},0 L{w},1 A{w - 1},{w - 1} 0 0 0 1,{w} Z') if w > 1 else f'M0,0 H1 V1 H0 Z'
        for cid, dx, dy, rot in (("topleft", 0, 0, 0), ("topright", w + M, 0, 90),
                                 ("bottomright", w + M, w + M, 180), ("bottomleft", 0, w + M, 270)):
            g = f'<g id="{name}-{cid}" transform="translate({X + dx},{Y + dy}) rotate({rot} {w / 2} {w / 2})">'
            g += bound.format(w, w)
            if fill is not None:
                inner = f'M{w},{w} L1,{w} A{w - 1},{w - 1} 0 0 1 {w},1 Z' if (border and w > 1) else q
                g += f'<path d="{inner}" {P(fill)}/>'
            if border:
                g += f'<path d="{ring}" {P(border)}/>'
            o.append(g + '</g>')
        for side, x, y, ww, hh in (("top", X + w, Y, M, w), ("bottom", X + w, Y + w + M, M, w),
                                   ("left", X, Y + w, w, M), ("right", X + w + M, Y + w, w, M)):
            g = f'<g id="{name}-{side}">' + f'<rect x="{x}" y="{y}" width="{ww}" height="{hh}" fill="#000" opacity="0"/>'
            if fill is not None:
                fx, fy, fw, fh = x, y, ww, hh
                if border:
                    if side == "top": fy, fh = y + 1, hh - 1
                    if side == "bottom": fh = hh - 1
                    if side == "left": fx, fw = x + 1, ww - 1
                    if side == "right": fw = ww - 1
                g += f'<rect x="{fx}" y="{fy}" width="{fw}" height="{fh}" {P(fill)}/>'
            if border:
                bx, by, bw, bh = {"top": (x, y, ww, 1), "bottom": (x, y + hh - 1, ww, 1),
                                  "left": (x, y, 1, hh), "right": (x + ww - 1, y, 1, hh)}[side]
                g += f'<rect x="{bx}" y="{by}" width="{bw}" height="{bh}" {P(border)}/>'
            o.append(g + '</g>')
        o.append(f'<g id="{name}"><rect x="{X + w}" y="{Y + w}" width="{M}" height="{M}" fill="#000" opacity="0"/>'
                 + (f'<rect x="{X + w}" y="{Y + w}" width="{M}" height="{M}" {P(fill)}/>' if fill is not None else '')
                 + '</g>')
        self.parts.extend(o)

    def states(self, name, w, table):
        for st, (fill, border) in table.items():
            self.nine(f"{name}-{st}", w, fill, border)

    def icon(self, id_, size, body):
        X, Y = self.slot(size, size)
        self.parts.append(f'<g id="{id_}" transform="translate({X},{Y})">'
                          f'<rect width="{size}" height="{size}" fill="#000" opacity="0"/>{body}</g>')

    def text(self):
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="%d">\n' % (self.y + self.rowh + 8)
                + "\n".join(self.parts) + "\n</svg>\n")


def stroke(d, color, wdt=1.6, opacity=None):
    op = f' stroke-opacity="{opacity}"' if opacity is not None else ''
    return (f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{wdt}" '
            f'stroke-linecap="round" stroke-linejoin="round"{op}/>')


def build(accent):
    acc_text = on_accent(accent)
    soft = (accent, 0.18)
    softer = (accent, 0.26)
    s = Svg()
    st5 = ("normal", "focused", "pressed", "toggled", "disabled")

    # Push buttons, combos: surface3 + hairline, radius 7
    btn = {"normal": (SURFACE3, BORDER), "focused": (HOVER, BORDER_HI), "pressed": (PRESSED, BORDER_HI),
           "toggled": (soft, (accent, 0.55)), "disabled": ((SURFACE3, 0.6), (BORDER, 0.6))}
    s.states("button", 7, btn)
    s.states("combo", 7, btn)
    # Line edits / spin boxes: surface2, accent edge when focused
    s.states("lineedit", 7, {"normal": (SURFACE2, BORDER), "focused": (SURFACE2, accent),
                             "disabled": ((SURFACE2, 0.6), (BORDER, 0.6))})
    # Flat tool buttons (toolbars, icon buttons)
    s.states("tbutton", 6, {"normal": (None, None), "focused": (HOVER, None), "pressed": (PRESSED, None),
                            "toggled": (soft, None), "disabled": (None, None)})
    # Tabs: pills on a clear bar, like Obelisk's segmented picker
    s.states("tab", 8, {"normal": (None, None), "focused": (HOVER, None),
                        "toggled": (HOVER, BORDER_HI), "pressed": (PRESSED, BORDER_HI)})
    s.states("tabframe", 10, {"normal": (CARD, BORDER)})
    s.states("group", 10, {"normal": (CARD, BORDER)})
    s.states("common", 1, {"normal": (None, BORDER)})
    s.states("dock", 1, {"normal": (None, BORDER)})
    # List / tree rows
    s.states("itemview", 6, {"normal": (None, None), "focused": (("#ffffff", 0.05), None),
                             "toggled": (soft, None), "pressed": (softer, None)})
    # Table / list headers: one hairline at the bottom
    for st, f in (("normal", None), ("focused", ("#ffffff", 0.04)), ("pressed", ("#ffffff", 0.06)), ("toggled", None)):
        s.nine(f"header-{st}", 1, f, None)
    # header bottom line: replace bottom edge pieces with a line
    for st in ("normal", "focused", "pressed", "toggled"):
        X, Y = s.slot(20, 1)
        s.parts.append(f'<g id="header-{st}-bottom"><rect x="{X}" y="{Y}" width="20" height="1" fill="{BORDER}"/></g>')
    # Menus and menu rows
    s.states("menu", 10, {"normal": (SURFACE, BORDER)})
    s.states("menuitem", 6, {"normal": (None, None), "focused": (HOVER, None), "pressed": (PRESSED, None)})
    s.states("menubar", 1, {"normal": (None, None)})
    s.states("menubaritem", 6, {"normal": (None, None), "focused": (HOVER, None), "pressed": (PRESSED, None),
                                "toggled": (HOVER, None)})
    s.states("tooltip", 6, {"normal": (SURFACE3, BORDER)})
    # Sliders and progress: pills, accent fill
    s.states("slider", 3, {"normal": (SURFACE3, None), "toggled": (accent, None),
                           "disabled": ((SURFACE3, 0.6), None)})
    s.states("progress", 3, {"normal": (SURFACE3, None)})
    s.states("progress-pattern", 3, {"normal": (accent, None), "disabled": ((accent, 0.4), None)})
    # Scrollbar handle: thin grey pill
    s.states("scrollbarslider", 4, {"normal": ("#3a3a42", None), "focused": ("#55555e", None),
                                    "pressed": ("#6a6a72", None), "disabled": (("#3a3a42", 0.5), None)})
    s.states("window", 1, {"normal": (SURFACE, None)})

    # Slider knob: Obelisk's light dot
    for st, c in (("normal", TEXT), ("focused", "#ffffff"), ("pressed", "#ffffff"), ("disabled", FAINT)):
        for pre in ("slidercursor", "slidercursor-tickless"):
            s.icon(f"{pre}-{st}", 16, f'<circle cx="8" cy="8" r="7" fill="{c}"/>')

    # Check boxes and radios (18 px)
    box = lambda f, b: f'<rect x="1" y="1" width="16" height="16" rx="5" {Svg.paint(f)}/>' + (
        f'<rect x="1.5" y="1.5" width="15" height="15" rx="4.5" fill="none" stroke="{b}" stroke-width="1"/>' if b else '')
    tick = stroke("M5 9.2l2.6 2.6L13 6.4", acc_text, 2)
    dash = stroke("M5.5 9h7", acc_text, 2)
    for st, f, b in (("normal", SURFACE3, "#44444c"), ("focused", HOVER, FAINT), ("pressed", PRESSED, FAINT),
                     ("disabled", (SURFACE3, 0.5), BORDER)):
        s.icon(f"checkbox-{st}", 18, box(f, b))
        s.icon(f"radio-{st}", 18, f'<circle cx="9" cy="9" r="8" {Svg.paint(f)}/>'
                                  f'<circle cx="9" cy="9" r="7.5" fill="none" stroke="{b}" stroke-width="1"/>')
    for st, f in (("normal", accent), ("focused", accent), ("pressed", accent), ("disabled", (accent, 0.45))):
        s.icon(f"checkbox-checked-{st}", 18, box(f, None) + tick)
        s.icon(f"checkbox-tristate-{st}", 18, box(f, None) + dash)
        s.icon(f"radio-checked-{st}", 18, f'<circle cx="9" cy="9" r="8" {Svg.paint(f)}/>'
                                          f'<circle cx="9" cy="9" r="3.2" fill="{acc_text}"/>')
    # Menu check marks: just the mark, in accent
    for st in ("normal", "focused", "pressed", "disabled"):
        s.icon(f"menu-checkbox-{st}", 18, "")
        s.icon(f"menu-radio-{st}", 18, "")
        s.icon(f"menu-checkbox-checked-{st}", 18, stroke("M4.5 9.4l3 3L13.5 6", accent, 2))
        s.icon(f"menu-checkbox-tristate-{st}", 18, stroke("M5 9h8", accent, 2))
        s.icon(f"menu-radio-checked-{st}", 18, f'<circle cx="9" cy="9" r="3.5" fill="{accent}"/>')

    # Chevron arrows and other glyphs
    chev = {"down": "M4.5 6.5L8 10l3.5-3.5", "up": "M4.5 9.5L8 6l3.5 3.5",
            "left": "M9.5 4.5L6 8l3.5 3.5", "right": "M6.5 4.5L10 8l-3.5 3.5"}
    cols = {"normal": DIM, "focused": TEXT, "pressed": TEXT, "toggled": TEXT, "disabled": FAINT}
    for d, path in chev.items():
        for st, c in cols.items():
            for pre in ("arrow", "tarrow", "carrow", "flat-arrow"):
                s.icon(f"{pre}-{d}-{st}", 16, stroke(path, c))
            if d in ("up", "down"):
                s.icon(f"spin-{d}-{st}", 16, stroke(path, c))
    for st, c in cols.items():
        s.icon(f"spin-plus-{st}", 16, stroke("M8 4.5v7M4.5 8h7", c))
        s.icon(f"spin-minus-{st}", 16, stroke("M4.5 8h7", c))
        s.icon(f"tree-plus-{st}", 16, stroke(chev["right"], c))
        s.icon(f"tree-minus-{st}", 16, stroke(chev["down"], c))
        s.icon(f"arrow-plus-{st}", 16, stroke("M8 4.5v7M4.5 8h7", c))
        s.icon(f"arrow-minus-{st}", 16, stroke("M4.5 8h7", c))
    for st, c, bg in (("normal", DIM, None), ("focused", TEXT, HOVER), ("pressed", TEXT, PRESSED), ("disabled", FAINT, None)):
        b = f'<rect x="0" y="0" width="16" height="16" rx="5" fill="{bg}"/>' if bg else ''
        s.icon(f"tab-close-{st}", 16, b + stroke("M5 5l6 6M11 5l-6 6", c, 1.5))
    for n, d in (("mdi-close", "M5 5l6 6M11 5l-6 6"), ("mdi-minimize", "M4.5 8h7"),
                 ("mdi-maximize", "M4.5 4.5h7v7h-7z"), ("mdi-restore", "M5.5 6.5h5v5h-5zM7 4.5h4.5V9")):
        for st, c in cols.items():
            s.icon(f"{n}-{st}", 16, stroke(d, c, 1.4))
    s.icon("mdi-menu-normal", 16, stroke("M4 5h8M4 8h8M4 11h8", DIM, 1.4))
    for st, c in (("normal", FAINT), ("focused", DIM), ("pressed", TEXT)):
        s.icon(f"splitter-grip-{st}", 16, "")
    s.icon("resize-grip-normal", 16, "")
    s.icon("toolbar-handle", 6, "")
    s.icon("button-default-indicator", 6, "")
    return s.text()


def kvconfig(accent):
    acc_text = on_accent(accent)

    def sec(name, **kv):
        lines = [f"[{name}]"] + [f"{k.replace('__', '.').replace('_dot_', '.')}={v}" for k, v in kv.items()]
        return "\n".join(lines) + "\n"

    def txt(normal=TEXT, focus=TEXT, press=TEXT, toggled=TEXT):
        return {"text__normal__color": normal, "text__focus__color": focus,
                "text__press__color": press, "text__toggled__color": toggled}

    out = """[%General]
author=Obelisk
comment=Matte Obelisk greys, accent follows the wallpaper (generated by obelisk/kde/kvantum/make-kvantum.py)
x11drag=none
alt_mnemonic=true
left_tabs=true
attach_active_tab=false
mirror_doc_tabs=true
group_toolbar_buttons=false
toolbar_item_spacing=2
toolbar_interior_spacing=4
toolbar_separator_thickness=1
spread_progressbar=true
composite=true
menu_shadow_depth=0
tooltip_shadow_depth=0
spread_menuitems=true
splitter_width=1
scroll_width=10
scroll_arrows=false
scroll_min_extent=40
slider_width=6
slider_handle_width=16
slider_handle_length=16
tickless_slider_handle_size=16
center_toolbar_handle=true
check_size=18
textless_progressbar=false
progressbar_thickness=6
menubar_mouse_tracking=true
toolbutton_style=0
double_click=false
translucent_windows=false
blurring=false
popup_blurring=false
vertical_spin_indicators=false
inline_spin_indicators=true
spin_button_width=24
fill_rubberband=false
merge_menubar_with_toolbar=false
small_icon_size=16
large_icon_size=32
button_icon_size=16
toolbar_icon_size=16
combo_as_lineedit=true
animate_states=true
button_contents_shift=false
combo_menu=true
hide_combo_checkboxes=true
combo_focus_rect=false
groupbox_top_label=true
joined_inactive_tabs=false
layout_spacing=6
layout_margin=9
scrollbar_in_view=true
transient_scrollbar=true
transient_groove=true
submenu_overlap=0
submenu_delay=150
tooltip_delay=-1
tree_branch_line=false
no_window_pattern=true
reduce_window_opacity=0
respect_DE=true
scrollable_menu=true
no_inactiveness=true
reduce_menu_opacity=0
click_behavior=0
contrast=1.00
dialog_button_layout=0
intensity=1.00
saturation=1.00
shadowless_popup=true
drag_from_buttons=false
menu_blur_radius=0
tooltip_blur_radius=0
menu_separator_height=9

"""
    out += sec("GeneralColors",
               window__color=SURFACE, base__color=BASE, alt__base__color="#131316", button__color=SURFACE3,
               light__color=HOVER, mid__light__color=SURFACE3, dark__color=BASE, mid__color=SURFACE2,
               shadow__color="#000000", highlight__color=accent, inactive__highlight__color=accent,
               tooltip__base__color=SURFACE3,
               text__color=TEXT, window__text__color=TEXT, button__text__color=TEXT,
               disabled__text__color=TEXT + "66", tooltip__text__color=TEXT, highlight__text__color=TEXT,
               inactive__highlight__text__color=TEXT, link__color=accent, link__visited__color="#a989b8",
               progress__indicator__text__color=TEXT, placeholder__text__color=FAINT)
    out += "\n" + sec("Hacks",
                      transparent_ktitle_label="true", transparent_dolphin_view="false",
                      transparent_pcmanfm_sidepane="false", blur_translucent="false", transparent_menutitle="true",
                      respect_darkness="true", kcapacitybar_as_progressbar="true", force_size_grip="false",
                      iconless_pushbutton="false", iconless_menu="false", disabled_icon_opacity="60",
                      lxqtmainmenu_iconsize="16", normal_default_pushbutton="true", single_top_toolbar="true",
                      tint_on_mouseover="0", no_selection_tint="true", transparent_arrow_button="true",
                      middle_click_scroll="false", opaque_colors="false", kinetic_scrolling="false",
                      scroll_jump_workaround="true", centered_forms="false", noninteger_translucency="false",
                      style_vertical_toolbars="false", blur_only_active_window="false")
    F = lambda n: {"frame__top": n, "frame__bottom": n, "frame__left": n, "frame__right": n}
    out += "\n" + sec("PanelButtonCommand", frame="true", frame__element="button", interior="true",
                      interior__element="button", indicator__size="10", indicator__element="arrow",
                      frame__expansion="0", **F(7), **txt(TEXT, TEXT, TEXT, TEXT),
                      text__margin__top="1", text__margin__bottom="1", text__margin__left="6", text__margin__right="6",
                      text__bold="false", text__shadow="0")
    out += "\n" + sec("PanelButtonTool", inherits="PanelButtonCommand")
    out += "\n" + sec("ToolbarButton", frame="true", frame__element="tbutton", interior="true",
                      interior__element="tbutton", indicator__element="tarrow", indicator__size="10",
                      frame__expansion="0", **F(6), **txt(DIM, TEXT, TEXT, TEXT),
                      text__margin__top="1", text__margin__bottom="1", text__margin__left="2", text__margin__right="2")
    out += "\n" + sec("Dock", inherits="PanelButtonCommand", interior="false", frame__element="dock", **F(1))
    out += "\n" + sec("DockTitle", inherits="PanelButtonCommand", frame="false", interior="false", **txt(DIM, DIM, DIM, DIM))
    out += "\n" + sec("IndicatorSpinBox", inherits="PanelButtonCommand", frame="false", interior="false",
                      indicator__element="spin", indicator__size="14")
    out += "\n" + sec("RadioButton", inherits="PanelButtonCommand", frame="false", interior__element="radio",
                      **txt())
    out += "\n" + sec("CheckBox", inherits="PanelButtonCommand", frame="false", interior__element="checkbox",
                      **txt())
    out += "\n" + sec("Focus", frame="false", interior="false")
    out += "\n" + sec("GenericFrame", frame="true", interior="false", frame__element="common",
                      interior__element="common", **F(1), frame__expansion="0")
    out += "\n" + sec("LineEdit", frame="true", interior="true", frame__element="lineedit",
                      interior__element="lineedit", **F(7), frame__expansion="0",
                      text__margin__left="4", text__margin__right="4", **txt())
    out += "\n" + sec("ToolbarLineEdit", inherits="LineEdit")
    out += "\n" + sec("DropDownButton", inherits="PanelButtonCommand", frame="false", interior="false",
                      indicator__element="arrow-down", indicator__size="14")
    out += "\n" + sec("IndicatorArrow", indicator__element="arrow", indicator__size="14")
    out += "\n" + sec("ToolboxTab", inherits="PanelButtonCommand")
    out += "\n" + sec("Tab", frame="true", interior="true", frame__element="tab", interior__element="tab",
                      indicator__element="tab", indicator__size="16", **F(8), frame__expansion="0",
                      text__margin__left="10", text__margin__right="10", text__margin__top="1", text__margin__bottom="1",
                      **txt(DIM, TEXT, TEXT, TEXT))
    out += "\n" + sec("TabFrame", frame="true", interior="true", frame__element="tabframe",
                      interior__element="tabframe", **F(10), frame__expansion="0")
    out += "\n" + sec("TabBarFrame", frame="false", interior="false", **F(0))
    out += "\n" + sec("TreeExpander", indicator__element="tree", indicator__size="14")
    out += "\n" + sec("HeaderSection", frame="true", interior="true", frame__element="header",
                      interior__element="header", frame__top="0", frame__left="0", frame__right="0", frame__bottom="1",
                      frame__expansion="0", text__margin__left="8", text__margin__right="8", text__margin__top="4",
                      text__margin__bottom="4", **txt(DIM, TEXT, TEXT, DIM), indicator__element="arrow",
                      indicator__size="10")
    out += "\n" + sec("SizeGrip", indicator__element="resize-grip")
    out += "\n" + sec("Toolbar", frame="false", interior="false", indicator__element="toolbar",
                      indicator__size="5", **txt())
    out += "\n" + sec("Slider", frame="true", interior="true", frame__element="slider", interior__element="slider",
                      focusFrame="false", **F(3), frame__expansion="0")
    out += "\n" + sec("SliderCursor", frame="false", interior="true", interior__element="slidercursor")
    out += "\n" + sec("Progressbar", frame="true", interior="true", frame__element="progress",
                      interior__element="progress", **F(3), frame__expansion="0", **txt())
    out += "\n" + sec("ProgressbarContents", frame="true", interior="true", frame__element="progress-pattern",
                      interior__element="progress-pattern", **F(3), frame__expansion="0")
    out += "\n" + sec("ItemView", frame="true", interior="true", frame__element="itemview",
                      interior__element="itemview", **F(6), frame__expansion="0",
                      text__margin__top="2", text__margin__bottom="2", text__margin__left="4", text__margin__right="4",
                      **txt(TEXT, TEXT, TEXT, TEXT), min_width="+0.3font", min_height="+0.2font")
    out += "\n" + sec("Splitter", interior="false", frame="false", indicator__size="0")
    out += "\n" + sec("Scrollbar", frame="false", interior="false", indicator__element="arrow", indicator__size="0")
    out += "\n" + sec("ScrollbarSlider", frame="true", interior="true", frame__element="scrollbarslider",
                      interior__element="scrollbarslider", **F(4), frame__expansion="0", indicator__size="0")
    out += "\n" + sec("ScrollbarGroove", frame="false", interior="false")
    out += "\n" + sec("Menu", frame="true", interior="true", frame__element="menu", interior__element="menu",
                      **F(10), frame__expansion="0", **txt())
    out += "\n" + sec("MenuItem", frame="true", interior="true", frame__element="menuitem",
                      interior__element="menuitem", indicator__element="arrow", indicator__size="14", **F(6),
                      frame__expansion="0", text__margin__top="1", text__margin__bottom="1", text__margin__left="4",
                      text__margin__right="4", **txt(TEXT, "#ffffff", "#ffffff", TEXT))
    out += "\n" + sec("MenuBar", frame="false", interior="false", frame__element="menubar",
                      interior__element="menubar", **txt())
    out += "\n" + sec("MenuBarItem", frame="true", interior="true", frame__element="menubaritem",
                      interior__element="menubaritem", **F(6), frame__expansion="0", text__margin__left="4",
                      text__margin__right="4", text__margin__top="1", text__margin__bottom="1", **txt())
    out += "\n" + sec("TitleBar", frame="false", interior="false", indicator__element="mdi", indicator__size="16",
                      **txt(TEXT, TEXT, TEXT, TEXT))
    out += "\n" + sec("ComboBox", inherits="PanelButtonCommand", frame__element="combo", interior__element="combo",
                      **F(7), indicator__element="arrow", indicator__size="14")
    out += "\n" + sec("GroupBox", frame="true", interior="true", frame__element="group", interior__element="group",
                      **F(10), frame__expansion="0", **txt(DIM, DIM, DIM, DIM), text__bold="false")
    out += "\n" + sec("ToolTip", frame="true", interior="true", frame__element="tooltip",
                      interior__element="tooltip", **F(6), frame__expansion="0", text__margin__left="4",
                      text__margin__right="4", text__margin__top="1", text__margin__bottom="1", **txt())
    out += "\n" + sec("StatusBar", frame="false", interior="false", **txt(DIM, DIM, DIM, DIM))
    out += "\n" + sec("Window", interior="true", interior__element="window", frame="false")
    out += "\n" + sec("DialogWindow", interior="true", interior__element="window", frame="false")
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--accent")
    ap.add_argument("--out", default=os.path.expanduser("~/.config/Kvantum/Obelisk"))
    a = ap.parse_args()
    accent = (a.accent or kde_accent()).lower()
    os.makedirs(a.out, exist_ok=True)
    with open(os.path.join(a.out, "Obelisk.svg"), "w") as f:
        f.write(build(accent))
    with open(os.path.join(a.out, "Obelisk.kvconfig"), "w") as f:
        f.write(kvconfig(accent))
    print(f"Obelisk Kvantum theme written to {a.out} (accent {accent})")


if __name__ == "__main__":
    main()
