#!/usr/bin/env bash
# Noctalia [hooks] theme_mode_changed
set -uo pipefail

mode="${1:-${NOCTALIA_THEME_MODE:-}}"
case "$mode" in
  dark)  mapping=tcn; gtk_theme=adw-gtk3-dark ;;
  light) mapping=tcd; gtk_theme=adw-gtk3 ;;
  *) printf 'Usage: %s <light|dark>\n' "$0" >&2; exit 2 ;;
esac

warnings=()
warn() {
  warnings+=("$1")
  printf '%s\n' "$1" >&2
}

has_gtk_theme() {
  local dir
  local -a dirs
  IFS=: read -ra dirs <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
  dirs+=("${XDG_DATA_HOME:-$HOME/.local/share}")
  [[ -r "$HOME/.themes/$1/gtk-3.0/gtk.css" ]] && return 0
  for dir in "${dirs[@]}"; do
    [[ -r "$dir/themes/$1/gtk-3.0/gtk.css" ]] && return 0
  done
  return 1
}

# Noctalia manages the CSS imports. GTK 3 choosers also need a theme name.
interface=org.gnome.desktop.interface
gsettings set "$interface" color-scheme "prefer-$mode" || warn "Color preference failed"
if has_gtk_theme "$gtk_theme"; then
  gsettings set "$interface" gtk-theme "$gtk_theme" || warn "GTK theme failed"
else
  warn "GTK theme $gtk_theme missing. Install adw-gtk3."
fi

neovim_setup() {
  local socket tmp="${TMPDIR:-/tmp}/nvim.${USER:-$(id -un)}"
  local -a sockets=("$tmp"/nvim.*.0 "$tmp"/*/nvim.*.0 /tmp/nvim_journal.socket)
  if [[ -n ${XDG_RUNTIME_DIR:-} && $XDG_RUNTIME_DIR != "$tmp" ]]; then
    sockets+=("$XDG_RUNTIME_DIR"/nvim.*.0 "$XDG_RUNTIME_DIR"/*/nvim.*.0)
  fi

  # Only send keys when the Space mapping exists in this instance.
  local expr="empty(maparg(' $mapping', 'n', 0, 1))"
  expr+=" ? execute('set background=$mode')"
  expr+=" : nvim_input('<C-\><C-N><Space>$mapping')"
  for socket in "${sockets[@]}"; do
    [[ -S "$socket" && -O "$socket" ]] || continue
    timeout 2s nvim --server "$socket" --remote-expr "$expr" >/dev/null ||
      warn "Neovim did not respond on $socket"
  done
}

neovim_setup

# Allow Noctalia's templates to finish before reloading Sway.
sleep 1
swaymsg reload || warn "Sway reload failed"

# Opt in only for cached GTK dialogs. Restarting the backend closes open pickers.
if [[ ${REFRESH_GTK_PORTAL:-0} == 1 ]]; then
  systemctl --user try-restart xdg-desktop-portal-gtk.service || warn "GTK portal refresh failed"
fi

if (( ${#warnings[@]} )); then
  notify-send -t 5000 "Theme change incomplete" "$(printf '%s\n' "${warnings[@]}")"
  exit 1
fi
notify-send -t 3000 "theme-changed" "Mode '$mode' applied"
