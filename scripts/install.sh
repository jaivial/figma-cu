#!/usr/bin/env bash
# Register the Figma plugin bridge in the cu-fork daemon.
# Needs: cu >= 1.14 (inject + grant), node, the figma-mcp-go fork plugin code.js,
# and a Figma file URL (FIGMA_FILE_URL) to keep open.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CUF="$HERE/../bin/cu-fork"
PORT="${FIGMA_MCP_PORT:-1996}"
: "${FIGMA_FILE_URL:?set FIGMA_FILE_URL, e.g. https://www.figma.com/design/KEY}"
: "${FIGMA_PLUGIN_JS:?set FIGMA_PLUGIN_JS to figma-mcp-go/plugin/code.js}"
"$CUF" start
"$CUF" grant add figma --origin https://www.figma.com --permission localNetworkAccess
"$HERE/figma-fork-wrapper.sh" "$PORT" "$FIGMA_PLUGIN_JS" > /tmp/figma-wrapper.js
"$CUF" inject add figma-fork --match 'https://www.figma.com/design/*' \
  --file /tmp/figma-wrapper.js --retry-ms 3000 --keep-open "$FIGMA_FILE_URL"
"$CUF" inject run figma-fork
"$CUF" inject list
