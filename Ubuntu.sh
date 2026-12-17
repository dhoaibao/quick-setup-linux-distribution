#!/bin/bash

set -eo pipefail

# User-level steps below write to $HOME and the desktop session, so they must not run as root
if [ "$(id -u)" -eq 0 ]; then
  echo "Run this script as your regular user, not with sudo or as root." >&2
  exit 1
fi

# Update and upgrade the system
sudo apt-get update && sudo apt-get upgrade -y

# PPA Git
sudo add-apt-repository -y ppa:git-core/ppa

# Install Nala, plus curl and unzip which later downloads and installers need
sudo apt-get install -y nala curl unzip

# Configure Spotify debian repository
curl -fsS https://download.spotify.com/debian/pubkey_5384CE82BA52C83A.asc | sudo gpg --dearmor --yes -o /etc/apt/trusted.gpg.d/spotify.gpg
echo "deb https://repository.spotify.com stable non-free" | sudo tee /etc/apt/sources.list.d/spotify.list

# Update system using Nala
sudo nala fetch
sudo nala upgrade -y

# Install essential packages
sudo nala install -y libreoffice zsh fastfetch vlc ghostty flameshot gh htop wget curl gnome-tweaks gnome-shell-extension-manager flatpak gnome-software-plugin-flatpak spotify-client

# Install Chrome, VS Code and 1Password from the official amd64 .deb packages; each adds its own apt repo for updates
echo "code code/add-microsoft-repo boolean true" | sudo debconf-set-selections
deb_dir="$(mktemp -d)"
chmod 755 "$deb_dir" # apt's _apt user must be able to read the files
curl -fL -o "$deb_dir/chrome.deb" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
curl -fL -o "$deb_dir/vscode.deb" "https://go.microsoft.com/fwlink/?LinkID=760868"
curl -fL -o "$deb_dir/1password.deb" https://downloads.1password.com/linux/debian/amd64/stable/1password-latest.deb
sudo apt-get install -y "$deb_dir"/*.deb
rm -r "$deb_dir"

# Install Bruno from its official apt repository, as it only publishes versioned .deb files
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL "https://keyserver.ubuntu.com/pks/lookup?op=get&search=0xE598552E09C999055FEFA7159FA6017ECABE0266" | sudo gpg --dearmor --yes -o /etc/apt/keyrings/bruno.gpg
sudo chmod 644 /etc/apt/keyrings/bruno.gpg
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/bruno.gpg] http://debian.usebruno.com/ bruno stable" | sudo tee /etc/apt/sources.list.d/bruno.list
sudo apt-get update
sudo apt-get install -y bruno

# Install TablePlus from its official apt repository
curl -fsSL https://deb.tableplus.com/apt.tableplus.com.gpg.key | sudo gpg --dearmor --yes -o /etc/apt/keyrings/tableplus.gpg
sudo chmod 644 /etc/apt/keyrings/tableplus.gpg
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/tableplus.gpg] https://deb.tableplus.com/debian tableplus main" | sudo tee /etc/apt/sources.list.d/tableplus.list
sudo apt-get update
sudo apt-get install -y tableplus

# Add Flathub repository
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# Install additional fonts
sudo cp -r fonts/* /usr/share/fonts/truetype/
sudo fc-cache -f -v

# Install McMojave and Bibata cursors
sudo cp -r cursors/* /usr/share/icons/

# Install ibus-bamboo
sudo add-apt-repository -y ppa:bamboo-engine/ibus-bamboo
sudo nala update
sudo nala install -y ibus ibus-bamboo --install-recommends
ibus restart
# Đặt ibus-bamboo làm bộ gõ mặc định
env DCONF_PROFILE=ibus dconf write /desktop/ibus/general/preload-engines "['BambooUs', 'Bamboo']" && gsettings set org.gnome.desktop.input-sources sources "[('xkb', 'us'), ('ibus', 'Bamboo')]"

# Install Oh My Zsh; unattended, otherwise it opens zsh and blocks the rest of the script
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
sudo chsh -s "$(command -v zsh)" "$USER"
# The installers below pick the rc file to edit from $SHELL, which is still bash until the next login
SHELL="$(command -v zsh)"
export SHELL

# Install fnm (Fast Node Manager)
curl -fsSL https://fnm.vercel.app/install | bash

# Install Bun
curl -fsSL https://bun.sh/install | bash

# Install Node.js and npm using fnm; its installer only edits the rc file, so load it here
export PATH="${XDG_DATA_HOME:-$HOME/.local/share}/fnm:$PATH"
eval "$(fnm env --shell bash)"
fnm install --lts
fnm default lts-latest
fnm use lts-latest

# Install Yarn, pnpm
npm install -g yarn pnpm

# Install uv
curl -LsSf https://astral.sh/uv/install.sh | sh

# Install Herdr app
curl -fsSL https://releases.herdr.dev/app/install.sh | sh

# Install Claude Code, Pi, Codex, OpenCode and Antigravity
curl -fsSL https://claude.ai/install.sh | bash
curl -fsSL https://chatgpt.com/codex/install.sh | sh
curl -fsSL https://pi.dev/install.sh | sh
curl -fsSL https://opencode.ai/v2/install | bash
curl -fsSL https://antigravity.google/cli/install.sh | bash

# Install Discord, Notion, Telegram, and OBS Studio via Flatpak
flatpak install -y flathub com.discordapp.Discord org.telegram.desktop com.obsproject.Studio
flatpak install -y --from https://app.linux-packages.notion.com/notion.flatpakref
