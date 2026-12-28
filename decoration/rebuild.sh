#!/bin/sh
# Build the Bloom window decoration as a pacman package and install it (asks for your password
# through polkit). Run after Plasma updates; Bloom Settings → Windows → Rebuild does this for you.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${XDG_CACHE_HOME:-$HOME/.cache}/bloom/makepkg"
rm -rf "$OUT"
mkdir -p "$OUT"
cd "$HERE"
BUILDDIR="$OUT" PKGDEST="$OUT" makepkg -f --noconfirm >"$OUT/build.log" 2>&1 || { tail -20 "$OUT/build.log"; exit 1; }
pkexec pacman -U --noconfirm "$OUT"/bloom-decoration-*.pkg.tar.zst
mkdir -p "${XDG_STATE_HOME:-$HOME/.local/state}/bloom"
pacman -Q kdecoration | awk '{print $2}' > "${XDG_STATE_HOME:-$HOME/.local/state}/bloom/decoration-built-against"
python3 "$HERE/../scripts/session.py" look
echo ok
