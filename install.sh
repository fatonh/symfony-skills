#!/usr/bin/env bash
#
# Install fatonh/symfony-skills into a project's .claude/skills/ directory.
#
# Usage (from the root of your Symfony project):
#
#   # Install every skill:
#   curl -sSL https://raw.githubusercontent.com/fatonh/symfony-skills/main/install.sh | bash
#
#   # Install only specific skills (pass names as arguments):
#   curl -sSL https://raw.githubusercontent.com/fatonh/symfony-skills/main/install.sh | bash -s -- doctrine-orm dto-and-validation
#
#   # Or, if you have cloned the repo, run it locally:
#   ./install.sh                      # all skills
#   ./install.sh doctrine-orm rest-controller-conventions
#
# Environment overrides:
#   SYMFONY_SKILLS_REF   git ref to install from (default: main)
#   SYMFONY_SKILLS_DIR   target directory (default: .claude/skills)

set -euo pipefail

REPO="fatonh/symfony-skills"
REF="${SYMFONY_SKILLS_REF:-main}"
TARGET_DIR="${SYMFONY_SKILLS_DIR:-.claude/skills}"
TARBALL_URL="https://codeload.github.com/${REPO}/tar.gz/refs/heads/${REF}"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BOLD='\033[1m'; NC='\033[0m'
info()  { printf '%b\n' "${GREEN}==>${NC} $*"; }
warn()  { printf '%b\n' "${YELLOW}warning:${NC} $*" >&2; }
die()   { printf '%b\n' "${RED}error:${NC} $*" >&2; exit 1; }

# --- locate the skills source -------------------------------------------------
# If run from inside a checkout of this repo, use it directly; otherwise download.
SCRIPT_SOURCE="${BASH_SOURCE[0]:-}"
SKILLS_SRC=""
CLEANUP_TMP=""

if [ -n "$SCRIPT_SOURCE" ] && [ -f "$SCRIPT_SOURCE" ]; then
  SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_SOURCE")" && pwd)"
  if [ -d "$SCRIPT_DIR/skills" ]; then
    SKILLS_SRC="$SCRIPT_DIR/skills"
  fi
fi

if [ -z "$SKILLS_SRC" ]; then
  command -v curl >/dev/null 2>&1 || die "curl is required to download the skills."
  command -v tar  >/dev/null 2>&1 || die "tar is required to unpack the skills."
  TMP="$(mktemp -d)"
  CLEANUP_TMP="$TMP"
  trap '[ -n "$CLEANUP_TMP" ] && rm -rf "$CLEANUP_TMP"' EXIT
  info "Downloading ${REPO}@${REF} ..."
  curl -sSL "$TARBALL_URL" | tar -xz -C "$TMP" \
    || die "Failed to download or unpack ${TARBALL_URL}"
  # The tarball extracts to <repo>-<ref>/
  EXTRACTED="$(find "$TMP" -maxdepth 1 -type d -name 'symfony-skills-*' | head -n 1)"
  [ -n "$EXTRACTED" ] && [ -d "$EXTRACTED/skills" ] \
    || die "Could not find a 'skills/' directory in the downloaded archive."
  SKILLS_SRC="$EXTRACTED/skills"
fi

# --- sanity checks ------------------------------------------------------------
if [ ! -f "composer.json" ] && [ ! -d ".git" ]; then
  warn "No composer.json or .git here — are you in your project root?"
  warn "Skills will be installed into ${BOLD}$(pwd)/${TARGET_DIR}${NC}."
fi

# --- resolve which skills to install ------------------------------------------
AVAILABLE=()
for d in "$SKILLS_SRC"/*/; do
  [ -f "${d}SKILL.md" ] && AVAILABLE+=("$(basename "$d")")
done
[ "${#AVAILABLE[@]}" -gt 0 ] || die "No skills found in the source."

REQUESTED=("$@")
if [ "${#REQUESTED[@]}" -eq 0 ]; then
  REQUESTED=("${AVAILABLE[@]}")
  info "Installing all ${#AVAILABLE[@]} skills."
else
  info "Installing ${#REQUESTED[@]} requested skill(s)."
fi

# --- install ------------------------------------------------------------------
mkdir -p "$TARGET_DIR"
installed=0
for name in "${REQUESTED[@]}"; do
  src="$SKILLS_SRC/$name"
  if [ ! -f "$src/SKILL.md" ]; then
    warn "Unknown skill '${name}' — skipping. (Run with no arguments to list/install all.)"
    continue
  fi
  dest="$TARGET_DIR/$name"
  if [ -d "$dest" ]; then
    rm -rf "$dest"
    printf '%b\n' "  ${YELLOW}↻${NC} ${name} (updated)"
  else
    printf '%b\n' "  ${GREEN}+${NC} ${name}"
  fi
  cp -R "$src" "$dest"
  installed=$((installed + 1))
done

[ "$installed" -gt 0 ] || die "Nothing installed. Available skills:$(printf ' %s' "${AVAILABLE[@]}")"

info "Done — ${installed} skill(s) in ${BOLD}${TARGET_DIR}/${NC}"
printf '%b\n' "Open Claude Code and run ${BOLD}/skills${NC} to confirm they loaded."
