import argparse
import json
import os
import sys
import time

T0 = time.monotonic()
HERE = os.path.dirname(os.path.abspath(__file__))
QML_DIR = os.path.join(os.path.dirname(HERE), "qml")


def parse(argv):
    ap = argparse.ArgumentParser(prog="obelisk-files", add_help=True)
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--select", action="append", default=[])
    ap.add_argument("--properties")
    ap.add_argument("--pick", choices=["open", "save", "save-files"])
    ap.add_argument("--multiple", action="store_true")
    ap.add_argument("--directory", action="store_true")
    ap.add_argument("--title", default="")
    ap.add_argument("--accept-label", default="")
    ap.add_argument("--filters", default="")
    ap.add_argument("--current-filter", default="")
    ap.add_argument("--current-name", default="")
    ap.add_argument("--current-folder", default="")
    ap.add_argument("--current-file", default="")
    ap.add_argument("--files", default="")
    return ap.parse_args(argv)


def _json(s, default):
    if not s:
        return default
    try:
        return json.loads(s)
    except ValueError:
        return default


def _log_exception(kind, value, tb):
    import traceback
    traceback.print_exception(kind, value, tb, file=sys.stderr)


def main(argv=None):
    sys.excepthook = _log_exception
    args = parse(sys.argv[1:] if argv is None else argv)
    from PyQt6.QtCore import QUrl, qInstallMessageHandler
    from PyQt6.QtGui import QFont, QGuiApplication, QIcon
    from PyQt6.QtQml import QQmlComponent, QQmlEngine, qmlRegisterSingletonInstance

    from . import fsutil
    from .config import Config
    from .controller import Controller
    from .iconprovider import IconProvider
    from .places import PlacesModel
    from .thumbs import ThumbService

    qInstallMessageHandler(lambda mode, ctx, msg: print(msg, file=sys.stderr))
    app = QGuiApplication(["obelisk-files"])
    app.setApplicationName("obelisk-files")
    app.setDesktopFileName("obelisk-files")
    app.setFont(QFont("Inter", 10))
    theme = ""
    try:
        import configparser
        cp = configparser.ConfigParser(interpolation=None, strict=False)
        cp.read(os.path.expanduser("~/.config/kdeglobals"))
        theme = cp.get("Icons", "Theme", fallback="")
    except Exception:
        pass
    paths = [os.path.expanduser("~/.local/share/icons")] + [os.path.join(d, "icons") for d in
             os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":") if d]
    QIcon.setThemeSearchPaths([p for p in dict.fromkeys(paths) if os.path.isdir(p)])
    if theme:
        QIcon.setThemeName(theme)
    elif not QIcon.themeName() or QIcon.themeName() == "hicolor":
        QIcon.setThemeName("Colloid-Grey-Dark")
    QIcon.setFallbackThemeName("hicolor")

    cfg = Config()
    qmlRegisterSingletonInstance("ObeliskFiles", 1, 0, "Config", cfg)
    engine = QQmlEngine()
    engine.addImportPath(QML_DIR)
    engine.addImageProvider("icon", IconProvider())
    places = PlacesModel(cfg)
    thumbs = ThumbService()
    comp = QQmlComponent(engine, QUrl.fromLocalFile(os.path.join(QML_DIR, "FilesWindow.qml")))
    state = {"code": 0, "windows": [], "app": app}
    picker = args.pick

    def finish(code, text=None):
        if text is not None:
            sys.stdout.write(text + "\n")
            sys.stdout.flush()
        cfg.flush()
        state["code"] = code
        app.exit(code)

    def open_window(path, select=(), props=None, picker_cfg=None):
        ctl = Controller(cfg, places, thumbs)
        ctl.newWindowRequested.connect(lambda p: open_window(p))
        ctl.pickerResult.connect(lambda s: finish(0, s))
        ctl.pickerCancelled.connect(lambda: finish(1))
        if picker_cfg:
            ctl.configure_picker(**picker_cfg)
        ctl.navigate(path)
        if select:
            ctl._model.selectAfterLoad(list(select))
        win = comp.createWithInitialProperties({"ctl": ctl})
        if win is None:
            print("\n".join(e.toString() for e in comp.errors()), file=sys.stderr)
            finish(2)
            return None
        win.setProperty("t0", T0)
        state["windows"].append((win, ctl))
        if props:
            ctl.propertiesRequested.emit(props)
        return win

    if not comp.isReady() and comp.isError():
        print("\n".join(e.toString() for e in comp.errors()), file=sys.stderr)
        return 2

    pcfg = None
    if picker:
        flt = _json(args.filters, [])
        curf = _json(args.current_filter, None)
        cname = args.current_name
        folder = args.current_folder
        select = []
        if args.current_file:
            cf = os.path.expanduser(fsutil.uri_to_path(args.current_file))
            folder = folder or os.path.dirname(cf)
            cname = cname or os.path.basename(cf)
            select = [cf] if picker == "open" else []
        if not folder or not os.path.isdir(os.path.expanduser(folder)):
            last = cfg.get("lastPickerFolder")
            folder = last if last and os.path.isdir(last) else fsutil.HOME
        pcfg = dict(mode=picker, multiple=args.multiple, directory=args.directory, title=args.title,
                    accept_label=args.accept_label, filters=flt, current_filter=curf, current_name=cname,
                    files=_json(args.files, []))
        open_window(os.path.expanduser(folder), select, None, pcfg)
    else:
        groups = {}
        for s in args.select:
            p = os.path.abspath(os.path.expanduser(fsutil.uri_to_path(s)))
            groups.setdefault(os.path.dirname(p), []).append(p)
        opened = False
        for d, sel in groups.items():
            open_window(d, sel, args.properties if args.properties and args.properties in sel else None)
            opened = True
        if args.properties and not any(args.properties in v for v in groups.values()):
            pp = os.path.abspath(os.path.expanduser(fsutil.uri_to_path(args.properties)))
            open_window(os.path.dirname(pp), [pp], pp)
            opened = True
        for raw in args.paths:
            p = os.path.abspath(os.path.expanduser(fsutil.uri_to_path(raw)))
            if os.path.isfile(p):
                open_window(os.path.dirname(p), [p])
            else:
                open_window(p if os.path.isdir(p) else fsutil.HOME)
            opened = True
        if not opened:
            open_window(fsutil.HOME)

    actions = os.environ.get("OBELISK_FILES_TEST_ACTIONS")
    if actions:
        from .testhook import run_actions
        run_actions(state, actions, finish)

    code = app.exec()
    cfg.flush()
    return state["code"] if state["code"] else code


if __name__ == "__main__":
    sys.exit(main())
