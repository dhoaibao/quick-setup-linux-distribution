<!-- b-init-managed:start -->
# Agent Instructions

## Repository Purpose

This repository ships a single Bash script that provisions a fresh Ubuntu desktop (packages, apps, shell, developer and AI tools, Vietnamese input), plus the fonts, cursor themes, and wallpapers that go with it.

## Project Operating Guide

### Architecture and change map

- Install and configuration steps live in [`Ubuntu.sh`](Ubuntu.sh), one `step_*` function per section, run in order from the `steps` table by the progress helpers in the same file. Add or remove a section's function and its row in the table together. There are no helper scripts, and `--dry-run` is the only flag.
- Fonts go in `fonts/<family>/` and cursor themes in `cursors/<theme>/`; the script installs everything under both by glob.
- Wallpapers go in `wallpapers/<collection>/`. `Ubuntu.sh` does not install them.

### Required change flows

- `Ubuntu.sh` owns what gets installed. [`README.md`](README.md) lists the same tools, features, supported distributions, and layout by hand, so update it in the same change.
- Ubuntu is the only supported distribution; Fedora support was removed in `0a41309`.

### Constraints

- Do not run `Ubuntu.sh` without `--dry-run` to verify a change: it uses `sudo`, changes system packages, apt sources and the default shell, and runs remote installers that write into the user's home directory.
- The script copies `fonts/*` and `cursors/*` into `/usr/share` with `cp -r`, overwriting files of the same name.
- Asset paths are relative, so the script assumes it is started from the repository root.
- The script runs under `set -eo pipefail`: a failing command or pipeline skips all later sections. Never call `run_step` or a `step_*` function from `if`, `while`, `&&`, `||` or `!`, because bash ignores `set -e` there.
- Step output goes to a log file and steps get `/dev/null` as stdin, so a command that needs input only works in a step marked `interactive` in the table.

### Documentation

See [`docs/README.md`](docs/README.md) before creating or updating project docs.

## Verification

- `bash -n Ubuntu.sh` - syntax check.
- `bash Ubuntu.sh --dry-run` - lists the enabled steps and their commands without running them, and fails if a `steps` row names a missing function.

Gap: the repository configures no linter, formatter, tests, or CI. End-to-end behavior can only be checked by running the script on a disposable Ubuntu system.
<!-- b-init-managed:end -->
