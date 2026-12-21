#!/usr/bin/env python3
"""Builds an Obelisk copy of KDE's QtQuick Controls style (org.kde.desktop).

  build-qml-style.py            build/refresh ~/.local/share/obelisk/qml
  build-qml-style.py --check    say whether the copy matches the installed KDE version

KDE's QML apps (System Settings, Discover, ...) pick the copy up through
QML_IMPORT_PATH (set in ~/.config/environment.d/90-obelisk-qml.conf), which
outranks /usr/lib/qt6/qml. The copy is the stock module with three changes:
 - System Settings' sidebar rows are taller,
 - switches are drawn like Obelisk's Switch.qml,
 - the "prefer :/qt/qml/..." lines are dropped so the edited files are used.
Re-run after KDE updates (the copy carries its own compiled plugin, so an
out-of-date copy keeps working until then).
"""
import os, re, shutil, sys

SRC = "/usr/lib/qt6/qml/org/kde/desktop"
ROOT = os.path.expanduser("~/.local/share/obelisk/qml")
DST = os.path.join(ROOT, "org/kde/desktop")
HERE = os.path.dirname(os.path.abspath(__file__))


def version(d):
    try:
        return open(os.path.join(d, "kde-qmlmodule.version")).read().strip()
    except OSError:
        return None


def patch(path, old, new, label):
    s = open(path).read()
    if old not in s:
        print(f"  skipped: {label} (KDE changed this file; stock look kept)")
        return
    open(path, "w").write(s.replace(old, new, 1))
    print(f"  patched: {label}")


def main():
    if "--check" in sys.argv:
        print("up to date" if version(SRC) == version(DST) else f"stale: KDE {version(SRC)}, copy {version(DST)}")
        return
    os.makedirs(os.path.dirname(DST), exist_ok=True)
    shutil.copytree(SRC, DST, dirs_exist_ok=True)
    for qd in (os.path.join(DST, "qmldir"), os.path.join(DST, "private", "qmldir")):
        s = open(qd).read()
        open(qd, "w").write(re.sub(r"(?m)^prefer .*\n", "", s))
    print(f"copied org.kde.desktop {version(SRC)} to {DST}")

    patch(os.path.join(DST, "ItemDelegate.qml"),
          "    padding: Kirigami.Units.mediumSpacing + Kirigami.Units.smallSpacing\n",
          "    padding: Qt.application.name === \"systemsettings\" ? 13 : Kirigami.Units.mediumSpacing + Kirigami.Units.smallSpacing\n",
          "taller System Settings sidebar rows")
    patch(os.path.join(DST, "ItemDelegate.qml"),
          "count === index + 1 ? topPadding : Kirigami.Units.smallSpacing",
          "count === index + 1 ? topPadding : (Qt.application.name === \"systemsettings\" ? 9 : Kirigami.Units.smallSpacing)",
          "sidebar row bottom spacing")
    patch(os.path.join(DST, "TabButton.qml"),
          "    implicitHeight: styleitem.implicitHeight || Kirigami.Units.gridUnit * 2\n",
          "    implicitHeight: Math.min(styleitem.implicitHeight || Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 2)\n",
          "tab height like widget apps")
    patch(os.path.join(DST, "SpinBox.qml"),
          "        elementType: \"spinbox\"\n",
          "        elementType: \"spinbox\"\n"
          "        Rectangle {\n"
          "            z: -1\n"
          "            anchors.fill: parent\n"
          "            radius: 7\n"
          "            color: \"#1c1c20\"\n"
          "            border.width: 1\n"
          "            border.color: controlRoot.activeFocus ? Kirigami.Theme.highlightColor : \"#2b2b31\"\n"
          "        }\n",
          "number box frame")
    shutil.copyfile(os.path.join(HERE, "SwitchIndicator.qml"), os.path.join(DST, "private", "SwitchIndicator.qml"))
    print("  replaced: SwitchIndicator.qml (Obelisk switch)")


if __name__ == "__main__":
    main()
