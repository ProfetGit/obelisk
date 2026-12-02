import json
import os
import sys

from PyQt6.QtCore import QTimer, QMetaObject, Qt, Q_ARG


def run_actions(state, spec, finish):
    try:
        actions = json.loads(spec)
    except ValueError:
        actions = [a for a in spec.split(";") if a.strip()]
    queue = list(actions)

    def step():
        if not queue:
            return
        a = queue.pop(0)
        cmd, _, arg = str(a).partition(" ")
        win, ctl = state["windows"][-1]
        delay = 250
        if cmd == "wait":
            delay = int(arg or 300)
        elif cmd == "shot":
            img = win.grabWindow()
            os.makedirs(os.path.dirname(arg), exist_ok=True)
            img.save(arg)
        elif cmd == "nav":
            ctl.navigate(arg)
        elif cmd == "select":
            ctl.model.selectPaths([os.path.join(ctl.path, n) for n in arg.split(",")])
        elif cmd == "name":
            QMetaObject.invokeMethod(win, "testCmd", Q_ARG("QVariant", "name"), Q_ARG("QVariant", arg))
        elif cmd == "filter":
            ctl.filterIndex = int(arg)
        elif cmd == "accept":
            r = ctl.acceptPicker(arg, True)
            if r != "ok":
                print("accept:" + r, file=sys.stderr)
        elif cmd == "cancel":
            finish(1)
        elif cmd == "quit":
            finish(0)
        elif cmd == "qml":
            name, _, a2 = arg.partition(" ")
            QMetaObject.invokeMethod(win, "testCmd", Q_ARG("QVariant", name), Q_ARG("QVariant", a2))
        elif cmd == "keys":
            for k in arg.split():
                send_key(win, k)
        elif cmd == "mouse":
            send_mouse(win, arg)
        elif cmd == "py":
            exec(arg, {"win": win, "ctl": ctl, "state": state})
        QTimer.singleShot(delay, step)

    QTimer.singleShot(400, step)


KEYS = {"enter": Qt.Key.Key_Return, "down": Qt.Key.Key_Down, "up": Qt.Key.Key_Up, "left": Qt.Key.Key_Left,
        "right": Qt.Key.Key_Right, "delete": Qt.Key.Key_Delete, "esc": Qt.Key.Key_Escape, "backspace": Qt.Key.Key_Backspace,
        "f2": Qt.Key.Key_F2, "f5": Qt.Key.Key_F5, "home": Qt.Key.Key_Home, "end": Qt.Key.Key_End, "tab": Qt.Key.Key_Tab,
        "space": Qt.Key.Key_Space}
MODS = {"ctrl": Qt.KeyboardModifier.ControlModifier, "shift": Qt.KeyboardModifier.ShiftModifier,
        "alt": Qt.KeyboardModifier.AltModifier}


def send_key(win, spec):
    from PyQt6.QtTest import QTest
    parts = spec.split("+")
    mods = Qt.KeyboardModifier.NoModifier
    for m in parts[:-1]:
        mods |= MODS[m]
    name = parts[-1]
    key = KEYS[name] if name in KEYS else getattr(Qt.Key, "Key_" + name.upper())
    text = name if len(name) == 1 and not (mods & ~Qt.KeyboardModifier.ShiftModifier) else ""
    QTest.sendKeyEvent(QTest.KeyAction.Click, win, key, text, mods)


def send_mouse(win, spec):
    from PyQt6.QtCore import QPoint
    from PyQt6.QtTest import QTest
    a = spec.split()
    kind = a[0]
    p = QPoint(int(a[1]), int(a[2]))
    mods = Qt.KeyboardModifier.NoModifier
    btn = Qt.MouseButton.LeftButton
    for t in a[3:]:
        if t in MODS:
            mods |= MODS[t]
        elif t == "right":
            btn = Qt.MouseButton.RightButton
    if kind == "click":
        QTest.mouseClick(win, btn, mods, p)
    elif kind == "dbl":
        QTest.mouseDClick(win, btn, mods, p)
    elif kind == "press":
        QTest.mousePress(win, btn, mods, p)
    elif kind == "move":
        QTest.mouseMove(win, p)
    elif kind == "release":
        QTest.mouseRelease(win, btn, mods, p)
