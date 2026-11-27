pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"
import "../lang/Embedded.js" as Embedded

Singleton {
    id: root

    readonly property string lang: Prefs.language
    readonly property var codes: ["uz", "en"]

    property var tables: ({})

    // Shipping a script fallback avoids raw labels such as unit.bps or
    // power.sleep when user state/JSON files are missing or load late.
    readonly property var table: root.tables[root.lang]
        || (root.lang === "uz" ? Embedded.uz : Embedded.en)
    readonly property var fallback: root.tables["en"] || Embedded.en

    function t(key) {
        const value = root.table[key];
        if (value !== undefined)
            return value;
        const spare = root.fallback[key];
        if (spare !== undefined)
            return spare;
        const builtin = root.lang === "uz" ? Embedded.uz[key] : Embedded.en[key];
        return builtin !== undefined ? builtin : key;
    }

    function list(key) {
        const value = root.t(key);
        return Array.isArray(value) ? value : [];
    }

    function plural(key, n) {
        const forms = root.t(key);
        if (typeof forms === "string")
            return forms;

        return Math.abs(n) === 1 ? forms.one : forms.many;
    }

    function count(key, n) {
        return n + " " + root.plural(key, n);
    }

    readonly property string dir:
        Quickshell.shellDir + "/lang/"

    function absorb(code, text) {
        try {
            const next = Object.assign({}, root.tables);
            next[code] = JSON.parse(text);
            root.tables = next;
        } catch (e) {
            console.warn("i18n: broken table for " + code);
        }
    }

    FileView {
        path: root.dir + "en.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.absorb("en", text())
    }

    FileView {
        path: root.dir + "uz.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.absorb("uz", text())
    }

}
