#!/bin/sh
# Check that Bloom loads, without touching the running desktop.
#
#   scripts/check.sh                       prints QML errors and warnings; exit 1 if the config failed
#   scripts/check.sh --page windows a.png  also opens Bloom Settings on that page (style, motion,
#                                          panels, windows, about) and saves a screenshot of it
#   CHECK_SCALE=2 scripts/check.sh ...    the same on a 4K screen at 200% (logical size stays 1920×1080)
#   scripts/check.sh --run test.sh         runs test.sh once Bloom is up (for up to 40 s), with
#                                          $BLOOM (this repo) and $SHOT (spectacle command) set;
#                                          scripts/ei-input.py clicks and types in the session
#
# More knobs, as environment variables:
#   CHECK_SETTINGS=file.json   use these Bloom settings instead of a copy of yours
#   CHECK_PREPARE=prep.sh      run prep.sh inside the temporary home before KWin starts
#                              (e.g. kwriteconfig6 for the test KWin); $BLOOM is set
#   CHECK_TIME=40              seconds a --run script may take
#   CHECK_LOG=file.log         keep the whole session log (Bloom's console.log/warn, KWin's output)
#
# Bloom runs in a throwaway session: an invisible (virtual) KWin, its own D-Bus bus, and a
# temporary home with copies of your settings and colours. So the check can't show a second
# dock or bar, take over Bloom's D-Bus names, or rewrite your colour scheme.
dir=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d /tmp/bloom-check.XXXXXX) || exit 2
trap 'sleep 1; rm -rf "$tmp" 2>/dev/null' EXIT
mkdir -p "$tmp/.config/bloom" "$tmp/.cache/bloom" "$tmp/.local/share" "$tmp/.local/state" "$tmp/run"
chmod 700 "$tmp/run"
cp "${CHECK_SETTINGS:-$HOME/.config/bloom/settings.json}" "$tmp/.config/bloom/settings.json" 2>/dev/null ||
    echo '{}' > "$tmp/.config/bloom/settings.json"   # a fresh install: Bloom's defaults
cp "$HOME/.cache/bloom/colors.json" "$tmp/.cache/bloom/" 2>/dev/null
time=${CHECK_TIME:-40}

# KWin takes a virtual screen's scale from its saved display config, not from --scale.
scale=${CHECK_SCALE:-1}
cat > "$tmp/.config/kwinoutputconfig.json" <<EOF
[{"name": "outputs", "data": [{"connectorName": "Virtual-0", "scale": $scale, "transform": "Normal",
  "mode": {"basic": {"width": $((1920 * scale)), "height": $((1080 * scale)), "refreshRate": 60000}, "flags": 1}}]},
 {"name": "setups", "data": [{"lidClosed": false, "outputs": [{"enabled": true, "outputIndex": 0,
  "position": {"x": 0, "y": 0}, "priority": 0, "replicationSource": ""}]}]}]
EOF

page=""; shot=""; test=""
if [ "$1" = "--page" ]; then page=$2; shot=$(realpath -m "$3"); fi
if [ "$1" = "--run" ]; then test=$(realpath "$2"); fi

if [ -n "$test" ]; then
    cat > "$tmp/inner.sh" <<EOF
#!/bin/sh
export BLOOM="$dir"
export SHOT="spectacle -b -n -f -o"
timeout $((time + 5)) qs -p "$dir" &
sleep 4
timeout $time sh "$test"
kill %1
wait
EOF
elif [ -n "$page" ]; then
    cat > "$tmp/inner.sh" <<EOF
#!/bin/sh
timeout 12 qs -p "$dir" &
sleep 4
qs ipc -p "$dir" call bloom settingsPage "$page"
sleep 3
spectacle -b -n -f -o "$shot" >/dev/null 2>&1
wait
EOF
else
    cat > "$tmp/inner.sh" <<EOF
#!/bin/sh
exec timeout 8 qs -p "$dir"
EOF
fi
chmod +x "$tmp/inner.sh"

if [ -n "$CHECK_PREPARE" ]; then
    HOME="$tmp" XDG_CONFIG_HOME="$tmp/.config" XDG_CACHE_HOME="$tmp/.cache" XDG_DATA_HOME="$tmp/.local/share" \
    XDG_STATE_HOME="$tmp/.local/state" BLOOM="$dir" sh "$CHECK_PREPARE"
fi

HOME="$tmp" XDG_CONFIG_HOME="$tmp/.config" XDG_CACHE_HOME="$tmp/.cache" XDG_DATA_HOME="$tmp/.local/share" \
XDG_STATE_HOME="$tmp/.local/state" XDG_RUNTIME_DIR="$tmp/run" \
    timeout $((time + 20)) dbus-run-session -- kwin_wayland --virtual --width $((1920 * scale)) --height $((1080 * scale)) \
    --socket bloom-check \
    --no-lockscreen --exit-with-session "$tmp/inner.sh" >"$tmp/log" 2>&1

[ -n "$CHECK_LOG" ] && cp "$tmp/log" "$CHECK_LOG"

# App icons draw their symbols from assets/BloomSymbols.ttf, built from services/Glyphs.qml.
python3 "$dir/scripts/icon-font.py" --check || echo "WARN: app icon font is out of date"
# Translations: the template must list every string in the code, and no translation may break
# its placeholders (missing ones are fine; they show in English).
python3 "$dir/scripts/i18n.py" check >/dev/null || echo "WARN: translations: see scripts/i18n.py check"

# Bloom's own problems only (not KWin's or Qt's noise about the throwaway session).
grep -a -E "ERROR|caused by|TypeError|ReferenceError|qml.*(WARN|Warning)|WARN.*@" "$tmp/log" \
    | grep -a -v -E "built against|appletsrc|pipewire"   # no audio in the throwaway session
if grep -a -q "Configuration Loaded" "$tmp/log" && ! grep -a -q "Failed to load configuration" "$tmp/log"; then
    echo "Bloom loads."
    exit 0
fi
echo "Bloom failed to load. Last lines:"
tail -n 15 "$tmp/log"
exit 1
