#!/usr/bin/env bash
# tests/test-color-scheme.sh — the light theme asks for "prefer-light", and a drifted color-scheme is put back
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
echo "=== Testing color-scheme ==="

# 1. No script asks for "default": the portal reads it as «no preference» and browsers stay dark
if grep -nE 'apply_theme "\$LIGHT_THEME" "default"|WANT_MODE="default"' "$REPO_DIR"/scripts/*.sh; then
    echo "  ✗ the light theme still sets color-scheme to default" >&2
    exit 1
fi
echo "  ✓ light theme sets prefer-light"

# 2. auto-theme.sh with the theme already right and color-scheme drifted to "default"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin" "$TMP_DIR/.config/xfce-night-switch"
echo "'default'" > "$TMP_DIR/scheme"
: > "$TMP_DIR/calls"
cat > "$TMP_DIR/bin/pgrep" << 'STUB'
#!/bin/sh
echo 4242
STUB
cat > "$TMP_DIR/bin/xfconf-query" << STUB
#!/bin/sh
case "\$*" in *" -s "*) echo "xfconf \$*" >> "$TMP_DIR/calls" ;; *ThemeName*) echo "Adwaita" ;; esac
STUB
cat > "$TMP_DIR/bin/gsettings" << STUB
#!/bin/sh
if [ "\$1" = get ]; then cat "$TMP_DIR/scheme"; else echo "gsettings \$*" >> "$TMP_DIR/calls"; echo "'\$5'" > "$TMP_DIR/scheme"; fi
STUB
chmod +x "$TMP_DIR"/bin/*
cat > "$TMP_DIR/.config/xfce-night-switch/config" << 'CFG'
AUTO_MODE="time"
DAY_START="00:00"
DAY_END="23:59"
LIGHT_THEME="Adwaita"
DARK_THEME="Adwaita-dark"
CFG

HOME="$TMP_DIR" PATH="$TMP_DIR/bin:$PATH" XFCE_NIGHT_SWITCH_DIR="$REPO_DIR/scripts" \
    bash "$REPO_DIR/scripts/auto-theme.sh" > "$TMP_DIR/out" 2>&1 || true

if ! grep -q "gsettings set org.gnome.desktop.interface color-scheme prefer-light" "$TMP_DIR/calls"; then
    echo "  ✗ drifted color-scheme was not put back:" >&2
    cat "$TMP_DIR/calls" "$TMP_DIR/out" >&2
    exit 1
fi
if grep -q "^xfconf" "$TMP_DIR/calls"; then
    echo "  ✗ the theme was re-applied although its name was right" >&2
    exit 1
fi
echo "  ✓ drift fixed without re-applying the theme"

# 3. A second run with color-scheme right changes nothing
: > "$TMP_DIR/calls"
HOME="$TMP_DIR" PATH="$TMP_DIR/bin:$PATH" XFCE_NIGHT_SWITCH_DIR="$REPO_DIR/scripts" \
    bash "$REPO_DIR/scripts/auto-theme.sh" > "$TMP_DIR/out" 2>&1 || true
if grep -q "color-scheme" "$TMP_DIR/calls"; then
    echo "  ✗ color-scheme was set although it was right" >&2
    exit 1
fi
echo "  ✓ no change when color-scheme is right"
echo "All color-scheme tests passed!"
