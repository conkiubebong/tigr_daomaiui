# View MCP (`daomai-view-mcp/1`)

One MCP tool set for an application written with the portable view API
(`DuiApp`). Tool names, arguments and replies are the same for the native
window, the Web server, the remote server and WASM, so one test script drives
all of them. The tools read `app.view()` and act through `app.update()`; they do
not touch pixels or the DOM.

The `ui.*` tools of the [debug inspector](debug-inspector.md) are a separate,
unchanged API for immediate-mode widgets and browser DOM.

## Pieces (`daomaiui/debug/`)

| Module | What it is |
| --- | --- |
| `view_mcp` | `DuiViewInspector(app, target)`: every tool, no sockets (needs `tigr_json`) |
| `view_mcp_server` | `DuiViewMcpServer`: the loopback HTTP endpoint (needs `tigr_net`) |
| `view_mcp_host` | `dui_view_mcp(port, token)` for the native, Web and remote runners |
| `view_mcp_wasm` | `dui_view_mcp_wasm()` for `run_wasm` / `run_wasm_remote` |
| `view_mcp_bounds` | node rectangles for native and WASM |
| `view_mcp_client` | `DuiViewMcpClient` for tests |
| `mcp/view_main` | the MCP stdio server |
| `view_mcp_browser`, `view_cdp` | the same tools answered by a real page in Edge (Windows) |
| `mcp/browser_main` | that as a program |

```
daomai build daomaiui/debug/mcp/view_main.tg --release -o daomaiui-view-mcp.exe
```

with `--path` to `tigr_net`, `tigr_json`, `tigr_sha256` and `tigr_base64`.

```json
{"mcpServers": {"daomaiui-view": {"command": "daomaiui-view-mcp.exe", "args": ["8790", "my-token"]}}}
```

Add `"--wasm"` for a WASM page: the process then waits for the page on
`ws://127.0.0.1:PORT/debug?token=TOKEN` and the page answers each command.

## Turning it on

Off unless the app's entry file asks. An app that does not import these modules
links no sockets and no JSON.

```tigr
from daomaiui.debug.view_mcp_host import dui_view_mcp    # tigr_net, tigr_json
run_native(app, "Title", 900, 720, dui_view_mcp(8790, token))
run_web(app, 8080, "", "127.0.0.1", dui_view_mcp(8790, token))
serve_app(app, "127.0.0.1:8770", gateway_token, dui_view_mcp(8790, token))

from daomaiui.debug.view_mcp_wasm import dui_view_mcp_wasm   # tigr_json
run_wasm(app, dui_view_mcp_wasm())
```

On Web and remote the tools see their own `app.new_session()`, not a
browser's. A WASM page also needs the port and token:
`index.html?mcp=8790#mcp_token=TOKEN` (or `duiWasm.start({mcp: {port, token}})`);
it only ever connects to `127.0.0.1`. Use a token of URL-safe characters.

`tests/test_view_three_targets.tg` runs one scenario against native, Web, WASM
and the WASM gateway client and compares the replies.

## Security

The endpoint listens on `127.0.0.1` only, always requires
`Authorization: Bearer <token>`, checks `Host`, and refuses requests carrying an
`Origin` header. Without a token it does not start. A screenshot and the tree
show whatever the application shows, including typed secrets: enable it for
development and tests only.

## Wire form

`POST /mcp` with `{"tool":"view.click","arguments":{"id":"save"}}`. The reply,
also the text of the MCP tool result:

```json
{"schema":"daomai-view-mcp/1","ok":true,"tool":"view.click","target":"native","result":{}}
{"schema":"daomai-view-mcp/1","ok":false,"tool":"view.click","target":"web","error":{"code":"NOT_FOUND","message":"no node has id x"}}
```

Members are always in this order. `target` is `native`, `web`, `remote` or
`wasm`; it is empty only when the client could not reach an app. Test `code`,
not `message`.

| Code | Meaning |
| --- | --- |
| `BAD_REQUEST` | not JSON, unknown or missing argument, wrong type |
| `UNKNOWN_TOOL` | no tool of that name |
| `NOT_FOUND` | no node has that id |
| `NOT_ACTIONABLE` | the node does not take this action, or an open dialog blocks it |
| `INVALID_VALUE` | point, number, option, key or crop out of range |
| `TOO_LARGE` | request, text or reply over a limit |
| `UNSUPPORTED` | this target cannot do it (screenshot and focus on the in-process `web` and on `remote`) |
| `UNAVAILABLE` | no app, page or rendered frame |
| `TIMEOUT` | `view.wait_for` gave up |
| `APP_ERROR` | `view()` or `update()` raised |
| `UNAUTHORIZED` | token, Host or Origin refused |

## Nodes

```json
{"id":"role","kind":"select","role":"combobox","label":"","name":"role","value":"Admin",
 "state":{"selected":0,"options":["Admin","Viewer"]},"actions":["select"],"children":[]}
```

* **id**: the node's `node_id` when set (`view_set_id`). Otherwise the parent id,
  `/`, and the node's `name` or kind, with `.1`, `.2` for later siblings of the
  same segment: `page/form/name`, `page/text.1`. The root without an id is
  `page`. A repeated id gets `~2`. Derived ids shift when siblings are added, so
  **set `node_id` on everything a test touches**.
* **role**: `view_set_role`, else `page group text link form textbox button
  checkbox textbox combobox tablist slider progressbar row column grid dialog
  img video box icon` by kind.
* **value**: text of inputs, `true`/`false` of a checkbox, the chosen option of
  select and tabs, the number of slider and progress.
* **state**: `checked`; `required`; `selected`, `options`; `min`, `max`;
  `total`; `open`; `href`; `src`, `width`, `height`.
* **actions**: any of `click type key select pointer`.
* **bounds** (`{"x","y","w","h"}`, optional): only `native` and `wasm`, only for
  nodes with an explicit `node_id`, in that surface's device pixels from the
  last frame. Never compare bounds across targets.

A closed dialog is listed with `"open":false` and no children. While a dialog is
open, actions outside the topmost one are refused, as with the mouse.

## Tools

| Tool | Arguments | Result |
| --- | --- | --- |
| `view.inspect` | `id?`, `max_nodes?` (256, at most 1000) | `{"root":node,"truncated":bool}` |
| `view.click` | `id`, `x?`, `y?` | `{"events":[...]}` |
| `view.type` | `id`, `text`, `submit?` | `{"events":[...]}` |
| `view.key` | `key`, `id?` | `{"events":[...]}` |
| `view.pointer` | `id`, `phase` (`click down move up`), `x`, `y` | `{"events":[...]}` |
| `view.select` | `id`, `option` or `index` | `{"events":[...]}` |
| `view.wait_for` | `id?`, `label?` (contains), `value?` (equals), `checked?`, `absent?`, `timeout_ms?` (2000, at most 30000) | `{"node":node or null}` |
| `view.screenshot` | `x?`, `y?`, `w?`, `h?` | `{"format":"ppm-p3","x","y","w","h","data"}` |

Each element of `events` is what `app.update` received:
`{"node","action","value","x","y","phase"}` with `phase` one of `click down move
up key`. `node` is the id the tool acted on; `DuiEvent.node` is that node's
`node_id` ("" when it has none, unlike the derived id here).

* **click**: a checkbox toggles. A button without its own event submits its
  form. On image and video, `x`, `y` are source pixels (default: the centre) and
  give `down`, `up`, `click`. On a dialog it dismisses.
* **type**: replaces the whole text; unchanged text gives no event. On a slider
  `text` is the number. `submit` also sends the form of an input.
* **key**: browser `KeyboardEvent.key` names, one character, or `Ctrl+x` /
  `Alt+x`. Image and video receive the key; `Enter` in an input submits its
  form; `Escape` dismisses a dialog.
* **select**: an unchanged choice of a select gives no event; a tab always does.

The reply of an action means `update` has returned. The screen may repaint
later: use `view.wait_for`, and take a screenshot after it.

## Watching the actions (click animation)

A cartoon animal runs to the node, outlines it, leaves a ripple and shows a
label such as "Bấm: Save"; the action happens when it arrives.

- Native, remote-native and WASM: on by default in `dui_view_mcp` and
  `dui_view_mcp_wasm`; pass `fx=False` to turn it off. The reply comes after the
  press is painted (or after 2.5 s when no frame is drawn).
- Web in a real browser: on by default; `--no-fx` turns it off. The overlay is
  removed before `view.screenshot`.
- One call: `"fx": false` or `"fx": true` on `view.click`, `view.type`,
  `view.key` and `view.pointer`.
- The server-rendered Web inspector and `remote` sessions have no pixels and
  never animate. A `DuiViewInspector` you build yourself has `fx = False`.

Use `"fx": false` for stress runs and pixel comparisons.

## Limits

1000 nodes and 262,144 characters of tree per reply (`truncated`), 1024
characters per label, value or option, 256 options, 4096 characters of typed
text, 64 KiB of request, depth 32, 307,200 screenshot pixels. Order is tree
order. Over `--wasm` the browser bridge carries at most 64 KiB per reply and
waits 5 s, so keep `max_nodes`, crops and `timeout_ms` small there.

## What is not reproduced

The tools emit the renderers' events; they do not exercise the renderers, their
layout, focus or the browser. A browser also keeps typed text locally when the
app does not store it; here a value the app ignores is gone at the next
inspect. Keep renderer tests for those.

## Tests

```tigr
client = DuiViewMcpClient(8790, "my-token")
assert client.call("view.type", '{"id":"name","text":"Ada","submit":true}').ok
reply = client.call("view.wait_for", '{"id":"status","label":"Saved"}')
assert reply.ok, reply.raw
assert reply.field("status", "label") == "Saved"
```

Without sockets call `DuiViewInspector(app, "native").call(tool, arguments)` and
wrap it in `DuiViewMcpReply`. See `tests/test_view_mcp.tg`.

Box trees (docs/box.md) report kinds `box` and `icon`; a box or icon with `on` takes
`view.click`, and `bounds` are the exact rectangles the application set.

`view.focus` `{"id"}` gives an input of a box tree the keyboard focus on native
and WASM (`UNSUPPORTED` on the in-process `web` and `remote` endpoints: there is
no renderer in the process). A box input with an Enter event (`href`) accepts
`view.type` with `submit`.

## Web in a real browser

`view_mcp_browser` answers the tools from the page a browser really shows, over
the DevTools Protocol. Windows with Edge; pages of box trees only.

```
daomai build daomaiui/debug/mcp/browser_main.tg --release -o daomaiui-view-browser.exe
daomaiui-view-browser PORT TOKEN URL [--size WxH] [--profile DIR] [--cdp PORT] [--insecure] [--no-fx]
```

Build with `--path` to `tigr_net`, `tigr_json`, `tigr_image`, `tigr_sha256` and
`tigr_base64`. It starts Edge headless on `URL` (default 1440x900; below 700
wide also touch) and serves the endpoint of "Wire form": use
`daomaiui-view-mcp PORT TOKEN`, `DuiViewMcpClient` or plain `POST /mcp`. It is
off unless started, listens on `127.0.0.1` only and needs the token. Run one
process per viewport, each with its own `PORT`, `--cdp` port and `--profile`.
`--insecure` accepts a self-signed certificate; use it for your own test server.

Differences from the in-process targets:

* `target` is `web`; `view.inspect` allows 1000 nodes by default, `bounds` are
  CSS pixels of the viewport on every node, and each node has the computed
  `style`: `color`, `background`, `borderColor`, `borderWidth`, `borderRadius`,
  `boxShadow`, `fontSize`, `fontWeight`.
* `view.click`, `view.type`, `view.key`, `view.pointer` and `view.focus` are
  real input to the page `view.screenshot` captures. `events` are derived from
  the element acted on, not reported by the app. `view.select` is
  `NOT_ACTIONABLE`. `view.wait_for` ignores `checked`.
* The session is the browser's own: signing in there signs in this page only.

Put it in your own process with `DuiViewInspector.page = DuiViewBrowser(cdp)`,
`has_page = True`.
