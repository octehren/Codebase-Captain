#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER_HOME="${FLUTTER_HOME:-$HOME/development/flutter}"

find_flutter() {
  if command -v flutter >/dev/null 2>&1; then
    command -v flutter
    return
  fi

  if [[ -x "$FLUTTER_HOME/bin/flutter" ]]; then
    printf '%s\n' "$FLUTTER_HOME/bin/flutter"
  fi
}

install_flutter() {
  if [[ -e "$FLUTTER_HOME" ]]; then
    printf 'Flutter was not found, and FLUTTER_HOME already exists without bin/flutter: %s\n' "$FLUTTER_HOME" >&2
    exit 1
  fi

  if ! command -v git >/dev/null 2>&1; then
    printf 'git is required to install Flutter. Install git, then rerun this script.\n' >&2
    exit 1
  fi

  printf 'Flutter was not found. Installing Flutter stable into %s...\n' "$FLUTTER_HOME"
  mkdir -p "$(dirname "$FLUTTER_HOME")"
  git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "$FLUTTER_HOME"
}

flutter_bin="$(find_flutter || true)"
if [[ -z "$flutter_bin" ]]; then
  install_flutter
  flutter_bin="$FLUTTER_HOME/bin/flutter"
fi

export PATH="$(dirname "$flutter_bin"):$PATH"

device="${FLUTTER_DEVICE:-linux}"
if [[ "$device" == "linux" || "$device" == "macos" || "$device" == "windows" ]]; then
  "$flutter_bin" config "--enable-$device-desktop" >/dev/null
fi

cd "$PROJECT_ROOT"
"$flutter_bin" --version
"$flutter_bin" pub get
exec "$flutter_bin" run -d "$device" "$@"
