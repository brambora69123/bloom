.pragma library
// Which plural form a count takes in a language (CLDR plural rules, whole numbers only).
// Catalogues give each plural string as { "one": …, "few": …, "many": …, "other": … }, with
// the forms that language uses (see forms() below). Shared by services/I18n.qml and the
// generated Strings.js of the lock screen and Alt+Tab (scripts/i18n.py).

function base(lang) {
    return String(lang).split(/[_-]/)[0];
}

function category(lang, n) {
    n = Math.abs(Math.floor(Number(n) || 0));
    const m10 = n % 10, m100 = n % 100;
    switch (base(lang)) {
    case "cs": case "sk":
        return n === 1 ? "one" : n >= 2 && n <= 4 ? "few" : "other";
    case "pl":
        return n === 1 ? "one" : m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14) ? "few" : "many";
    case "ru": case "uk":
        return m10 === 1 && m100 !== 11 ? "one" : m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14) ? "few" : "many";
    case "fr": case "pt": case "hi":
        return n <= 1 ? "one" : "other";
    case "ja": case "ko": case "zh": case "id": case "vi":
        return "other";
    default:   // en, de, es, it, nl, sv, tr
        return n === 1 ? "one" : "other";
    }
}

function forms(lang) {
    switch (base(lang)) {
    case "cs": case "sk": return ["one", "few", "other"];
    case "pl": case "ru": case "uk": return ["one", "few", "many"];
    case "ja": case "ko": case "zh": case "id": case "vi": return ["other"];
    default: return ["one", "other"];
    }
}
