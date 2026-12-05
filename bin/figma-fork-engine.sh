#!/usr/bin/env bash
# Browser launcher cu uses for the Figma browser. It forces the profile that is
# logged in to Figma and a User-Agent figma.com accepts (cu's default Chrome/156
# spoof is blocked by CloudFront), and passes through every other arg cu chose
# (CDP port, headless, ...).
#
# Engine note: slimium's bundled engine (Chrome 156) breaks figma.com's
# desktop-bridge bootstrap (window.figma is never set on the page), so this
# runs a Chromium 147 build (headless shell). Only the binary is used; the
# browser is driven by cu, never by Playwright.
#
#   FIGMA_ENGINE   path to chrome-headless-shell (required)
#   FIGMA_PROFILE  user-data-dir logged in to figma.com (default ~/.cache/figma-fork/profile)
set -euo pipefail
: "${FIGMA_ENGINE:?set FIGMA_ENGINE to a chrome-headless-shell binary}"
PROFILE="${FIGMA_PROFILE:-$HOME/.cache/figma-fork/profile}"
args=()
for a in "$@"; do
  case "$a" in
    --user-data-dir=*) ;;   # replaced below
    --user-agent=*) ;;      # replaced below
    --password-store=*) ;;  # must match the profile's cookie-crypt backend
    *) args+=("$a") ;;
  esac
done
exec "$FIGMA_ENGINE" \
  --user-data-dir="$PROFILE" \
  '--user-agent=Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36' \
  --headless=new --no-first-run --no-default-browser-check --disable-dev-shm-usage --disable-gpu \
  --disable-sync --disable-extensions --mute-audio --use-angle=swiftshader --enable-unsafe-swiftshader \
  --ignore-gpu-blocklist --window-size=1600,1000 \
  --password-store=basic --use-mock-keychain \
  --remote-debugging-address=127.0.0.1 "${args[@]}"
# chrome-headless-shell binds DevTools to ::1 by default; cu talks IPv4.
