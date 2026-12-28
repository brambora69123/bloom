/*
    Bloom window motion: a KWin effect with Material 3 Expressive window animations.

    * open:      the window grows from 90 % and rises a little, settling like a spring
    * close:     a quick shrink and fade
    * minimise:  the window shrinks into Bloom's dock; restoring grows it back out

    Follows Bloom Settings → Motion: scripts/session.py writes Feel (calm | balanced |
    expressive) and Speed to kwinrc [Effect-bloom_windows]. KWin's scripted effects only take
    Qt's named easing curves, so the springs are approximated: expressive uses OutBack (a
    small overshoot), balanced OutQuint, calm OutCubic.

    Replaces KDE's Scale (open/close) and Squash (minimise) while Bloom is the desktop.
*/

"use strict";

const FEELS = {
    calm: { open: 330, restore: 330, curve: QEasingCurve.OutCubic },
    balanced: { open: 380, restore: 360, curve: QEasingCurve.OutQuint },
    expressive: { open: 430, restore: 400, curve: QEasingCurve.OutBack },
};

// Windows that other effects animate, or that shouldn't move at all.
const SKIP = {
    "ksmserver ksmserver": [],
    "ksmserver-logout-greeter ksmserver-logout-greeter": [],
    "ksplashqml ksplashqml": [],
    "spectacle org.kde.spectacle": ["region-editor"],
};

class BloomWindows {
    constructor() {
        effect.configChanged.connect(this.loadConfig.bind(this));
        effect.animationEnded.connect(this.cleanup.bind(this));
        effects.windowAdded.connect(this.added.bind(this));
        effects.windowClosed.connect(this.closed.bind(this));
        effects.windowDataChanged.connect(this.dataChanged.bind(this));
        for (const window of effects.stackingOrder) {
            this.watchMinimize(window);
        }
        this.loadConfig();
    }

    loadConfig() {
        const feel = FEELS[effect.readConfig("Feel", "expressive")] || FEELS.expressive;
        const speed = Math.max(0.25, Number(effect.readConfig("Speed", 1.0)) || 1.0);
        const ms = v => animationTime(Math.round(v / speed));
        this.curve = feel.curve;
        this.openMs = ms(feel.open);
        this.restoreMs = ms(feel.restore);
        this.fadeInMs = ms(170);
        this.closeMs = ms(190);
        this.minimizeMs = ms(320);
        this.dockSize = Number(effect.readConfig("DockSize", 46)) || 46;
    }

    static animates(window) {
        const tags = SKIP[window.windowClass];
        if (tags && (tags.length === 0 || tags.includes(window.tag))) {
            return false;
        }
        if (window.hasDecoration) {
            return true;
        }
        // Menus, tooltips and combo-box popups have their own (fadingpopups) effect; Bloom's
        // own panels and pop-ups are layer surfaces and animate themselves.
        if (window.popupWindow || window.lockScreen || window.outline || !window.managed) {
            return false;
        }
        return window.normalWindow || window.dialog;
    }

    // Keep blur and contrast behind translucent windows while they're scaled.
    force(window) {
        window.setData(Effect.WindowForceBackgroundContrastRole, true);
        window.setData(Effect.WindowForceBlurRole, true);
    }
    cleanup(window) {
        window.setData(Effect.WindowForceBackgroundContrastRole, null);
        window.setData(Effect.WindowForceBlurRole, null);
    }

    // ---- open / close
    added(window) {
        this.watchMinimize(window);
        if (effects.hasActiveFullScreenEffect || !window.visible || !BloomWindows.animates(window)) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowAddedGrabRole)) {
            return;
        }
        this.force(window);
        window.bloomOpen = animate({
            window: window,
            duration: this.openMs,
            curve: this.curve,
            animations: [
                { type: Effect.Scale, from: 0.9 },
                { type: Effect.Translation, from: { value1: 0, value2: 18 }, to: { value1: 0, value2: 0 } },
                { type: Effect.Opacity, from: 0, duration: this.fadeInMs, curve: QEasingCurve.OutCubic },
            ],
        });
    }

    closed(window) {
        if (effects.hasActiveFullScreenEffect || !window.visible || window.skipsCloseAnimation || !BloomWindows.animates(window)) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowClosedGrabRole)) {
            return;
        }
        if (window.bloomOpen) {
            cancel(window.bloomOpen);
            delete window.bloomOpen;
        }
        this.force(window);
        window.bloomClose = animate({
            window: window,
            duration: this.closeMs,
            curve: QEasingCurve.OutCubic,
            animations: [
                { type: Effect.Scale, to: 0.92 },
                { type: Effect.Opacity, to: 0, curve: QEasingCurve.InQuad },
            ],
        });
    }

    dataChanged(window, role) {
        // Another effect took over this window's open or close animation.
        if (role === Effect.WindowAddedGrabRole && window.bloomOpen && effect.isGrabbed(window, role)) {
            cancel(window.bloomOpen);
            delete window.bloomOpen;
            this.cleanup(window);
        } else if (role === Effect.WindowClosedGrabRole && window.bloomClose && effect.isGrabbed(window, role)) {
            cancel(window.bloomClose);
            delete window.bloomClose;
            this.cleanup(window);
        }
    }

    // ---- minimise / restore, into and out of the dock
    watchMinimize(window) {
        if (window.bloomWatched) {
            return;
        }
        window.bloomWatched = true;
        window.minimizedChanged.connect(() => {
            if (window.minimized) {
                this.minimized(window);
            } else {
                this.unminimized(window);
            }
        });
    }

    // Where the window goes: the taskbar icon if someone set one, else the middle of Bloom's
    // dock (centred at the bottom of the window's screen).
    target(window) {
        const icon = window.iconGeometry;
        if (icon && icon.width > 0 && icon.height > 0) {
            return icon;
        }
        const s = window.screen ? window.screen.geometry : effects.virtualScreenGeometry;
        const d = this.dockSize;
        return { x: s.x + s.width / 2 - d / 2, y: s.y + s.height - 12 - 34 - d / 2, width: d, height: d };
    }

    path(window) {
        const g = window.geometry;
        const t = this.target(window);
        return {
            scale: Math.max(0.04, Math.min(t.width / Math.max(1, g.width), t.height / Math.max(1, g.height))),
            dx: t.x + t.width / 2 - (g.x + g.width / 2),
            dy: t.y + t.height / 2 - (g.y + g.height / 2),
        };
    }

    minimized(window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (window.bloomRestore) {
            if (redirect(window.bloomRestore, Effect.Backward)) {
                return;
            }
            cancel(window.bloomRestore);
            delete window.bloomRestore;
        }
        if (window.bloomMinimize) {
            if (redirect(window.bloomMinimize, Effect.Forward)) {
                return;
            }
            cancel(window.bloomMinimize);
        }
        const p = this.path(window);
        this.force(window);
        window.bloomMinimize = animate({
            window: window,
            duration: this.minimizeMs,
            curve: QEasingCurve.InOutCubic,
            keepAlive: false,
            animations: [
                { type: Effect.Scale, from: 1.0, to: p.scale },
                { type: Effect.Translation, from: { value1: 0, value2: 0 }, to: { value1: p.dx, value2: p.dy } },
                { type: Effect.Opacity, from: 1.0, to: 0.0, curve: QEasingCurve.InQuint },
            ],
        });
    }

    unminimized(window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (window.bloomMinimize) {
            if (redirect(window.bloomMinimize, Effect.Backward)) {
                return;
            }
            cancel(window.bloomMinimize);
            delete window.bloomMinimize;
        }
        if (window.bloomRestore) {
            if (redirect(window.bloomRestore, Effect.Forward)) {
                return;
            }
            cancel(window.bloomRestore);
        }
        const p = this.path(window);
        this.force(window);
        window.bloomRestore = animate({
            window: window,
            duration: this.restoreMs,
            curve: this.curve,
            keepAlive: false,
            animations: [
                { type: Effect.Scale, from: p.scale, to: 1.0 },
                { type: Effect.Translation, from: { value1: p.dx, value2: p.dy }, to: { value1: 0, value2: 0 } },
                { type: Effect.Opacity, from: 0.0, duration: this.fadeInMs, curve: QEasingCurve.OutCubic },
            ],
        });
    }
}

new BloomWindows();
