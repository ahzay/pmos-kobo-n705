#!/usr/bin/env bash
# Wrapper: run pmbootstrap with all state inside the repo (.tools/ + .work/).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "$HERE/.tools/pmbootstrap/pmbootstrap.py" \
  --config "$HERE/.tools/pmbootstrap.cfg" \
  --work "$HERE/.work" \
  "$@"
