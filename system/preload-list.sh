#!/bin/sh
# Caelestia Session Flow: lists the files Caelestia's shell and the lock screen read when
# they start (their libraries, QML and caches), for the boot pre-load (see preload).
# Run by the plugin a while after the shell starts; writes
# ~/.cache/caelestia-session-flow/preload.list. Reads nothing private, writes one file.
set -e
out="${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-session-flow"
mkdir -p "$out"
tmp="$out/.preload.list.new"
{
    # Libraries and other files the running shell has mapped.
    for pid in $(pgrep -u "$(id -u)" -x quickshell); do
        awk '$6 ~ /^\// { print $6 }' "/proc/$pid/maps" 2>/dev/null
    done
    # What the lock screen had mapped (it records this itself at boot).
    cat "$out/preload-greeter.list" 2>/dev/null || true
    # The shell's and the lock screen's QML, caches and Caelestia's own Qt plugins.
    for d in "$HOME/.config/quickshell/caelestia" "${XDG_CACHE_HOME:-$HOME/.cache}/quickshell" \
             "$HOME/.local/lib/qt6/qml" "$HOME/.local/share/plasma/shells/caelestia.desktop/contents/lockscreen" \
             "${XDG_CACHE_HOME:-$HOME/.cache}/kscreenlocker_greet"; do
        [ -d "$d" ] && find "$d" -type f -size -32M \( -name '*.qml' -o -name '*.js' -o -name '*.qmlc' -o -name '*.jsc' -o -name '*.so' -o -name 'qmldir' -o -name '*.json' -o -name '*.ttf' -o -name '*.otf' -o -name '*.svg' -o -name '*.png' \) 2>/dev/null
    done
} | grep -v -e '^/dev/' -e '^/proc/' -e '^/memfd' -e ' (deleted)$' | sort -u \
  | while IFS= read -r f; do
        # Skip the few huge libraries (LLVM, CUDA, the NVIDIA shader compiler): they are most
        # of the volume, and reading them at boot competed with everything else for the disk.
        [ -f "$f" ] && [ "$(stat -c %s "$f" 2>/dev/null || echo 0)" -le 25000000 ] && printf '%s\n' "$f"
    done > "$tmp"
mv -f "$tmp" "$out/preload.list"
echo "$(wc -l < "$out/preload.list") files"
