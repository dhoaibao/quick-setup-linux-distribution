# Quick Setup Linux Distribution

Automated setup script to quickly configure Ubuntu systems with essential packages, development tools, themes, and customizations.

## 📋 Overview

This project provides a shell script that automates the initial setup of an Ubuntu system. Instead of manually installing and configuring each tool, simply run the script.

**Supported Distributions:**

- Ubuntu 26.10 (`ghostty` and `fastfetch` come from apt; older releases are not verified)

## ⚡ Quick Start

### 1. Clone the Repository

```bash
git clone https://github.com/dhoaibao/quick-setup-linux-distribution.git
cd quick-setup-linux-distribution/
```

### 2. Make the Script Executable

```bash
chmod +x ./Ubuntu.sh
```

### 3. Run the Setup Script

To see the steps and the commands they would run, without installing or changing anything:

```bash
bash Ubuntu.sh --dry-run
```

To install:

```bash
bash Ubuntu.sh
```

## 📦 What Gets Installed

### System & Development Tools

- **Git** (latest version via PPA)
- **fnm** (Fast Node Manager) with **Node.js** LTS
- **Yarn** & **pnpm**
- **Bun** (JavaScript runtime)
- **uv** (Python package manager)
- **zsh** (default shell)
- **curl**, **wget** & **unzip**
- **gh** (GitHub CLI, latest version via the official apt repository)
- **htop** (process viewer)
- **fastfetch** (system info display)

### AI & Agent Tools

- **Claude Code**
- **Codex**
- **Pi**
- **OpenCode**
- **Antigravity**
- **Herdr**

### Package Managers

- **nala** (modern apt frontend for Ubuntu)
- **Flatpak** with the Flathub remote

### Desktop Customization

- **Oh My Zsh** (shell framework)
- **McMojave & Bibata Cursors**
- **Additional Fonts** (included in `/fonts` directory)
- **GNOME Tweaks** (system customization)
- **GNOME Shell Extension Manager**
- **ibus-bamboo** (Vietnamese input method)

### Applications

- **Ghostty** (terminal)
- **LibreOffice** (office suite)
- **VLC** (media player)
- **Flameshot** (screenshots)
- **Spotify** (via its apt repository)
- **Google Chrome**, **VS Code**, **1Password** (official `.deb` packages, amd64 only)
- **Bruno** (API client, via its official apt repository, amd64 only)
- **TablePlus** (database client, via its official apt repository, amd64 only)
- **Discord**, **Telegram**, **Notion**, **OBS Studio** (via Flatpak)

## 📂 Project Structure

```
quick-setup-linux-distribution/
├── Ubuntu.sh              # Ubuntu setup script
├── README.md              # This file
├── fonts/                 # Font files to install
├── cursors/               # Cursor theme files
├── wallpapers/            # Wallpaper images
└── .gitignore             # Git ignore file
```

## ⚙️ Key Features

- Updates system with latest packages
- Adds PPA for latest Git version
- Uses Nala for improved package management
- Installs ibus-bamboo for Vietnamese input
- Installs Oh My Zsh and sets zsh as the default shell
- Copies fonts and cursors to system directories
- Sets up Node.js LTS with fnm
- Error handling with `set -eo pipefail`
- Shows one progress line per step and writes full output to a log file in `~/.local/state/quick-setup-linux-distribution/`
- On failure, shows the last 20 lines of the failing step and the log path

## 🚀 Usage Notes

- **Run as your regular user, not with sudo**: The script calls `sudo` itself for system-level installations and refuses to run as root, so user-level tools install into your home directory
- **One-time run**: The script is designed to run once per system setup
- **Customizable**: Edit the script before running to include/exclude tools you don't need
- **Interactive setup**: You enter your sudo password once at the start and pick an apt mirror in `nala fetch`. Other steps are meant to run without input; a step that unexpectedly asks for some fails or appears stuck
- **If a step looks stuck**: Follow its output with `tail -f` on the log file printed at the start
- **Log out after the run**: zsh becomes the default shell at the next login

## 🔧 Customization

To customize which packages are installed:

1. Open `Ubuntu.sh` in your editor
2. To skip a step, comment out (`#`) its row in the `steps` table near the bottom of the file
3. To skip only part of a step, comment out lines inside its `step_*` function, but keep at least one command in it (bash rejects an empty function)
4. Save and run the modified script

## 📝 Prerequisites

- Fresh Linux installation or existing system
- sudo access
- Internet connection
- About 30+ minutes for full installation

## ⚠️ Disclaimer

This script makes system-level changes. Review the contents before running, especially if modifying for production use. Test on a non-critical system first if you're unfamiliar with the commands.
