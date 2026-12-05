# figma-cu

`figma-cu` is an MCP server that lets an AI agent drive Figma through
[cu](https://github.com/jaivial/cu), the persistent browser tool for agents.
It is `cu mcp` pointed at a second, isolated cu daemon (`cu-fork`) whose
browser is logged in to figma.com. Next to it runs the `figma-fork` MCP
([figma-mcp-go fork](https://github.com/jaivial/figma-mcp-go)), which edits
the open Figma file through a plugin bridge. No Playwright anywhere.

```
agent ── MCP stdio ──▶ figma-cu  (cu-fork mcp)  ──▶ cu-fork daemon :8795 ──CDP :9395──▶ Figma browser
                                                                                         │ injected bridge
agent ── MCP stdio ──▶ figma-fork (figma-mcp-go-fork) ──HTTP──▶ leader :1996 ──WS──▶ plugin in the page
```

- **figma-cu** gives the generic browser tools (`navigate`, `snapshot`, `click`,
  `eval`, `screenshot`, `tabs`, `inject`, `grant`, ...) over the Figma browser:
  open files, take screenshots, check the UI.
- **figma-fork** gives the Figma tools (`execute_code`, `get_screenshot`, ...).
- cu's `inject` keeps the plugin bridge alive in every `figma.com/design/*` tab
  and `grant` keeps the `localNetworkAccess` permission, so the page can reach
  `ws://localhost:1996`.

## Requirements

- `cu` 1.14 or newer (`inject`, `grant`): <https://github.com/jaivial/cu>
- A `chrome-headless-shell` binary (Chromium 147 worked; see below for why not slimium's engine)
- A browser profile already logged in to figma.com
- `figma-mcp-go-fork` and its plugin `code.js`: <https://github.com/jaivial/figma-mcp-go>
- Optional: [slimium](https://github.com/jaivial/slimium) for the rest of your cu work

## Setup

```sh
export FIGMA_ENGINE=/path/to/chrome-headless-shell
export FIGMA_PROFILE=$HOME/.cache/figma-fork/profile   # logged in to figma.com
export FIGMA_PLUGIN_JS=/path/to/figma-mcp-go/plugin/code.js
export FIGMA_FILE_URL=https://www.figma.com/design/KEY
scripts/install.sh
```

Then add the MCP entries from [`config/mcp.json.example`](config/mcp.json.example)
to your agent (pi, Claude Code, Codex, Cursor), with the real path to `bin/cu-fork`.
Defaults: daemon HTTP `:8795` (`CU_FORK_PORT`), CDP `:9395` (`CU_FORK_CDP_PORT`),
data in `~/.local/share/cu-fork` (`CU_DAEMON_DIR`), leader `:1996` (`FIGMA_MCP_PORT`).

## Files

| path | what it is |
| --- | --- |
| `bin/cu-fork` | runs `cu` with the fork's env (own daemon dir and ports, headless, fast mode) |
| `bin/figma-fork-engine.sh` | browser launcher: pins the Figma profile and a UA figma.com accepts, forces IPv4 DevTools |
| `scripts/figma-fork-wrapper.sh` | prints the JS that runs the plugin's `code.js` in the Figma page with a WebSocket `figma.ui` shim (copied from cu's `docs/examples`) |
| `scripts/install.sh` | starts the daemon, adds the grant, registers and runs the inject |
| `config/mcp.json.example` | MCP client config for `figma-cu` and `figma-fork` |
| `docs/ANALYSIS.md` | what cu and slimium are, and why this split |

## Notes

- slimium's bundled engine (Chrome 156) stops figma.com's bridge from starting
  (`window.figma` is never set), so the Figma browser uses a separate Chromium 147 binary.
  Only the binary is used.
- Parallel agents on one Figma file share one tab and one plugin thread: calls queue.
  Keep each `execute_code` call short.
- Profiles hold your Figma session. Never commit them. `.gitignore` excludes the usual key files.
