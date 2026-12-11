#!/usr/bin/env bash
# Start the Figma browser as a slimium session and keep the plugin bridge alive in it.
# Idempotent: a running session is left alone and only (re)registers the grant and the inject.
#
#   FIGMA_ENGINE      chrome-headless-shell binary (required; slimium's own engine breaks figma.com's bridge)
#   FIGMA_PROFILE     user-data-dir logged in to figma.com   (default ~/.cache/figma-fork/profile)
#   FIGMA_PLUGIN_JS   figma-mcp-go fork plugin/code.js       (required)
#   FIGMA_FILE_URL    file to keep open                      (required, https://www.figma.com/design/KEY)
#   FIGMA_SESSION     slimium session                        (default figma-fork)
#   FIGMA_CDP_PORT    DevTools port                          (default 9395)
#   FIGMA_MCP_PORT    figma-mcp-go leader port               (default 1996)
#
# The session's keeper holds the localNetworkAccess grant (a CDP grant lives only as long as the
# connection that issued it) and re-runs the bridge in every figma.com/design tab until it answers
# "started"/"already running", opening FIGMA_FILE_URL when no file tab is open.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
FS="$HERE/../bin/figma-slim"
: "${FIGMA_ENGINE:?set FIGMA_ENGINE to a chrome-headless-shell binary}"
: "${FIGMA_PLUGIN_JS:?set FIGMA_PLUGIN_JS to figma-mcp-go/plugin/code.js}"
: "${FIGMA_FILE_URL:?set FIGMA_FILE_URL, e.g. https://www.figma.com/design/KEY}"
PROFILE="${FIGMA_PROFILE:-$HOME/.cache/figma-fork/profile}"
CDP="${FIGMA_CDP_PORT:-9395}"
PORT="${FIGMA_MCP_PORT:-1996}"
# figma.com's CDN rejects a UA that does not look like a stable desktop Chrome
UA='Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36'
if ! "$FS" status >/dev/null 2>&1; then
  # --no-gov: the governor must never park or collect the file tab (the plugin socket lives in it)
  "$FS" start --engine "$FIGMA_ENGINE" --user-data-dir "$PROFILE" --port "$CDP" --no-gov -- \
    "--user-agent=$UA" --password-store=basic --use-mock-keychain \
    --use-angle=swiftshader --enable-unsafe-swiftshader --ignore-gpu-blocklist --window-size=1600,1000
fi
"$FS" grant add figma --origin https://www.figma.com --permission localNetworkAccess,localNetwork,loopbackNetwork
WRAP="$(mktemp)"; trap 'rm -f "$WRAP"' EXIT
"$HERE/figma-fork-wrapper.sh" "$PORT" "$FIGMA_PLUGIN_JS" > "$WRAP"
"$FS" inject add figma-fork --match 'https://www.figma.com/design/*' --file "$WRAP" \
  --retry-ms 3000 --keep-open "$FIGMA_FILE_URL"
"$FS" inject list
