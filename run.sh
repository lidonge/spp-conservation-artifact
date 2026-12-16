#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core-q.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
if [[ -z ${TLA_JAR:-} ]]; then
    export TLA_JAR="$tmp/tla2tools.jar"
    curl -fsSL --retry 2 https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar -o "$TLA_JAR"
fi
TMPDIR="$tmp" python3 run.py "$@"
