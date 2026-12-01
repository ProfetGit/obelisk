/*
    Obelisk window animations: calm, decelerating, never bouncy.
    - open:     fade in, grow from 94 %, rise the last few pixels
    - close:    quicker fade, shrink to 96 %, settle down a little
    - minimize: shrink and glide toward the window's dock icon (or the dock area)
    - restore:  the same, backwards
    Replaces the stock "scale" (open/close) and "squash" (minimize) effects.
*/
"use strict";

const skipClasses = [
    "ksmserver ksmserver", "ksmserver-logout-greeter ksmserver-logout-greeter",
    "ksplashqml ksplashqml", "quickshell quickshell", "quickshell org.quickshell"
];

function shouldAnimate(w) {
    if (!w || !w.visible) return false;
    if (w.lockScreen || w.outline || w.popupWindow || w.notification || w.criticalNotification) return false;
    if (w.fullScreen) return false;                 // games and videos appear instantly
    if (skipClasses.indexOf(w.windowClass) >= 0) return false;
    if (String(w.windowClass).indexOf("quickshell") >= 0) return false;
    if (w.windowClass === "spectacle org.kde.spectacle" && w.tag === "region-editor") return false;
    if (w.hasDecoration) return true;
    if (!w.managed) return false;
    return w.normalWindow || w.dialog;
}

function isSmall(w) {
    return w.dialog || w.modal || w.transient;
}

class ObeliskWindows {
    constructor() {
        this.openMs = animationTime(320);
        this.closeMs = animationTime(200);
        this.minMs = animationTime(380);
        effect.animationEnded.connect(w => this.release(w));
        effects.windowAdded.connect(w => this.opened(w));
        effects.windowClosed.connect(w => this.closed(w));
        effects.windowDataChanged.connect((w, role) => this.grabbed(w, role));
        for (const w of effects.stackingOrder) this.watch(w);
        effects.windowAdded.connect(w => this.watch(w));
    }

    hold(w) {
        w.setData(Effect.WindowForceBlurRole, true);
        w.setData(Effect.WindowForceBackgroundContrastRole, true);
    }
    release(w) {
        w.setData(Effect.WindowForceBlurRole, null);
        w.setData(Effect.WindowForceBackgroundContrastRole, null);
    }

    opened(w) {
        if (effects.hasActiveFullScreenEffect || !shouldAnimate(w)) return;
        if (effect.isGrabbed(w, Effect.WindowAddedGrabRole)) return;
        this.hold(w);
        const small = isSmall(w);
        w.obeliskOpen = animate({
            window: w,
            curve: QEasingCurve.OutQuint,
            duration: small ? animationTime(220) : this.openMs,
            animations: [
                { type: Effect.Opacity, from: 0.0, to: 1.0 },
                { type: Effect.Scale, from: small ? 0.97 : 0.94, to: 1.0 },
                { type: Effect.Translation, from: { value1: 0, value2: small ? 0 : 14 }, to: { value1: 0, value2: 0 } }
            ]
        });
    }

    closed(w) {
        if (effects.hasActiveFullScreenEffect || !shouldAnimate(w) || w.skipsCloseAnimation) return;
        if (effect.isGrabbed(w, Effect.WindowClosedGrabRole)) return;
        if (w.obeliskOpen) { cancel(w.obeliskOpen); delete w.obeliskOpen; }
        this.hold(w);
        const small = isSmall(w);
        w.obeliskClose = animate({
            window: w,
            curve: QEasingCurve.InQuad,
            duration: small ? animationTime(150) : this.closeMs,
            animations: [
                { type: Effect.Opacity, to: 0.0 },
                { type: Effect.Scale, to: small ? 0.98 : 0.96 },
                { type: Effect.Translation, to: { value1: 0, value2: small ? 0 : 6 } }
            ]
        });
    }

    grabbed(w, role) {
        // Another effect took the window over: let it.
        if (role === Effect.WindowAddedGrabRole && w.obeliskOpen && effect.isGrabbed(w, role)) {
            cancel(w.obeliskOpen); delete w.obeliskOpen; this.release(w);
        } else if (role === Effect.WindowClosedGrabRole && w.obeliskClose && effect.isGrabbed(w, role)) {
            cancel(w.obeliskClose); delete w.obeliskClose; this.release(w);
        }
    }

    // ---- minimize / restore ----
    watch(w) {
        if (w.obeliskWatched) return;
        w.obeliskWatched = true;
        w.minimizedChanged.connect(() => w.minimized ? this.minimized(w) : this.restored(w));
    }

    // Where the window goes: its dock icon if the dock published one, else the bottom
    // middle of its screen (where the dock lives).
    target(w) {
        const icon = w.iconGeometry;
        if (icon && icon.width > 0 && icon.height > 0) return icon;
        const g = w.geometry;
        let s = null;
        try { s = w.screen ? w.screen.geometry : null; } catch (e) { s = null; }
        const area = s || { x: g.x, y: g.y, width: g.width, height: g.height + 400 };
        return { x: area.x + area.width / 2 - 28, y: area.y + area.height - 64, width: 56, height: 56 };
    }

    moves(w, toIcon) {
        const r = w.geometry, t = this.target(w);
        // Shrink to a small card (keeping the shape), not all the way to the icon size.
        const k = Math.max(0.08, Math.min(0.2, 160 / Math.max(r.width, r.height)));
        const size = { value1: r.width * k, value2: r.height * k };
        const full = { value1: r.width, value2: r.height };
        const away = {
            value1: t.x + t.width / 2 - (r.x + r.width / 2),
            value2: t.y + t.height / 2 - (r.y + r.height / 2)
        };
        const home = { value1: 0, value2: 0 };
        return toIcon
            ? [{ type: Effect.Size, from: full, to: size }, { type: Effect.Translation, from: home, to: away }, { type: Effect.Opacity, from: 1.0, to: 0.0 }]
            : [{ type: Effect.Size, from: size, to: full }, { type: Effect.Translation, from: away, to: home }, { type: Effect.Opacity, from: 0.0, to: 1.0 }];
    }

    minimized(w) {
        if (effects.hasActiveFullScreenEffect || !shouldAnimate(w)) return;
        if (w.obeliskRestore) {
            if (redirect(w.obeliskRestore, Effect.Backward)) return;
            cancel(w.obeliskRestore); delete w.obeliskRestore;
        }
        if (w.obeliskMin) cancel(w.obeliskMin);
        this.hold(w);
        w.obeliskMin = animate({
            window: w,
            curve: QEasingCurve.InOutCubic,
            duration: this.minMs,
            keepAlive: false,
            animations: this.moves(w, true)
        });
    }

    restored(w) {
        if (effects.hasActiveFullScreenEffect || !shouldAnimate(w)) return;
        if (w.obeliskMin) {
            if (redirect(w.obeliskMin, Effect.Backward)) return;
            cancel(w.obeliskMin); delete w.obeliskMin;
        }
        if (w.obeliskRestore) cancel(w.obeliskRestore);
        this.hold(w);
        w.obeliskRestore = animate({
            window: w,
            curve: QEasingCurve.OutQuint,
            duration: this.minMs,
            keepAlive: false,
            animations: this.moves(w, false)
        });
    }
}

new ObeliskWindows();
