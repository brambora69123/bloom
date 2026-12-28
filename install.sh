#!/usr/bin/env bash
# Install Bloom on an Arch-based system (Arch, CachyOS, EndeavourOS, Manjaro…) running KDE
# Plasma 6 on Wayland. Non-interactive and safe to re-run; AI agents can drive it too.
#
#   ./install.sh               same as --check
#   ./install.sh --check       report what's installed and what's missing (changes nothing)
#   ./install.sh --deps        install every missing package and font, required and optional
#                              ("miss" and "opt" below, except the decoration and enabling):
#                              repo packages with pacman (sudo), AUR packages with paru or yay,
#                              Google Sans Flex to ~/.local/share/fonts; then link this folder
#                              to ~/.config/quickshell/bloom
#   ./install.sh --decoration  build and install Bloom's window decoration (makepkg + pkexec)
#   ./install.sh --enable      check that Bloom loads, then make it your desktop shell
#                              (reversible: scripts/session.py disable)
#   ./install.sh --uninstall   switch back to Plasma and remove Bloom's links and caches
#   --yes                      don't ask pacman/AUR helpers for confirmation
#
# Each check prints one line: "ok   <thing>", "miss <thing>: <how to get it>" or
# "opt  <thing>: <how to get it>" (optional). --check exits 1 if anything required is missing.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
TARGET="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/bloom"
FONTS="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
YES=""
ACTION="check"
for a in "$@"; do
    case "$a" in
        --check|--deps|--decoration|--enable|--uninstall) ACTION="${a#--}" ;;
        --yes|-y) YES="--noconfirm" ;;
        -h|--help) awk 'NR > 1 && !/^#/ { exit } NR > 1 { sub(/^# ?/, ""); print }' "$0"; exit 0 ;;
        *) echo "unknown option: $a (see --help)" >&2; exit 2 ;;
    esac
done

# name | kind (pkg = pacman/AUR package, font = fontconfig family, py = python module) |
# probe | package | required?
CHECKS=(
    "Quickshell|cmd|qs|quickshell|yes"
    "KWin (Wayland)|cmd|kwin_wayland|kwin|yes"
    "KDE Plasma workspace|cmd|plasma-apply-colorscheme|plasma-workspace|yes"
    "qdbus6|cmd|qdbus6|qt6-tools|yes"
    "kwriteconfig6|cmd|kwriteconfig6|kconfig|yes"
    "Python D-Bus|py|dbus|python-dbus|yes"
    "Python GObject|py|gi|python-gobject|yes"
    "Pillow|py|PIL|python-pillow|yes"
    "Material colour utilities|py|materialyoucolor|python-materialyoucolor|yes"
    "Material Symbols Rounded|font|Material Symbols Rounded|ttf-material-symbols-variable|yes"
    "Google Sans Flex|font|Google Sans Flex|@googlesansflex|yes"
    "JetBrainsMono Nerd Font|font|JetBrainsMono Nerd Font|ttf-jetbrains-mono-nerd|yes"
    "Clipboard history (cliphist)|cmd|cliphist|cliphist|yes"
    "wl-clipboard|cmd|wl-paste|wl-clipboard|yes"
    "NetworkManager (nmcli)|cmd|nmcli|networkmanager|yes"
    "Bibata cursors|icons|Bibata-Modern-Classic|bibata-cursor-theme|no"
    "Colloid icons|icons|Colloid|colloid-icon-theme|no"
    "Spectacle (screenshots in scripts/check.sh)|cmd|spectacle|spectacle|no"
    "Konsole (apps that run in a terminal)|cmd|konsole|konsole|no"
    "Noto Sans CJK (Bloom in Chinese, Japanese, Korean)|font|Noto Sans CJK SC|noto-fonts-cjk|no"
    "Noto Sans (Bloom in Hindi and other scripts)|font|Noto Sans Devanagari|noto-fonts|no"
)

have() {   # kind probe
    case "$1" in
        cmd) command -v "$2" >/dev/null 2>&1 ;;
        py) python3 -c "import $2" >/dev/null 2>&1 ;;
        font) fc-list : family | tr ',' '\n' | grep -qx "$2" ;;
        icons) for d in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons; do
                   [ -d "$d/$2" ] && return 0
               done; return 1 ;;
    esac
}

in_repos() { LC_ALL=C pacman -Si "$1" >/dev/null 2>&1; }
aur_helper() { for h in paru yay; do command -v "$h" >/dev/null 2>&1 && { echo "$h"; return; }; done; }

how() {    # package → how to get it
    case "$1" in
        @googlesansflex) echo "./install.sh --deps downloads it from Google Fonts" ;;
        *) if in_repos "$1"; then echo "sudo pacman -S $1"; else echo "from the AUR: paru -S $1 (or yay)"; fi ;;
    esac
}

check() {
    local missing=0 name kind probe pkg req
    if [ "${XDG_SESSION_TYPE:-}" != "wayland" ] || [[ "${XDG_CURRENT_DESKTOP:-}" != *KDE* ]]; then
        echo "note you're not in a KDE Plasma Wayland session right now; Bloom needs one to run"
    fi
    for c in "${CHECKS[@]}"; do
        IFS='|' read -r name kind probe pkg req <<<"$c"
        if have "$kind" "$probe"; then
            echo "ok   $name"
        elif [ "$req" = yes ]; then
            echo "miss $name: $(how "$pkg")"; missing=1
        else
            echo "opt  $name: $(how "$pkg")"
        fi
    done
    if [ -e "$TARGET" ] && [ "$(cd "$TARGET" && pwd -P)" = "$(cd "$HERE" && pwd -P)" ]; then
        echo "ok   Bloom is at $TARGET"
    else
        echo "miss Bloom at $TARGET: ./install.sh --deps links this folder there"; missing=1
    fi
    if [ -e /usr/lib/qt6/plugins/org.kde.kdecoration3/dev.bloom.decoration.so ]; then
        echo "ok   Bloom window decoration"
    else
        echo "opt  Bloom window decoration: ./install.sh --decoration"
    fi
    if systemctl --user -q is-enabled bloom.service 2>/dev/null; then
        echo "ok   Bloom is your desktop shell"
    else
        echo "opt  Bloom is not your desktop shell yet: ./install.sh --enable"
    fi
    return $missing
}

link_target() {
    if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
        if [ "$(cd "$TARGET" 2>/dev/null && pwd -P)" = "$(cd "$HERE" && pwd -P)" ]; then return 0; fi
        echo "$TARGET already exists and isn't this folder; move it away first" >&2
        return 1
    fi
    mkdir -p "$(dirname "$TARGET")"
    ln -s "$HERE" "$TARGET" && echo "linked $TARGET -> $HERE"
}

google_sans_flex() {
    have font "Google Sans Flex" && return 0
    local url="https://github.com/google/fonts/raw/main/ofl/googlesansflex/GoogleSansFlex%5BROND,opsz,slnt,wdth,wght%5D.ttf"
    mkdir -p "$FONTS"
    curl -fsSL "$url" -o "$FONTS/GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf" &&
        fc-cache -f "$FONTS" >/dev/null && echo "installed Google Sans Flex to $FONTS"
}

deps() {
    local repo=() aur=() name kind probe pkg req
    for c in "${CHECKS[@]}"; do
        IFS='|' read -r name kind probe pkg req <<<"$c"
        have "$kind" "$probe" && continue
        [[ "$pkg" == @* ]] && continue
        if in_repos "$pkg"; then repo+=("$pkg"); else aur+=("$pkg"); fi
    done
    if [ ${#repo[@]} -gt 0 ]; then
        echo "installing with pacman: ${repo[*]}"
        sudo pacman -S --needed $YES "${repo[@]}" || return 1
    fi
    if [ ${#aur[@]} -gt 0 ]; then
        local h; h="$(aur_helper)"
        if [ -z "$h" ]; then
            echo "these come from the AUR, and no AUR helper (paru, yay) is installed: ${aur[*]}" >&2
            return 1
        fi
        echo "installing with $h: ${aur[*]}"
        "$h" -S --needed $YES "${aur[@]}" || return 1
    fi
    google_sans_flex || { echo "couldn't download Google Sans Flex" >&2; return 1; }
    link_target || return 1
    echo
    check
}

decoration() {
    local need=()
    for p in base-devel cmake ninja extra-cmake-modules kdecoration; do
        pacman -Q "$p" >/dev/null 2>&1 || need+=("$p")
    done
    if [ ${#need[@]} -gt 0 ]; then
        echo "installing build tools: ${need[*]}"
        sudo pacman -S --needed $YES "${need[@]}" || return 1
    fi
    sh "$HERE/decoration/rebuild.sh"
}

enable() {
    check >/dev/null || { check; echo; echo "install what's missing first: ./install.sh --deps" >&2; return 1; }
    echo "checking that Bloom loads (in a hidden test session)…"
    "$HERE/scripts/check.sh" || return 1
    python3 "$HERE/scripts/session.py" enable
}

uninstall() {
    python3 "$HERE/scripts/session.py" disable
    local data="${XDG_DATA_HOME:-$HOME/.local/share}"
    rm -f "$data/kwin/effects/bloom_windows"
    rm -rf "$data/kwin/tabbox/bloom"
    rm -rf "$data/plasma/shells/dev.bloom.shell" "${XDG_CACHE_HOME:-$HOME/.cache}/bloom"
    [ -L "$TARGET" ] && rm -f "$TARGET"
    echo "Bloom is off. Your settings are still in ~/.config/bloom (delete it to forget them)."
    pacman -Q bloom-decoration >/dev/null 2>&1 && echo "The window decoration is still installed: sudo pacman -R bloom-decoration"
    return 0
}

case "$ACTION" in
    check) check ;;
    deps) deps ;;
    decoration) decoration ;;
    enable) enable ;;
    uninstall) uninstall ;;
esac
