#!/bin/bash

set -eo pipefail

# Unknown arguments are rejected, otherwise a typo in --dry-run would start a real installation
dry_run=0
case "$#:${1:-}" in
  0:) ;;
  1:--dry-run) dry_run=1 ;;
  *)
    echo "Usage: bash Ubuntu.sh [--dry-run]" >&2
    exit 2
    ;;
esac

# User-level steps below write to $HOME and the desktop session, so they must not run as root
if [ "$dry_run" = 0 ] && [ "$(id -u)" -eq 0 ]; then
  echo "Run this script as your regular user, not with sudo or as root." >&2
  exit 1
fi

# Progress helpers. fd 3 is the original stdout, since steps run with their output sent to the log.

progress_init() {
  log_dir="${XDG_STATE_HOME:-$HOME/.local/state}/quick-setup-linux-distribution"
  mkdir -p "$log_dir"
  chmod 700 "$log_dir"
  LOG="$(mktemp "$log_dir/ubuntu-setup-$(date +%Y%m%d-%H%M%S)-XXXX.log")"
  exec 3>&1
  if [ -t 1 ]; then tty_mode=1; else tty_mode=0; fi
  step_no=0 current_title="" spin_pid="" keepalive_pid=""
  run_start=$EPOCHSECONDS
  trap on_exit EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  printf 'Full log: %s\n' "$LOG" >&3
}

fmt_duration() {
  local s=$1
  if [ "$s" -ge 60 ]; then
    printf '%dm %ds' $((s / 60)) $((s % 60))
  else
    printf '%ds' "$s"
  fi
}

status_line() {
  local clear=""
  if [ "$tty_mode" = 1 ]; then clear=$'\r\033[K'; fi
  printf '%s[%2d/%d] %s %-28s %8s\n' "$clear" "$step_no" "$step_total" "$1" "$2" "$(fmt_duration "$3")" >&3
}

spinner() {
  local frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏) i=0 s
  while kill -0 "$$" 2>/dev/null; do
    s=$((EPOCHSECONDS - step_start))
    printf '\r\033[K[%2d/%d] %s %s... %dm %ds' "$step_no" "$step_total" "${frames[i]}" "$current_title" $((s / 60)) $((s % 60)) >&3
    i=$(((i + 1) % ${#frames[@]}))
    sleep 0.1
  done
}

stop_spinner() {
  if [ -n "$spin_pid" ]; then
    kill "$spin_pid" 2>/dev/null || true
    wait "$spin_pid" 2>/dev/null || true
    spin_pid=""
  fi
}

# Must be called as a plain command: bash ignores set -e inside anything run from if, &&, || or !
run_step() {
  local fn=$1
  step_no=$((step_no + 1))
  current_title=$2 step_interactive=0 step_start=$EPOCHSECONDS
  if [ "$3" = interactive ]; then
    step_interactive=1
    printf '\n==> [%d/%d] %s (interactive, output not captured)\n' "$step_no" "$step_total" "$2" >>"$LOG"
    printf '[%2d/%d] ▸ %s (interactive)\n' "$step_no" "$step_total" "$2" >&3
    "$fn"
  else
    step_offset=$(stat -c %s "$LOG")
    printf '\n==> [%d/%d] %s\n' "$step_no" "$step_total" "$2" >>"$LOG"
    if [ "$tty_mode" = 1 ]; then
      spinner &
      spin_pid=$!
    else
      printf '[%2d/%d] %s...\n' "$step_no" "$step_total" "$2" >&3
    fi
    # No stdin: a prompt nobody can see must fail instead of waiting forever
    "$fn" >>"$LOG" 2>&1 </dev/null
    stop_spinner
  fi
  status_line "✓" "$2" $((EPOCHSECONDS - step_start))
  current_title=""
}

on_exit() {
  local rc=$?
  # When set -e fires inside a step, the step's redirections are still active here
  exec 1>&3 2>&3
  stop_spinner
  if [ -n "$keepalive_pid" ]; then kill "$keepalive_pid" 2>/dev/null || true; fi
  if [ -n "$current_title" ]; then
    status_line "✗" "$current_title" $((EPOCHSECONDS - step_start))
    if [ "$step_interactive" = 0 ]; then
      printf -- '--- last 20 lines of this step ---\n'
      tail -c +"$((step_offset + 1))" "$LOG" | tail -n 20
    fi
    printf 'Step failed (exit %d). Full log: %s\n' "$rc" "$LOG"
  elif [ "$rc" = 0 ]; then
    printf 'Done in %s. Full log: %s\n' "$(fmt_duration $((EPOCHSECONDS - run_start)))" "$LOG"
  fi
  exit "$rc"
}

# sudo forgets the password after a few minutes, and a later prompt would be hidden behind the spinner.
# The loop detaches from stdout so its sleep cannot keep a pipe open after the script exits.
sudo_keepalive_start() {
  (
    # Killing this subshell alone would orphan its sleep
    sleep_pid=""
    trap 'kill "$sleep_pid" 2>/dev/null; exit 0' TERM
    while kill -0 "$$" 2>/dev/null; do
      sudo -n -v || exit 0
      sleep 60 &
      sleep_pid=$!
      wait "$sleep_pid"
    done
  ) </dev/null >/dev/null 2>&1 3>&- &
  keepalive_pid=$!
}

print_dry_run() {
  local entry fn title mode note n=0
  printf 'Dry run: nothing will be installed or changed.\n'
  for entry in "${steps[@]}"; do
    IFS='|' read -r fn title mode <<<"$entry"
    n=$((n + 1))
    note=""
    if [ "$mode" = interactive ]; then note=" (interactive)"; fi
    printf '\n[%2d/%d] %s%s\n' "$n" "$step_total" "$title" "$note"
    if ! declare -F "$fn" >/dev/null; then
      printf 'No function named %s for this row of the steps table.\n' "$fn" >&2
      return 1
    fi
    # Printed from the source file, as declare -f would reformat the commands and drop comments
    sed -n "/^$fn() {\$/,/^}\$/{//!p}" "${BASH_SOURCE[0]}"
  done
}

# Steps run in this shell, in order, so SHELL, PATH and fnm's environment reach the later ones.

step_system_update() {
  sudo apt-get update && sudo apt-get upgrade -y
}

step_git_ppa() {
  sudo add-apt-repository -y ppa:git-core/ppa
}

step_base_tools() {
  # curl and unzip are needed by later downloads and installers
  sudo apt-get install -y nala curl unzip
}

step_spotify_repo() {
  curl -fsS https://download.spotify.com/debian/pubkey_5384CE82BA52C83A.asc | sudo gpg --dearmor --yes -o /etc/apt/trusted.gpg.d/spotify.gpg
  echo "deb https://repository.spotify.com stable non-free" | sudo tee /etc/apt/sources.list.d/spotify.list
}

step_github_cli_repo() {
  # Ubuntu's gh is frozen at 2.46.0, which fails `gh pr edit` on the removed Projects (classic) API
  sudo install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
  sudo chmod 644 /etc/apt/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list
}

step_nala_fetch() {
  sudo nala fetch
}

step_nala_upgrade() {
  sudo nala upgrade -y
}

step_essentials() {
  sudo nala install -y libreoffice zsh fastfetch vlc ghostty flameshot gh htop wget curl gnome-tweaks gnome-shell-extension-manager flatpak gnome-software-plugin-flatpak spotify-client
}

step_deb_apps() {
  # Official amd64 packages; each adds its own apt repo for updates
  echo "code code/add-microsoft-repo boolean true" | sudo debconf-set-selections
  deb_dir="$(mktemp -d)"
  chmod 755 "$deb_dir" # apt's _apt user must be able to read the files
  curl -fL -o "$deb_dir/chrome.deb" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
  curl -fL -o "$deb_dir/vscode.deb" "https://go.microsoft.com/fwlink/?LinkID=760868"
  curl -fL -o "$deb_dir/1password.deb" https://downloads.1password.com/linux/debian/amd64/stable/1password-latest.deb
  sudo apt-get install -y "$deb_dir"/*.deb
  rm -r "$deb_dir"
}

step_bruno() {
  # Official apt repository, as Bruno only publishes versioned .deb files
  sudo install -m 0755 -d /etc/apt/keyrings
  curl -fsSL "https://keyserver.ubuntu.com/pks/lookup?op=get&search=0xE598552E09C999055FEFA7159FA6017ECABE0266" | sudo gpg --dearmor --yes -o /etc/apt/keyrings/bruno.gpg
  sudo chmod 644 /etc/apt/keyrings/bruno.gpg
  echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/bruno.gpg] http://debian.usebruno.com/ bruno stable" | sudo tee /etc/apt/sources.list.d/bruno.list
  sudo apt-get update
  sudo apt-get install -y bruno
}

step_tableplus() {
  curl -fsSL https://deb.tableplus.com/apt.tableplus.com.gpg.key | sudo gpg --dearmor --yes -o /etc/apt/keyrings/tableplus.gpg
  sudo chmod 644 /etc/apt/keyrings/tableplus.gpg
  echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/tableplus.gpg] https://deb.tableplus.com/debian tableplus main" | sudo tee /etc/apt/sources.list.d/tableplus.list
  sudo apt-get update
  sudo apt-get install -y tableplus
}

step_flathub() {
  sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
}

step_fonts() {
  sudo cp -r fonts/* /usr/share/fonts/truetype/
  sudo fc-cache -f -v
}

step_cursors() {
  sudo cp -r cursors/* /usr/share/icons/
}

step_ibus_bamboo() {
  sudo add-apt-repository -y ppa:bamboo-engine/ibus-bamboo
  sudo nala update
  sudo nala install -y ibus ibus-bamboo --install-recommends
  ibus restart
  # Đặt ibus-bamboo làm bộ gõ mặc định
  env DCONF_PROFILE=ibus dconf write /desktop/ibus/general/preload-engines "['BambooUs', 'Bamboo']" && gsettings set org.gnome.desktop.input-sources sources "[('xkb', 'us'), ('ibus', 'Bamboo')]"
}

step_oh_my_zsh() {
  # Unattended, otherwise the installer opens zsh and blocks the rest of the script
  sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
  sudo chsh -s "$(command -v zsh)" "$USER"
  # The later installers pick the rc file to edit from $SHELL, which is still bash until the next login
  SHELL="$(command -v zsh)"
  export SHELL
}

step_fnm() {
  curl -fsSL https://fnm.vercel.app/install | bash
}

step_bun() {
  curl -fsSL https://bun.sh/install | bash
}

step_node() {
  # The fnm installer only edits the rc file, so load fnm here
  export PATH="${XDG_DATA_HOME:-$HOME/.local/share}/fnm:$PATH"
  eval "$(fnm env --shell bash)"
  fnm install --lts
  fnm default lts-latest
  fnm use lts-latest
}

step_yarn_pnpm() {
  npm install -g yarn pnpm
}

step_uv() {
  curl -LsSf https://astral.sh/uv/install.sh | sh
}

step_herdr() {
  curl -fsSL https://releases.herdr.dev/app/install.sh | sh
}

step_ai_tools() {
  curl -fsSL https://claude.ai/install.sh | bash
  curl -fsSL https://chatgpt.com/codex/install.sh | sh
  curl -fsSL https://pi.dev/install.sh | sh
  curl -fsSL https://opencode.ai/v2/install | bash
  curl -fsSL https://antigravity.google/cli/install.sh | bash
}

step_flatpak_apps() {
  flatpak install -y flathub com.discordapp.Discord org.telegram.desktop com.obsproject.Studio
  flatpak install -y --from https://app.linux-packages.notion.com/notion.flatpakref
}

steps=(
  "step_system_update|Update system packages"
  "step_git_ppa|Git PPA"
  "step_base_tools|Nala, curl, unzip"
  "step_spotify_repo|Spotify repository"
  "step_github_cli_repo|GitHub CLI repository"
  "step_nala_fetch|Choose apt mirror|interactive"
  "step_nala_upgrade|Upgrade with Nala"
  "step_essentials|Essential packages"
  "step_deb_apps|Chrome, VS Code, 1Password"
  "step_bruno|Bruno"
  "step_tableplus|TablePlus"
  "step_flathub|Flathub repository"
  "step_fonts|Fonts"
  "step_cursors|Cursor themes"
  "step_ibus_bamboo|ibus-bamboo"
  "step_oh_my_zsh|Oh My Zsh"
  "step_fnm|fnm"
  "step_bun|Bun"
  "step_node|Node.js LTS"
  "step_yarn_pnpm|Yarn, pnpm"
  "step_uv|uv"
  "step_herdr|Herdr"
  "step_ai_tools|AI CLIs"
  "step_flatpak_apps|Flatpak apps"
)
step_total=${#steps[@]}

if [ "$dry_run" = 1 ]; then
  print_dry_run
  exit 0
fi

progress_init
sudo -v
sudo_keepalive_start

for entry in "${steps[@]}"; do
  IFS='|' read -r step_fn step_title step_mode <<<"$entry"
  run_step "$step_fn" "$step_title" "$step_mode"
done
