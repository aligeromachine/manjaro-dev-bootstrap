# manjaro-dev-bootstrap
Awesome manjaro install

# Manjaro Dev Bootstrap

> Opinionated one-shot bootstrap for a fresh Manjaro Linux install: Python (via uv), Rust, Docker, Node.js, Sublime Text and a curated set of CLI tools.

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![shellcheck](https://github.com/USER/manjaro-dev-bootstrap/actions/workflows/shellcheck.yml/badge.svg)](https://github.com/USER/manjaro-dev-bootstrap/actions/workflows/shellcheck.yml)

---

## What it does

Runs **10 idempotent steps**. Re-running is safe — already-installed packages and tools are skipped or updated.

| # | Step | Details |
|---|------|---------|
| 1 | System update | `pacman -Syu`, with keyring-refresh fallback |
| 2 | Official packages | `python git base-devel nodejs npm docker docker-compose jemalloc` |
| 3 | Docker | enable `docker.service`, add `$USER` to `docker` group |
| 4 | Sublime Text | import GPG key, add `[sublime-text]` repo, install via `pacman -Syu` |
| 5 | Rust | `rustup` + `stable` toolchain |
| 6 | Cargo tools | `cargo-update uv just eza du-dust gitui bottom ripgrep fd-find bat hyperfine procs` |
| 7 | Managed Python | latest via `uv python install` |
| 8 | uv tools | `ruff`, `ty` |
| 9 | PATH | adds `~/.cargo/bin` and `~/.local/bin` to your shell rc |
| 10 | Summary | prints versions of every installed tool |

## Requirements

- **Manjaro Linux** (other Arch derivatives may work, but are untested)
- **Non-root** user with `sudo` access
- Network access

## Quick start

```bash
git clone https://github.com/USER/manjaro-dev-bootstrap.git
cd manjaro-dev-bootstrap
chmod +x manjaro-dev-bootstrap.sh
./manjaro-dev-bootstrap.sh
