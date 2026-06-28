#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

case "$(uname -s)" in
    Darwin) EXT="dylib" ;;
    *)      EXT="so" ;;
esac

gcc -shared -fPIC -o "libadd.${EXT}" add.c
echo "Built libadd.${EXT} in ${SCRIPT_DIR}"
