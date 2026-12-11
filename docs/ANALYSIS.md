# Analysis of cu and slimium

Read from the local checkouts of `jaivial/cu` (1.15.0) and `jaivial/slimium` (0.3.2) on 2026-12-05.

## cu (https://github.com/jaivial/cu, landing https://jaivial.github.io/cu/)

- Rust (edition 2024), about 34.7k lines in `src/`, 125 commits, `Cargo.toml` version 1.15.0.
- One loopback daemon keeps one Chromium open. Each test or agent gets a leased tab or an isolated
  context (own cookie jar); the daemon closes tabs when the lease expires.
- CLI and MCP (`cu mcp`) expose: snapshots with element refs, click/type/act, wait, eval, screenshots
  (annotated, per ref), console and network capture, dialogs, viewport and device emulation, downloads,
  session save/load, a credential vault with OTP capture, SEO/SERP audits, and a stealth layer
  (detect-and-hand-over for captchas, no HeadlessChrome UA).
- Added in 1.14/1.15 and used here: `cu inject` (a script the daemon keeps in every tab matching a glob)
  and `cu grant` (a CDP permission kept for an origin). Stale tabs are collected (`CU_TAB_TTL`,
  `CU_TAB_MAX`, `CU_TAB_FREEZE`).
- `CU_BROWSER` picks the browser binary; `CU_DAEMON_DIR`, `CU_PORT`, `CU_CDP_PORT` isolate a second daemon.
  That is all figma-cu needs.

## slimium (https://github.com/jaivial/slimium, landing https://jaivial.github.io/slimium/)

- C11, libc only, a single binary under 300 KB, 71 commits. Chromium 156 engine under a low-memory
  process model plus a memory governor.
- Reported in its README: 13 tabs through cu use 225 MB where plain Chromium uses 532 MB
  (median, steady footprint). Screenshots match stock Chromium.
- Every CDP method (674 in Chromium 156) is callable from the CLI; `slimium mcp` offers 24 tools over one
  CDP connection; named persistent profiles.
- `CU_BROWSER=slimium-chrome` makes it cu's browser (`cu-slim`).
- Trade-off: a single renderer process (no site isolation). For agent work, not daily browsing.

## 2026-12-11: slimium only

slimium 0.3.2 after jaivial/slimium#5 and #8 carries cu's whole agent surface (MCP tools, `inject`,
`grant`, vault, ask, otp, serp), and its per-session keeper now does what the cu daemon did here: it
holds the DevTools connection that keeps the `localNetworkAccess` grant alive, re-runs the bridge until
it settles (`--retry-ms`) and reopens the file (`--keep-open`). So the Figma browser is a slimium
session started with the Chromium 147 engine (`slimium start --engine … -- --user-agent=…`), and
`figma-cu` is `slimium --session figma-fork mcp`. Verified on figma.com: the bridge connected in ~6 s and
the `figma-fork` MCP listed the file and ran `execute_code` in it.

The sections below describe the earlier cu-based design.

## Why figma-cu was a separate daemon

figma.com's desktop-bridge bootstrap does not start on slimium's Chrome 156 engine, so Figma needs a
different browser binary. A second cu daemon (`cu-fork`) with its own data dir and ports lets the Figma
browser use that engine and the Figma-logged-in profile while the main cu keeps running on slimium.
