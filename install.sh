#!/usr/bin/env bash
# Copies the shell plugins in this repo into ~/.config/omarchy/plugins/
# (Omarchy does not load symlinked plugins) and puts each one on the bar.
#
#   ./install.sh               install or update every plugin
#   ./install.sh <id>          install or update one plugin
#   ./install.sh --remove <id> take a plugin off the bar and delete it
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dest="$HOME/.config/omarchy/plugins"
shell_json="$HOME/.config/omarchy/shell.json"

remove() {
  local id="$1" tmp
  tmp="$(mktemp)"
  jq --arg id "$id" '.bar.layout |= with_entries(.value |= map(select(.id != $id)))' "$shell_json" >"$tmp"
  mv "$tmp" "$shell_json"
  rm -rf "${dest:?}/$id"
  echo "removed $id"
}

# The running shell keeps the code it first loaded for a plugin, even after
# a reload, so an update only takes effect once the shell restarts.
restart_needed=0

install_one() {
  local src="$1" id
  id="$(jq -r .id "$src/manifest.json")"
  if [[ -d "$dest/$id" ]] && ! diff -rq "$src" "$dest/$id" >/dev/null; then
    restart_needed=1
  fi
  rm -rf "${dest:?}/$id"
  mkdir -p "$dest/$id"
  cp -r "$src/." "$dest/$id/"
  omarchy plugin validate "$dest/$id"
  # A new plugin is unknown to the bar until the shell rescans the folder.
  omarchy-shell -q shell reloadPlugins
  # "put" leaves a widget that is already on the bar where it is.
  for _ in {1..10}; do
    omarchy bar put "$id" --before omarchy.tray 2>/dev/null && return
    sleep 1
  done
  echo "could not put $id on the bar; try: omarchy bar put $id" >&2
  return 1
}

if [[ "${1:-}" == "--remove" ]]; then
  remove "${2:?usage: ./install.sh --remove <plugin-id>}"
  exit 0
fi

for src in "$repo"/plugins/*/; do
  [[ -n "${1:-}" && "$(basename "$src")" != "$1" ]] && continue
  install_one "${src%/}"
done

if (( restart_needed )); then
  echo "restarting the Omarchy shell to load the updated code"
  omarchy restart shell >/dev/null 2>&1
fi
