#!/bin/bash
set -euo pipefail

ROOT="$HOME/Reloc-Research"
mkdir -p "$ROOT"/{firmware,extracted,sysdiagnose,results,tools}
REPORT="$ROOT/environment.txt"

{
  echo "Reloc iOS location research environment"
  echo "Collected: $(date -Iseconds)"
  echo
  echo "=== Mac ==="
  uname -a
  sw_vers
  echo
  echo "=== Xcode ==="
  xcodebuild -version 2>&1 || true
  echo
  echo "=== Tool availability ==="
  for tool in brew ipsw gh rg jq shasum; do
    if command -v "$tool" >/dev/null 2>&1; then
      printf '%s: %s\n' "$tool" "$(command -v "$tool")"
    else
      printf '%s: NOT INSTALLED\n' "$tool"
    fi
  done
  echo
  echo "=== Git worktree ==="
  if [ -d "$HOME/Reloc/.git" ]; then
    git -C "$HOME/Reloc" status --short --branch
    git -C "$HOME/Reloc" log -1 --format='%H%n%s'
  else
    echo "No ~/Reloc checkout found"
  fi
} > "$REPORT"

if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew is not installed. Environment report created: $REPORT"
  echo "Install Homebrew manually from https://brew.sh, then rerun this script."
  exit 0
fi

if ! command -v ipsw >/dev/null 2>&1; then
  echo "Installing ipsw research CLI via Homebrew..."
  brew install blacktop/tap/ipsw
fi

{
  echo
  echo "=== ipsw ==="
  ipsw version 2>&1 || ipsw --version 2>&1 || true
  echo
  echo "=== ipsw download help ==="
  ipsw download ipsw --help 2>&1 | head -100 || true
  echo
  echo "=== ipsw dyld help ==="
  ipsw dyld --help 2>&1 | head -100 || true
} >> "$REPORT"

echo "Research workspace ready: $ROOT"
echo "Environment report: $REPORT"
echo "No firmware was downloaded and no device settings were changed."
