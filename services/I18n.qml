pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "../i18n/plural.js" as Plural

// Bloom's translations (Quickshell has no Qt translators, so this is a small one of its own).
//
// Wrap every string people read:   I18n.tr("Show the dock")
//   with a note for translators:    I18n.tr("ddd d MMM", "Qt date format of the bar's clock")
//   with numbers:                   I18n.tr("%1 px").arg(r)
//   with a count:                   I18n.trn("%n result", "%n results", n)
// Strings must be literals, so scripts/i18n.py can find them. The text follows the language
// picked in Bloom Settings → About (Config.s.language; "" = the system's), and changing it
// re-evaluates every binding that called tr(), so nothing needs a restart.
//
// Catalogues: i18n/<code>.json, { "English": "translation", "%n result|%n results": { "one":
// …, "other": … } }, checked against the strings in the code by `scripts/i18n.py check`.
Singleton {
    id: root

    readonly property var languages: parse(languagesFile.text(), [])     // i18n/languages.json
    // The system's UI language, as one of ours ("" if none matches).
    readonly property string system: {
        const have = languages.map(l => l.code);
        for (const ui of Qt.locale().uiLanguages) {
            const code = String(ui).replace("-", "_");
            const lang = code.split("_")[0];
            const region = code.split("_")[1] ?? "";
            if (have.indexOf(code) >= 0)
                return code;
            if (lang === "zh")
                return /TW|HK|MO|Hant/.test(code) ? "zh_TW" : "zh_CN";
            const any = have.find(c => c.split("_")[0] === lang);
            if (any)
                return any;
        }
        return "en";
    }
    readonly property string language: {
        const chosen = Config.s.language;
        return chosen && languages.some(l => l.code === chosen) ? chosen : system;
    }
    // Day and month names, number formats: the language's own (English: no region's quirks).
    readonly property var locale: Qt.locale(language === "en" ? "en_GB" : language)
    property var catalog: ({})

    function parse(text, fallback) {
        try {
            return JSON.parse(text);
        } catch (e) {
            return fallback;
        }
    }

    function nameOf(code) {
        return languages.find(l => l.code === code)?.name ?? code;
    }

    // `comment` is only for translators (scripts/i18n.py puts it in i18n/template.json).
    function tr(text, comment) {
        const t = root.catalog[text];
        return typeof t === "string" && t.length > 0 ? t : text;
    }

    function trn(singular, plural, n, comment) {
        const forms = root.catalog[singular + "|" + plural];
        let t = "";
        if (forms && typeof forms === "object")
            t = forms[Plural.category(root.language, n)] || forms.other || "";
        if (!t)
            t = n === 1 ? singular : plural;
        return t.replace(/%n/g, root.locale.toString(n));
    }

    // Formats a date with a (translatable) Qt date format, in the current language.
    function date(d, format) {
        return root.locale.toString(d, format);
    }

    FileView {
        id: languagesFile
        path: Quickshell.shellDir + "/i18n/languages.json"
        blockLoading: true
    }
    FileView {
        id: catalogFile
        path: root.language === "en" ? "" : Quickshell.shellDir + "/i18n/" + root.language + ".json"
        blockLoading: true
        onLoaded: root.catalog = root.parse(text(), {})
        onLoadFailed: root.catalog = ({})
        onPathChanged: if (!path) root.catalog = ({})
    }
    Component.onCompleted: if (catalogFile.path) root.catalog = parse(catalogFile.text(), {})
}
