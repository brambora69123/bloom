# Translating Bloom

Bloom's interface comes in the languages listed in [`languages.json`](languages.json). People pick one in Bloom Settings → About → Language; by default Bloom follows the system's language. Anything not translated shows in English.

## Files

- [`template.json`](template.json): every string in Bloom, generated from the code by `scripts/i18n.py extract`. Each key is the English text; `note` explains it when the text alone is ambiguous, `where` lists the files that use it, and `plural: true` marks a string with a count.
- `<code>.json` (e.g. `cs.json`, `pt_BR.json`): one language. Keys are exactly the template's keys; values are the translations.

```json
{
    "Show the dock": "Zobrazit dok",
    "%1 px": "%1 px",
    "%n result|%n results": { "one": "%n výsledek", "few": "%n výsledky", "other": "%n výsledků" }
}
```

A plural string's key is `singular|plural`, and its value gives each plural form the language uses ([`plural.js`](plural.js), CLDR rules for whole numbers):

| Languages | Forms |
|---|---|
| cs, sk | `one` (1), `few` (2–4), `other` (0, 5+) |
| pl, ru, uk | `one`, `few`, `many` |
| ja, ko, zh_CN, zh_TW, id, vi | `other` |
| everything else (en, de, es, fr, it, nl, pt_BR, sv, tr, hi) | `one`, `other` (fr, pt_BR, hi: `one` is 0 and 1) |

Check your work with `python3 scripts/i18n.py check <code>` (add `-v` to list what's missing). It prints `ok` when the file is complete.

## Rules

1. **Placeholders stay.** Keep `%1`, `%2` and `%n` exactly as written (you may move them; `%n` may be dropped from a singular form like "one window"). Keep `×`, `·`, `“ ”` and `…` where they make sense in your language (use your language's own quotation marks).
2. **Short and friendly**, in the tone of Google's Material apps and Android in your language. Labels and buttons should stay about as short as the English; descriptions (the second line under a setting) can be natural sentences.
3. **Use the terms people already know** from KDE Plasma, GNOME and Android in your language: "Do not disturb", "Wallpaper", "Lock screen", "Log out", "Bluetooth" and so on. Where a string names a place in KDE's System Settings ("System Settings → Keyboard → Shortcuts → KWin", "System Settings → Language & Time"), use the names KDE itself shows in your language.
4. **Names stay as they are:** Bloom, KDE, Plasma, KWin, Quickshell, Dolphin, Konsole, GTK, Chromium, Breeze, Material, Material 3 Expressive. Key names: use the ones printed on keyboards in your language (Alt, Shift, Tab, Enter, Caps Lock, Meta); `Alt+Tab`, `Alt+Shift+Tab` and ``Alt+` `` stay as written.
5. **Date formats** (`ddd d MMM`, `dddd d MMMM`, `d MMMM`, and the `%1 %2` calendar heading) are Qt date formats: rewrite them the way dates are written in your language. Codes: `d` day, `ddd` short weekday, `dddd` weekday, `M` month number, `MMM` short month name, `MMMM` month name, `yyyy` year; anything else between single quotes is literal text. Examples: Czech `ddd d. M.` and `dddd d. MMMM`, German `ddd, d. MMM`, Japanese `M'月'd'日'(ddd)`. In `%1 %2`, %1 is the month's name and %2 the year (Japanese: `%2年%1`).
6. **`appearance wallpaper theme`** is a list of search words that find Bloom Settings in the launcher: give the words people would type in your language, lowercase, separated by spaces.
7. Write valid JSON in UTF-8, without comments.

## Glossary

| English | What it is |
|---|---|
| Bar, Dock | Bloom's floating top bar and the app dock at the bottom of the screen |
| Pin to dock / Unpin from dock | Keep an app's icon in the dock, or remove it |
| Quick settings | The panel with Wi-Fi, Bluetooth, volume and brightness |
| Caffeine | A quick-settings switch that keeps the computer from sleeping; translate the word, or use "Stay awake" if that's more natural |
| On / Off | The state of a switch |
| Tonal, Vibrant, Expressive, Neutral | Colour styles taken from the wallpaper (Material You) |
| Feel; Calm, Balanced, Expressive | How bouncy animations are |
| Dodge windows | A dock mode: it slides away when a window covers it |
| Frosted panels | Panels with a blurred, frosted-glass background |
| Match KDE apps | Give KDE apps Bloom's colours too |
| Shell | In the memory list: the Quickshell process that draws Bloom |
| KWin bridge | A small Bloom helper that talks to KWin (the window manager) |
| Files | The title of a sample window in a preview picture |
| now, %1 min | How long ago a notification arrived |
| %1 in %2… | Power menu countdown: "Restart in 5…" |
| Image · %1 | A copied image in the clipboard history; %1 is its size (e.g. 1920×1080) |
| System (%1) | The language choice that follows the system; %1 is that language's name |

## Adding a language

Add it to `languages.json` (`code`, its own `name`, the `english` name), add its plural rule to `plural.js` and `scripts/i18n.py` (`plural_forms`) if it isn't there, then create `<code>.json` from the template and check it.
