pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    function usbIcon(summary) {
        const title = String(summary || "").toLowerCase();
        const disconnected = /uzildi|ajratildi|disconnected|removed|unplugged/.test(title);
        return Quickshell.shellDir + "/assets/icons/usb-" + (disconnected ? "disconnected" : "connected") + ".png";
    }

    function iconFor(n) {
        if (!n) return "";
        if (n.appName === "HyprHub USB") return root.usbIcon(n.summary);
        return n.appIcon || "";
    }

    function of(n) {
        if (!n)
            return "default";

        const app = (n.appName || "").toLowerCase();
        const summary = (n.summary || "").toLowerCase();
        const body = (n.body || "").toLowerCase();

        if (root.shotPath(n) !== "")
            return "screenshot";

        if (app.indexOf("pacman") !== -1 || app.indexOf("paru") !== -1
            || app.indexOf("yay") !== -1
            || summary.indexOf("update") !== -1
            || summary.indexOf("upgrade") !== -1
            || summary.indexOf("package") !== -1
            || summary.indexOf("yangilan") !== -1
            || summary.indexOf("paket") !== -1)
            return "update";

        if (app.indexOf("weather") !== -1 || app.indexOf("ob-havo") !== -1
            || summary.indexOf("weather") !== -1
            || summary.indexOf("ob-havo") !== -1)
            return "weather";

        if (body.indexOf("%") !== -1
            && (summary.indexOf("batter") !== -1 || summary.indexOf("batareya") !== -1))
            return "default";

        return "default";
    }

    function shotPath(n) {
        if (!n)
            return "";

        const app = (n.appName || "").toLowerCase();
        const shotApp = app.indexOf("grim") !== -1
                     || app.indexOf("shot") !== -1
                     || app.indexOf("screenshot") !== -1
                     || app.indexOf("spectacle") !== -1;

        const candidates = [n.image || "", n.body || "", n.summary || ""];
        for (const c of candidates) {
            const m = c.match(/(\/[^\s"'<>]*\.(?:png|jpe?g|webp))/i);
            if (!m)
                continue;
            let path = m[1];
            const home = path.lastIndexOf("/home/");
            if (home > 0)
                path = path.substring(home);
            return path.replace(/\/{2,}/g, "/");
        }
        return "";
    }
}
