#!/bin/bash
set -euo pipefail
# Set up the development environment — install rbenv, Ruby, and bundle dependencies,
# then run validate.sh (symlinks, templates, config checks). Pass --no-validate to skip that; CI never validates.

# Resolve symlinks to find the real script directory
_s="${BASH_SOURCE[0]}"
while [[ -L "$_s" ]]; do _d="$(cd "$(dirname "$_s")" && pwd)"; _s="$(readlink "$_s")"; [[ "$_s" != /* ]] && _s="$_d/$_s"; done
SHARED_SCRIPTS_DIR="$(cd "$(dirname "$_s")" && pwd)"
source "$SHARED_SCRIPTS_DIR/lib/_shared.sh"

RUN_VALIDATE=1
for arg in "$@"; do
    case "$arg" in
        --no-validate) RUN_VALIDATE=0 ;;
        -h|--help) echo "Usage: setup.sh [--no-validate]"; echo "  Installs rbenv/Ruby/bundler deps, then runs validate.sh. --no-validate skips the validate step."; exit 0 ;;
        *) echo "Unknown option: $arg"; exit 1 ;;
    esac
done

if [[ ! -f "nanoc.yaml" ]]; then
    echo "Error: must be run from the project root (nanoc.yaml not found)"
    exit 1
fi

initiate
echo -e "${PASS} Setup complete"

if [[ "$RUN_VALIDATE" -eq 1 && -z "${CI:-}" ]]; then
    echo ""
    echo "Running validate.sh..."
    if ! bash "$SHARED_SCRIPTS_DIR/validate.sh"; then
        echo -e "${FAIL} Setup finished, but validate.sh reported problems (see above). Fix them and re-run validate.sh."
        exit 1
    fi
fi
