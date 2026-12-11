# figma-cu

> **Superseded by [figma-slimium](https://github.com/jaivial/figma-slimium)** — one MCP server with the
> figma-mcp-go tools, the browser tools and design→code tools, without the plugin bridge, the WebSocket
> leader or the Go binary. This repository is kept for reference.

`figma-cu` lets an AI agent drive Figma through [slimium](https://github.com/jaivial/slimium), the
low-memory browser for agents. The Figma browser is a slimium session (`figma-fork`) logged in to
figma.com; `bin/figma-slim mcp` is its MCP server (the generic browser tools), and next to it runs the
`figma-fork` MCP ([figma-mcp-go fork](https://github.com/jaivial/figma-mcp-go)), which edits the open
Figma file through a plugin bridge. No cu daemon and no Playwright.

```
agent ── MCP stdio ──▶ figma-cu  (figma-slim mcp)  ──CDP :9395──▶ Figma browser (slimium session figma-fork)
                                                                   │ keeper: grant + injected bridge
agent ── MCP stdio ──▶ figma-fork (figma-mcp-go-fork) ──HTTP──▶ leader :1996 ──WS──▶ plugin in the page
```

- **figma-cu** gives the browser tools (`navigate`, `snapshot`, `click`, `eval`, `screenshot`, `tabs`,
  ...) over the Figma browser: open files, take screenshots, check the UI.
- **figma-fork** gives the Figma tools (`execute_code`, `get_screenshot`, ...).
- The session's keeper holds one DevTools connection for the browser's life. It keeps the
  `localNetworkAccess` grant (a CDP grant dies with the connection that issued it), runs the plugin
  bridge in every `figma.com/design/*` tab until it answers `started`/`already running`, and opens the
  file again when no file tab is left (`slimium inject --retry-ms --keep-open`).

The name stays `figma-cu` so existing agent configs and skills (`mcp__figma_cu`) keep working; it was
`cu mcp` over a second cu daemon (`cu-fork`) until slimium could hold injects and grants itself.

## Requirements

- `slimium` with `inject --retry-ms/--keep-open` in its keeper (jaivial/slimium#8 or newer)
- A `chrome-headless-shell` binary (Chromium 147 works). slimium's own engine (Chrome 156) stops
  figma.com's bridge from starting (`window.figma` is never set), so the Figma browser uses this one.
- A browser profile already logged in to figma.com
- `figma-mcp-go-fork` and its plugin `code.js`: <https://github.com/jaivial/figma-mcp-go>; `node` to
  build the bridge script

## Setup

```sh
export FIGMA_ENGINE=/path/to/chrome-headless-shell
export FIGMA_PROFILE=$HOME/.cache/figma-fork/profile   # logged in to figma.com
export FIGMA_PLUGIN_JS=/path/to/figma-mcp-go/plugin/code.js
export FIGMA_FILE_URL=https://www.figma.com/design/KEY
FIGMA_MCP_PORT=1996 figma-mcp-go-fork leader &        # or its systemd unit
scripts/start.sh
```

Or install [`config/figma-slimium.service.example`](config/figma-slimium.service.example) as a user unit.
Then add the MCP entries from [`config/mcp.json.example`](config/mcp.json.example) to your agent
(pi, Claude Code, Codex, Cursor, opencode), with the real path to `bin/figma-slim`.
Defaults: session `figma-fork` (`FIGMA_SESSION`), CDP `:9395` (`FIGMA_CDP_PORT`), leader `:1996`
(`FIGMA_MCP_PORT`).

## Files

| path | what it is |
| --- | --- |
| `bin/figma-slim` | `slimium --session figma-fork …` (no per-agent tabs: one shared tab per file) |
| `scripts/start.sh` | starts the browser (engine, profile, a UA figma.com accepts), adds the grant, registers the bridge inject; idempotent |
| `scripts/figma-fork-wrapper.sh` | prints the JS that runs the plugin's `code.js` in the Figma page with a WebSocket `figma.ui` shim |
| `config/mcp.json.example` | MCP client config for `figma-cu` and `figma-fork` |
| `config/figma-slimium.service.example` | systemd user unit for the browser |
| `docs/ANALYSIS.md` | how the stack moved from cu to slimium |

## Notes

- The browser runs with `--no-gov`: the memory governor must never park or collect the file tab, whose
  page holds the plugin socket. slimium also pins `figma.com/design` from hibernation by default.
- Parallel agents on one Figma file share one tab and one plugin thread: calls queue. Keep each
  `execute_code` call short.
- Profiles hold your Figma session. Never commit them. `.gitignore` excludes the usual key files.
