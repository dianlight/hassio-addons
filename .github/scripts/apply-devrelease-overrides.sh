#!/usr/bin/env bash
# Reapply devrelease-only config options after a master rebase.
# Usage: apply-devrelease-overrides.sh <addon-dir>
set -euo pipefail

ADDON="${1:-}"
if [ -z "$ADDON" ]; then
    echo "Usage: $0 <addon-dir>" >&2
    exit 1
fi

OVERRIDE_FILE="${ADDON}/.devrelease-overrides.yaml"
CONFIG_FILE="${ADDON}/config.yaml"

if [ ! -f "$OVERRIDE_FILE" ]; then
    echo "No devrelease overrides for '${ADDON}'."
    exit 0
fi
if [ ! -f "$CONFIG_FILE" ]; then
    echo "Error: configuration file '${CONFIG_FILE}' not found." >&2
    exit 1
fi
for TOOL in yq jq; do
    if ! command -v "$TOOL" >/dev/null 2>&1; then
        echo "Error: ${TOOL} is required to apply devrelease overrides." >&2
        exit 1
    fi
done

while IFS=$'\t' read -r PATH_EXPR VALUE; do
    [ -z "$PATH_EXPR" ] && continue
    EXPR=".${PATH_EXPR#.}"
    yq -i "${EXPR} = \"${VALUE}\"" "$CONFIG_FILE"
done < <(yq -o=json "$OVERRIDE_FILE" | jq -r '.overrides[] | [.path, .value] | @tsv')

if git diff --quiet -- "$CONFIG_FILE"; then
    echo "Devrelease overrides already present in '${CONFIG_FILE}'."
    exit 0
fi

git add "$CONFIG_FILE"
git commit -m "chore(devrelease): keep dev-only config options"
echo "Reapplied devrelease overrides to '${CONFIG_FILE}'."
