#!/bin/bash
# Bootstrap a fresh Mac. Run from anywhere: ./macos/setup-macos.sh
set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")/.." && pwd)"

# Steps that can't be scripted: print what to do, wait for Enter.
manual_step() {
    echo
    echo "=== MANUAL STEP ==="
    printf '%s\n' "$1"
    read -rp "Press Enter once done... "
}
GIT_NAME="Afonso Oliveira e Silva"
# Prompt for the git email (GitHub noreply address) so it isn't stored in the repo.
# Can also be passed in: GIT_EMAIL=... ./setup-macos.sh
if [ -z "${GIT_EMAIL:-}" ]; then
    read -rp "Git email (GitHub noreply address): " GIT_EMAIL
fi
if [ -z "${PERSONAL_EMAIL:-}" ]; then
    read -rp "Personal git email (for dotfiles/ObsidianVault): " PERSONAL_EMAIL
fi

export PATH="$HOME/.local/bin:$PATH"
mkdir -p "$HOME/.local/bin"

# --- Homebrew ---
if ! command -v brew >/dev/null 2>&1 && [ ! -x /opt/homebrew/bin/brew ]; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv zsh 2>/dev/null || /usr/local/bin/brew shellenv zsh)"
if ! grep -qs 'brew shellenv' "$HOME/.zprofile"; then
    echo >> "$HOME/.zprofile"
    echo 'eval "$(/opt/homebrew/bin/brew shellenv zsh)"' >> "$HOME/.zprofile"
fi

# Third-party tap: Homebrew requires trusting it (the cask only downloads HRM.zip, no scripts)
brew tap wontaeyang/hrm
brew trust --cask wontaeyang/hrm/hrm
# FelixKratz formulae (build pinned release tarballs from source)
brew tap FelixKratz/formulae
brew trust --formula FelixKratz/formulae/borders FelixKratz/formulae/sketchybar

brew bundle --file="$DOTFILES/macos/Brewfile"

# Go formatter used by conform.nvim that has no Homebrew formula (pinned; the Go module proxy verifies checksums)
if [ ! -x "$HOME/go/bin/goimports-reviser" ]; then
    go install github.com/incu6us/goimports-reviser/v3@v3.13.2
fi

# Launch Hammerspoon and HRM (home row mods) at login; AeroSpace has start-at-login in its config
for app in Hammerspoon HRM; do
    osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"/Applications/$app.app\", hidden:true}" >/dev/null 2>&1 || true
done

# --- MaCursor (no Homebrew cask): pinned release, verified by sha256 ---
MACURSOR_VERSION="3.0.0"
MACURSOR_SHA256="d716143e9c12ac2e17cb6b99196dc902b3a0ee7c29f3d14a358f645dcb6754b4"
if [ ! -d /Applications/MaCursor.app ]; then
    MC_DIR="$(mktemp -d)"
    curl -fsSL -o "$MC_DIR/MaCursor.dmg" "https://github.com/writronic/MaCursor/releases/download/v${MACURSOR_VERSION}/MaCursor.dmg"
    if echo "$MACURSOR_SHA256  $MC_DIR/MaCursor.dmg" | shasum -a 256 -c -; then
        hdiutil attach -nobrowse -readonly -mountpoint "$MC_DIR/mnt" "$MC_DIR/MaCursor.dmg" >/dev/null
        cp -R "$MC_DIR/mnt/MaCursor.app" /Applications/
        hdiutil detach "$MC_DIR/mnt" >/dev/null
    else
        echo "WARNING: MaCursor checksum mismatch, not installing" >&2
    fi
    rm -rf "$MC_DIR"
fi

# --- Flameshot (cask disabled in Homebrew: not notarized): pinned release, sha256-checked ---
# Build is ad-hoc signed only; Gatekeeper rejects it. Nothing here clears quarantine.
FLAMESHOT_VERSION="15.0.0"
FLAMESHOT_SHA256="ff2f63fb630992385a8738f45fb819051dd6a30ff87909a8e98bfbf21170df3d"
if [ ! -d /Applications/Flameshot.app ]; then
    FS_DIR="$(mktemp -d)"
    curl -fsSL -o "$FS_DIR/Flameshot.dmg" "https://github.com/flameshot-org/flameshot/releases/download/v${FLAMESHOT_VERSION}/Flameshot-${FLAMESHOT_VERSION}-macos-arm64.dmg"
    if echo "$FLAMESHOT_SHA256  $FS_DIR/Flameshot.dmg" | shasum -a 256 -c -; then
        hdiutil attach -nobrowse -readonly -mountpoint "$FS_DIR/mnt" "$FS_DIR/Flameshot.dmg" >/dev/null
        cp -R "$FS_DIR/mnt/Flameshot.app" /Applications/
        hdiutil detach "$FS_DIR/mnt" >/dev/null
    else
        echo "WARNING: Flameshot checksum mismatch, not installing" >&2
    fi
    rm -rf "$FS_DIR"
fi

# --- KOTS (Replicated; no Homebrew formula): pinned release, sha256-checked, installed in ~/.local/bin ---
# Same release and binary that `curl https://kots.io/install | bash` installs, without running that script.
KOTS_VERSION="1.134.5"
KOTS_SHA256="2feae97e9d78c13646a41861d37d09aa39fc1d33f518201025ba31ea60012739"
if [ ! -x "$HOME/.local/bin/kubectl-kots" ]; then
    KOTS_DIR="$(mktemp -d)"
    curl -fsSL -o "$KOTS_DIR/kots.tar.gz" "https://github.com/replicatedhq/kots/releases/download/v${KOTS_VERSION}/kots_darwin_all.tar.gz"
    if echo "$KOTS_SHA256  $KOTS_DIR/kots.tar.gz" | shasum -a 256 -c -; then
        mkdir -p "$KOTS_DIR/x" "$HOME/.local/bin"
        tar -xzf "$KOTS_DIR/kots.tar.gz" -C "$KOTS_DIR/x" kots
        install -m 755 "$KOTS_DIR/x/kots" "$HOME/.local/bin/kubectl-kots"
        ln -sf kubectl-kots "$HOME/.local/bin/kots"
    else
        echo "WARNING: KOTS checksum mismatch, not installing" >&2
    fi
    rm -rf "$KOTS_DIR"
fi

# --- GPG (key generation is interactive: passphrase prompts) ---
mkdir -p "$HOME/.gnupg" && chmod 700 "$HOME/.gnupg"
echo "pinentry-program $(brew --prefix)/bin/pinentry-mac" > "$HOME/.gnupg/gpg-agent.conf"
chmod 600 "$HOME/.gnupg/gpg-agent.conf"
gpgconf --kill gpg-agent || true

if ! gpg --list-secret-keys "$GIT_EMAIL" >/dev/null 2>&1; then
    echo "No GPG key found. Generate one now (RSA and RSA, 4096, no expiry, use your work email),"
    echo "or Ctrl-C and import your old key first (gpg --import)."
    gpg --full-generate-key
    # Primary key of the newest secret key
    NEW="$(gpg --list-secret-keys --with-colons | awk -F: '/^sec/{s=1} /^fpr/&&s{l=$10;s=0} END{print l}')"
    gpg --quick-add-uid "$NEW" "$GIT_NAME <$GIT_EMAIL>"
fi

# Primary key fingerprint (has the sign capability)
FPR="$(gpg --list-secret-keys --with-colons "$GIT_EMAIL" | awk -F: '/^fpr:/{print $10; exit}')"

# --- Git ---
# Work config lives in ~/.gitconfig-main and is pulled into ~/.gitconfig with an include,
# so tools that rewrite ~/.gitconfig (infra-shell) don't wipe it. Signed commits, work identity.
GITCONFIG_MAIN="$HOME/.gitconfig-main"
git config --file "$GITCONFIG_MAIN" user.name "$GIT_NAME"
git config --file "$GITCONFIG_MAIN" user.email "$GIT_EMAIL"
git config --file "$GITCONFIG_MAIN" user.signingkey "$FPR"
git config --file "$GITCONFIG_MAIN" commit.gpgsign true
git config --file "$GITCONFIG_MAIN" tag.gpgsign true

# Personal repos: personal identity, unsigned
cat > "$HOME/.gitconfig-personal" <<EOT
[user]
	name = $GIT_NAME
	email = $PERSONAL_EMAIL
[commit]
	gpgsign = false
[tag]
	gpgsign = false
EOT

# ObsidianVault: personal identity, unsigned, merge on pull preferring remote changes
cat > "$HOME/.gitconfig-obsidian" <<EOT
[include]
	path = ~/.gitconfig-personal
[pull]
	rebase = false
[branch "main"]
	mergeOptions = -X theirs
[core]
	sshCommand = ssh -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o ConnectTimeout=15
EOT

# Pick the config by repo location (must come after the global user.* settings)
git config --file "$GITCONFIG_MAIN" "includeIf.gitdir:~/git/dotfiles/.path" "~/.gitconfig-personal"
git config --file "$GITCONFIG_MAIN" "includeIf.gitdir:~/git/ObsidianVault/.path" "~/.gitconfig-obsidian"

# Include it from the global config (last, so it wins over anything written before it)
git config --global --get-all include.path | grep -qx '~/.gitconfig-main' \
    || git config --global --add include.path '~/.gitconfig-main'

# SSH alias for personal GitHub: git clone git@personal:<user>/<repo>.git
mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
if [ ! -f "$HOME/.ssh/id_ed25519_personal" ]; then
    ssh-keygen -t ed25519 -C "$PERSONAL_EMAIL" -f "$HOME/.ssh/id_ed25519_personal"
    echo "Add ~/.ssh/id_ed25519_personal.pub to your personal GitHub account."
fi
if ! grep -qs '^Host personal$' "$HOME/.ssh/config"; then
    cat >> "$HOME/.ssh/config" <<EOT

Host personal
	HostName github.com
	User git
	IdentityFile ~/.ssh/id_ed25519_personal
	IdentitiesOnly yes
EOT
    chmod 600 "$HOME/.ssh/config"
fi

# Work SSH key (used for github.com, i.e. everything that is not the personal alias).
# ssh-keygen asks for a passphrase here; macOS keychain stores it via UseKeychain.
if [ ! -f "$HOME/.ssh/id_ed25519_work" ]; then
    ssh-keygen -t ed25519 -C "$(whoami)@$(hostname -s) work" -f "$HOME/.ssh/id_ed25519_work"
fi
if ! grep -qs '^Host github.com$' "$HOME/.ssh/config"; then
    cat >> "$HOME/.ssh/config" <<EOT

Host github.com
	HostName github.com
	User git
	IdentityFile ~/.ssh/id_ed25519_work
	IdentitiesOnly yes
	AddKeysToAgent yes
	UseKeychain yes
EOT
    chmod 600 "$HOME/.ssh/config"
fi
manual_step "Add the WORK SSH key to your work GitHub account (Settings > SSH and GPG keys > New SSH key;
  authorize it for SSO if your org requires it). Public key:
$(cat "$HOME/.ssh/id_ed25519_work.pub")
  Then run: gh auth login (choose the account you want gh to use)."

# Trust GitHub's host key, but only if it matches GitHub's published fingerprint
GH_FPR="SHA256:+DiY3wvvV6TuJJhbpZisF/zLDA0zPMSvHdkr4UvCOqU"
if ! ssh-keygen -F github.com >/dev/null 2>&1; then
    SCAN="$(mktemp)"
    ssh-keyscan -t ed25519 github.com > "$SCAN" 2>/dev/null
    if ssh-keygen -lf "$SCAN" | grep -q "$GH_FPR"; then
        cat "$SCAN" >> "$HOME/.ssh/known_hosts"
    else
        echo "WARNING: GitHub host key fingerprint mismatch, not adding to known_hosts" >&2
    fi
    rm -f "$SCAN"
fi

# --- Personal repos over SSH ---
# Wait until the personal key is accepted by GitHub
while ! grep -q "successfully authenticated" <<<"$(ssh -T git@personal 2>&1 || true)"; do
    echo "Add ~/.ssh/id_ed25519_personal.pub to your personal GitHub account (Settings > SSH keys)."
    read -rp "Press Enter to retry... "
done

# This repo: switch its remote to SSH
git -C "$DOTFILES" remote set-url origin git@personal:afonsoabc36/dotfiles.git

# Obsidian vault (path matters: git config includeIf keys off ~/git/ObsidianVault)
mkdir -p "$HOME/git"
if [ ! -d "$HOME/git/ObsidianVault" ]; then
    git clone git@personal:afonsoabc36/ObsidianVault.git "$HOME/git/ObsidianVault"
fi

# Copy public key for GitHub (Settings > SSH and GPG keys)
gpg --armor --export "$FPR" | pbcopy
manual_step "GPG public key is on your clipboard. Add it to GitHub:
  Settings > SSH and GPG keys > New GPG key (paste, save)."

# --- Symlink configs with stow ---
cd "$DOTFILES"
for dir in bat nvim starship tmux wezterm; do
    stow -v --no-folding -t "$HOME" "$dir"
done
# ControlEscape.spoon is committed as a bare gitlink (empty after cloning): fetch the pinned commit
SPOON_DIR="$DOTFILES/macos/hammerspoon/.hammerspoon/Spoons/ControlEscape.spoon"
if [ ! -f "$SPOON_DIR/init.lua" ]; then
    git clone https://github.com/jasonrudolph/ControlEscape.spoon "$SPOON_DIR"
    git -C "$SPOON_DIR" checkout cc5749931afe61c299ac8371230ec77a870b775a
fi

# tmux plugin manager (tmux-resurrect, continuum, ...), pinned to v3.1.0; plugins are installed from tmux.conf
TPM_DIR="$HOME/.tmux/plugins/tpm"
if [ ! -d "$TPM_DIR" ]; then
    git clone https://github.com/tmux-plugins/tpm "$TPM_DIR"
    git -C "$TPM_DIR" checkout v3.1.0
fi
# install_plugins needs a running tmux server that has loaded the config
if ! tmux has-session 2>/dev/null; then tmux new-session -d -s setup; fi
tmux source-file "$HOME/.tmux.conf" && "$TPM_DIR/bin/install_plugins"

cd "$DOTFILES/macos"
for dir in aerospace hammerspoon jankyborders sketchybar vorssaint; do
    stow -v --no-folding -t "$HOME" "$dir"
done

# Settings of apps that rewrite their own config (Flameshot, HRM): copied from the repo
"$DOTFILES/macos/app-configs.sh" restore

manual_step "Open each app once and grant Accessibility access:
  1. Open AeroSpace, Hammerspoon and HRM (from /Applications).
  2. System Settings > Privacy & Security > Accessibility: turn on all three.
  3. Quit and reopen each one so the permission takes effect.
  4. In HRM's menu bar panel, set your home row mod preferences (stored in the app, not in this repo).
  AeroSpace then starts sketchybar and borders by itself (after-startup-command)."

manual_step "Remap Caps Lock to Control (needed by Hammerspoon's ControlEscape spoon: tap = Esc, hold = Ctrl):
  System Settings > Keyboard > Keyboard Shortcuts... > Modifier Keys,
  pick your keyboard (built-in and any external one) and set Caps Lock to Control.
  Also turn off Show Desktop (Keyboard Shortcuts > Mission Control) if F11 is bound in Hammerspoon.
  Then Hammerspoon menu bar icon > Reload Config."

manual_step "Apps whose settings can't be restored automatically:
  - MaCursor: Theme Gallery > get 'Bibata Modern Classic', then double-click it to apply.
  - Raycast: sign in, then Settings > Advanced > Import (if you exported a .rayconfig file).
  - Flameshot: grant Screen Recording in Privacy & Security (it starts at login by itself, per flameshot.ini).
  - Vorssaint: settings come from ~/.config/vorssaint/settings.plist; grant the permissions it asks for."

manual_step "Check System Settings > General > Login Items & Extensions:
  Hammerspoon and HRM should be listed and enabled (the script's osascript step can fail silently).
  AeroSpace starts itself via start-at-login in aerospace.toml."

# sketchybar and borders are started by AeroSpace (after-startup-command in aerospace.toml)

echo "macOS setup complete!"
