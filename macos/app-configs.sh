#!/bin/bash
# Save/restore settings of apps that rewrite their own config file (so stow symlinks
# would be replaced). Files live in macos/app-configs/ and are COPIED, not linked.
#   ./app-configs.sh save      app -> repo   (run after changing settings, review git diff)
#   ./app-configs.sh restore   repo -> app   (quit the app first; setup-macos.sh does this)
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)/app-configs"

# repo path (under app-configs/)  |  location on the Mac
FILES=(
  "flameshot/flameshot.ini|$HOME/.config/flameshot/flameshot.ini"
  "hrm/config.json|$HOME/Library/Application Support/HRM/config.json"
)

mode="${1:-}"
for entry in "${FILES[@]}"; do
    repo="$DIR/${entry%%|*}"
    app="${entry#*|}"
    case "$mode" in
        save)
            mkdir -p "$(dirname "$repo")"
            cp "$app" "$repo" && echo "saved   $app"
            ;;
        restore)
            if [ -f "$repo" ]; then
                mkdir -p "$(dirname "$app")"
                cp "$repo" "$app" && echo "restored $app"
            fi
            ;;
        *)
            echo "usage: $0 save|restore" >&2
            exit 1
            ;;
    esac
done
