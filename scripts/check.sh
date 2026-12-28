#!/bin/sh
# Check that Bloom loads, without touching the running desktop.
#
#   scripts/check.sh        prints QML errors and warnings; exit 1 if the config failed
#
# Bloom runs in a throwaway session: an invisible (virtual) KWin, its own D-Bus bus, and a
# temporary home with copies of your settings and colours. So the check can't show a second
# dock or bar, take over Bloom's D-Bus names, or rewrite your colour scheme.
dir=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d /tmp/bloom-check.XXXXXX) || exit 2
trap 'sleep 1; rm -rf "$tmp" 2>/dev/null' EXIT
mkdir -p "$tmp/.config/bloom" "$tmp/.cache/bloom" "$tmp/.local/share" "$tmp/.local/state" "$tmp/run"
chmod 700 "$tmp/run"
cp "$HOME/.config/bloom/settings.json" "$tmp/.config/bloom/" 2>/dev/null
cp "$HOME/.cache/bloom/colors.json" "$tmp/.cache/bloom/" 2>/dev/null

cat > "$tmp/inner.sh" <<EOF
#!/bin/sh
exec timeout 8 qs -p "$dir"
EOF
chmod +x "$tmp/inner.sh"

HOME="$tmp" XDG_CONFIG_HOME="$tmp/.config" XDG_CACHE_HOME="$tmp/.cache" XDG_DATA_HOME="$tmp/.local/share" \
XDG_STATE_HOME="$tmp/.local/state" XDG_RUNTIME_DIR="$tmp/run" \
    timeout 30 dbus-run-session -- kwin_wayland --virtual --width 1920 --height 1080 --socket bloom-check \
    --no-lockscreen --exit-with-session "$tmp/inner.sh" >"$tmp/log" 2>&1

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
