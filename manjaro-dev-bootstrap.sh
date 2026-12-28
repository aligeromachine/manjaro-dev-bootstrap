#!/usr/bin/env bash
set -Eeuo pipefail

# ═════════════════════════════════════════════════════════════════════════════
#                          CONFIGURATION
# ═════════════════════════════════════════════════════════════════════════════

PACMAN_PKGS=(
  python git base-devel nodejs npm docker docker-compose jemalloc
)

CARGO_TOOLS=(
  uv just eza du-dust gitui bottom ripgrep fd-find bat hyperfine procs
)

UV_TOOLS=(
  ruff ty
)

CHECK_CMDS=(
  python uv just ruff ty
  git node npm docker
  rustc cargo eza dust gitui btm
  rg fd bat hyperfine procs gcc
)

# ═════════════════════════════════════════════════════════════════════════════
#                          STYLE & SYMBOLS
# ═════════════════════════════════════════════════════════════════════════════

if [[ -t 1 ]]; then
  BOLD=$'\033[1m'; DIM=$'\033[2m'
  RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[1;33m'
  BLUE=$'\033[0;34m'; MAGENTA=$'\033[0;35m'; CYAN=$'\033[0;36m'
  NC=$'\033[0m'
else
  BOLD=''; DIM=''; RED=''; GREEN=''; YELLOW=''; BLUE=''; MAGENTA=''; CYAN=''; WHITE=''; NC=''
fi

SYM_OK="✔"; SYM_ERR="✘"; SYM_WARN="⚠"; SYM_INFO="▸"; SYM_STEP="◆"; SYM_DONE="✦"
SYM_CLOCK="⏱"

# ═════════════════════════════════════════════════════════════════════════════
#                          HELPERS
# ═════════════════════════════════════════════════════════════════════════════

SCRIPT_START=$(date +%s)
STEP_IDX=0
STEP_TOTAL=10
STEP_START=0

trap 'rc=$?; echo -e "\n  ${RED}${SYM_ERR}  Error (exit $rc) at line ${LINENO}: ${BASH_COMMAND}${NC}" >&2' ERR

repeat_char() {
  local char=$1 n=$2 out
  printf -v out '%*s' "$n" ''
  out=${out// /$char}
  printf '%s' "$out"
}

bar() {
  local cur=$1 total=$2 width=${3:-10}
  local filled=$(( cur * width / total ))
  local empty=$(( width - filled ))
  printf '%s%s' "$(repeat_char '█' $filled)" "$(repeat_char '░' $empty)"
}

elapsed() {
  local d=$(( $(date +%s) - SCRIPT_START ))
  printf '%dm%02ds' $((d/60)) $((d%60))
}

step_time() {
  local d=$(( $(date +%s) - STEP_START ))
  printf '%ds' "$d"
}

step() {
  if (( STEP_IDX > 0 )); then
    echo -e "  ${DIM}${SYM_CLOCK}  ${BOLD}$(step_time)${NC}${DIM}  done${NC}"
    echo
  fi
  STEP_IDX=$((STEP_IDX + 1))
  STEP_START=$(date +%s)
  echo -e "${CYAN}${BOLD}▎ [${STEP_IDX}/${STEP_TOTAL}] ${1}${NC}"
  echo -e "${CYAN}${DIM}  $(repeat_char '─' 60)${NC}"
}

info() { echo -e "  ${BLUE}${SYM_INFO}${NC}  $*"; }
ok()   { echo -e "  ${GREEN}${SYM_OK}${NC}  $*"; }
warn() { echo -e "  ${YELLOW}${SYM_WARN}${NC}  $*"; }
err()  { echo -e "  ${RED}${SYM_ERR}${NC}  $*" >&2; }

run_quiet() {
  local log rc=0
  log=$(mktemp)
  "$@" >"$log" 2>&1 || rc=$?
  if (( rc != 0 )); then
    echo
    err "Command failed: ${DIM}$*${NC}"
    sed 's/^/    /' "$log" >&2
  fi
  rm -f "$log"
  return $rc
}

add_path_block() {
  local rc_file="$1" line="$2" marker="$3"
  [[ -f "$rc_file" ]] || touch "$rc_file"
  if ! grep -qxF "$line" "$rc_file"; then
    printf '\n# %s\n%s\n' "$marker" "$line" >> "$rc_file"
    ok "Added to ${DIM}${rc_file}${NC}: ${line}"
  fi
}

box_row() {
  local raw=$1
  local plain pad
  plain=$(printf '%s' "$raw" | sed -E $'s/\x1b\\[[0-9;]*m//g')
  pad=$(( 63 - ${#plain} ))
  if (( pad < 0 )); then pad=0; fi
  printf "    ${CYAN}${BOLD}│${NC}%s%s${CYAN}${BOLD}│${NC}\n" "$raw" "$(repeat_char ' ' $pad)"
}

banner() {
  local c="${CYAN}${BOLD}" n="${NC}"
  echo
  echo -e "${c}    ╭$(repeat_char '─' 63)╮${n}"
  box_row ""
  box_row "  ${MAGENTA}${BOLD}${SYM_STEP}  MANJARO  ·  DEV  BOOTSTRAP${n}"
  box_row ""
  box_row "  ${DIM}Python  ·  Rust  ·  Docker  ·  Node  ·  Sublime Text${n}"
  box_row ""
  echo -e "${c}    ╰$(repeat_char '─' 63)╯${n}"
  echo
  local host kernel
  host=$(hostname 2>/dev/null || echo "unknown")
  kernel=$(uname -r 2>/dev/null || echo "unknown")
  echo -e "  ${DIM}${host} · linux ${kernel} · $(date '+%Y-%m-%d %H:%M')${NC}"
  echo
}

# ═════════════════════════════════════════════════════════════════════════════
#                          MAIN
# ═════════════════════════════════════════════════════════════════════════════

banner

if [[ "$EUID" -eq 0 ]]; then
  err "Do not run this script as root. sudo will be invoked as needed."
  exit 1
fi

# --- 1. System update --------------------------------------------------------
step "System update"
info "Running ${DIM}pacman -Syu${NC}..."
if sudo pacman -Syu --noconfirm; then
  ok "System updated."
else
  warn "Direct update failed — refreshing keyrings..."
  sudo pacman -Sy --needed --noconfirm archlinux-keyring manjaro-keyring
  sudo pacman -Su --noconfirm
  ok "System updated after keyring refresh."
fi

# --- 2. Pacman packages ------------------------------------------------------
step "Official packages"
info "Installing: ${DIM}${PACMAN_PKGS[*]}${NC}"
sudo pacman -S --needed --noconfirm "${PACMAN_PKGS[@]}"
ok "All packages installed."

# --- 3. Docker ---------------------------------------------------------------
step "Docker setup"

if sudo systemctl enable --now docker.service; then
  ok "Docker service enabled & started."
else
  warn "Could not start Docker via systemd (systemd not running? container/WSL?)"
  warn "Start it manually later: sudo systemctl enable --now docker.service"
fi

if [[ " $(id -nG "$USER") " == *" docker "* ]]; then
  info "User ${BOLD}$USER${NC} already in docker group."
else
  sudo usermod -aG docker "$USER"
  ok "User ${BOLD}$USER${NC} added to docker group."
  warn "Log out & back in (or reboot) for it to take effect."
fi

# --- 4. Sublime Text ---------------------------------------------------------
step "Sublime Text"
SUBLIME_REPO_FILE="/etc/pacman.conf"
SUBLIME_KEY_ID="8A8F901A"

if ! sudo pacman-key --list-keys "$SUBLIME_KEY_ID" &>/dev/null; then
  info "Importing GPG key..."
  tmp=$(mktemp -d)
  curl -sS -o "$tmp/sublimehq-pub.gpg" https://download.sublimetext.com/sublimehq-pub.gpg
  sudo pacman-key --add "$tmp/sublimehq-pub.gpg" >/dev/null
  sudo pacman-key --lsign-key "$SUBLIME_KEY_ID" >/dev/null
  rm -rf "$tmp"
  ok "GPG key imported."
else
  info "GPG key already present."
fi

if ! grep -q '^\[sublime-text\]' "$SUBLIME_REPO_FILE"; then
  echo -e "\n[sublime-text]\nServer = https://download.sublimetext.com/arch/stable/x86_64" \
    | sudo tee -a "$SUBLIME_REPO_FILE" >/dev/null
  ok "Repository added."
else
  info "Repository already configured."
fi

info "Installing ${DIM}sublime-text${NC} (full system upgrade)..."
sudo pacman -Syu --noconfirm sublime-text
ok "Sublime Text installed."

# --- 5. Rust -----------------------------------------------------------------
step "Rust toolchain (rustup)"
if command -v rustup &>/dev/null && [[ -f "$HOME/.cargo/env" ]]; then
  info "rustup already installed."
else
  info "Installing rustup..."
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
    | sh -s -- -y --no-modify-path >/dev/null
  ok "rustup installed."
fi

# shellcheck disable=SC1091
[[ -f "$HOME/.cargo/env" ]] && source "$HOME/.cargo/env"
export PATH="$HOME/.cargo/bin:$PATH"

if ! command -v rustc &>/dev/null; then
  info "Setting default toolchain to stable..."
  rustup default stable >/dev/null
fi

info "Updating toolchain..."
rustup update >/dev/null
ok "Rust ready: ${DIM}$(rustc --version)${NC}"

# --- 6. Cargo tools ----------------------------------------------------------
step "Rust utilities (cargo)"

if ! grep -q "^cargo-update " <<<"$(cargo install --list 2>/dev/null || true)"; then
  info "Installing ${DIM}cargo-update${NC}..."
  run_quiet cargo install cargo-update
  ok "cargo-update installed."
fi

total=${#CARGO_TOOLS[@]}; idx=0
for crate in "${CARGO_TOOLS[@]}"; do
  idx=$((idx + 1))
  printf "  ${DIM}[%2d/%2d]${NC} %-14s ${DIM}%s${NC} " \
    "$idx" "$total" "$crate" "$(bar "$idx" "$total" 10)"
  if grep -q "^$crate " <<<"$(cargo install --list 2>/dev/null || true)"; then
    echo -n "${DIM}updating...${NC} "
    if run_quiet cargo install-update "$crate"; then
      echo -e "${GREEN}${SYM_OK}${NC}"
    else
      echo -e "${RED}${SYM_ERR}${NC}"
    fi
  else
    echo -n "${DIM}installing...${NC} "
    if run_quiet cargo install "$crate"; then
      echo -e "${GREEN}${SYM_OK}${NC}"
    else
      echo -e "${RED}${SYM_ERR}${NC}"
    fi
  fi
done
ok "All Rust utilities ready."

# --- 7. Python via uv --------------------------------------------------------
step "Python via uv"
info "Installing latest managed Python..."
run_quiet uv python install
run_quiet uv python upgrade
ok "Managed Python ready."

# --- 8. uv tools -------------------------------------------------------------
step "Python tools (uv tool)"
total=${#UV_TOOLS[@]}; idx=0
for tool in "${UV_TOOLS[@]}"; do
  idx=$((idx + 1))
  printf "  ${DIM}[%2d/%2d]${NC} %-14s ${DIM}%s${NC} " \
    "$idx" "$total" "$tool" "$(bar "$idx" "$total" 10)"
  if grep -q "^$tool " <<<"$(uv tool list 2>/dev/null || true)"; then
    echo -n "${DIM}upgrading...${NC} "
    if run_quiet uv tool upgrade "$tool"; then
      echo -e "${GREEN}${SYM_OK}${NC}"
    else
      echo -e "${RED}${SYM_ERR}${NC}"
    fi
  else
    echo -n "${DIM}installing...${NC} "
    if run_quiet uv tool install --force "$tool"; then
      echo -e "${GREEN}${SYM_OK}${NC}"
    else
      echo -e "${RED}${SYM_ERR}${NC}"
    fi
  fi
done
ok "Python tools ready."

# --- 9. PATH setup -----------------------------------------------------------
step "Shell PATH configuration"
case "${SHELL##*/}" in
  zsh)  RC_FILE="$HOME/.zshrc" ;;
  bash) RC_FILE="$HOME/.bashrc" ;;
  *)    RC_FILE="$HOME/.profile" ;;
esac
info "Config file: ${DIM}${RC_FILE}${NC}"

# shellcheck disable=SC2016
add_path_block "$RC_FILE" 'export PATH="$HOME/.cargo/bin:$PATH"' 'Rust/Cargo'
# shellcheck disable=SC2016
add_path_block "$RC_FILE" 'export PATH="$HOME/.local/bin:$PATH"' 'uv tools'

if [[ ":$PATH:" != *":$HOME/.cargo/bin:"* || ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
  warn "PATH changes take effect after reopening terminal."
fi

# --- 10. Summary -------------------------------------------------------------
step "Summary"

export PATH="$HOME/.local/bin:$PATH"

echo
echo -e "  ${GREEN}${BOLD}$(repeat_char '━' 64)${NC}"
echo -e "  ${GREEN}${BOLD}${SYM_DONE}  Bootstrap complete${NC}  ${DIM}·${NC}  elapsed ${BOLD}$(elapsed)${NC}"
echo -e "  ${GREEN}${BOLD}$(repeat_char '━' 64)${NC}"
echo
echo -e "  ${BOLD}Tool versions${NC}"
echo

missing=0
for cmd in "${CHECK_CMDS[@]}"; do
  if command -v "$cmd" &>/dev/null; then
    ver=$("$cmd" --version 2>&1 | head -n1)
    printf "  ${GREEN}${SYM_OK}${NC}  %-12s ${DIM}%s${NC}\n" "$cmd" "${ver:0:55}"
  else
    missing=$((missing + 1))
    printf "  ${RED}${SYM_ERR}${NC}  %-12s ${DIM}not in PATH (relogin required?)${NC}\n" "$cmd"
  fi
done

echo
if (( missing == 0 )); then
  echo -e "  ${GREEN}${BOLD}${SYM_OK}  All ${#CHECK_CMDS[@]} tools ready${NC}"
else
  echo -e "  ${YELLOW}${BOLD}${SYM_WARN}  ${missing} of ${#CHECK_CMDS[@]} tools missing${NC}"
fi
echo
echo -e "  ${DIM}Tip: open a new terminal to pick up updated PATH entries.${NC}"
echo

