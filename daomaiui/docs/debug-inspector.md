# Debug inspector (opt-in)

Lets an outside tool read the widgets and visible text of a running app.
It is compiled into your program only when you import it, and needs
`tigr_net`; the MCP server and browser bridge also need `tigr_json`, while the
browser bridge additionally uses `tigr_sha256` and `tigr_base64`.

```mermaid
flowchart LR
    A[Your app: UiDebugServer] -- "GET /snapshot or /screenshot (127.0.0.1)" --> B[curl or a script]
    A -- "GET /snapshot (127.0.0.1)" --> C[daomaiui-mcp.exe]
    C -- "stdio (MCP)" --> D[MCP client]
```

## In the app

```tigr
from daomaiui.core.context import Ui
from daomaiui.core.types import UiInput
from daomaiui.platform.win32 import UiWindow
from daomaiui.render.raster import UiFramebuffer
from daomaiui.debug.server import UiDebugServer

win = UiWindow()
win.open("Inspected", 320, 240)
ui = Ui()
inp = UiInput()
fb = UiFramebuffer()
dbg = UiDebugServer(8765, "my-token")   # the token is optional
wait = 0
while win.poll(inp, wait):
    ui.begin_frame(inp)
    ui.button("Save")
    ui.end_frame()
    inp.frame_done()
    win.apply(ui.out)
    win.render_and_present(fb, ui.draw)
    dbg.poll_frame(ui, fb)              # never blocks; exposes last frame
    wait = ui.out.repaint_after_ms
    if wait < 0 or wait > 50:           # keep serving while the UI is idle
        wait = 50
dbg.close()
win.close()
```

`dbg.ok` is `False` when the port could not be opened. With port `0` the system
picks one; read it from `dbg.port`.

## Over HTTP

```sh
curl -H "Authorization: Bearer my-token" http://127.0.0.1:8765/snapshot
```

| Path | Answer |
| --- | --- |
| `/snapshot` | the screen as JSON |
| `/screenshot?x=0&y=0&w=640&h=480` | bounded PPM crop of the last rendered framebuffer (maximum 307,200 pixels) |
| `/health` | `{"ok":true}` |

The server listens on `127.0.0.1` only and rejects other `Host` headers (403),
a wrong token (401). Without a token, any program on the same computer can
read the screen. With a token, `POST /action` can queue input for a debug host.
The host must read `UiDebugServer.take_action()` and apply the action itself.

## The snapshot

Top level: `frame`, `screen`, `pointer`, `id_clashes`, `widgets`, `texts`.
Each widget has `id`, `kind` (`button`, `checkbox`, `slider`, `text_field`,
...), `label`, `x`, `y`, `w`, `h`, `enabled`, `state` (such as `checked`,
`selected`, `value`, `min`, `max`), `layer`, `click`, `drag`, `focusable`,
`hovered`, `active`, `focused` and the `texts` painted inside it. Coordinates
are device pixels.

Details are recorded only while `ui.inspect` is on. `UiDebugServer.poll` turns
it on, so they appear from the next frame. Password fields report no value;
text that a password field shows on screen still appears as painted text.

### Composite widgets

| Widget | `state` |
| --- | --- |
| Menu title, item | `expanded`, `role`, `checked`, `highlighted`, `shortcut` |
| Breadcrumb level | `index`, `current`, `collapsed_from`, `collapsed_to` |
| Command palette row, search | `index`, `code`, `selected`, `shortcut`, `matches` |
| Colour picker | `hue`, `saturation`, `value`, `value_text`, `selected` |
| File dialog list (`label` `files`) | `path`, `count`, `first_visible`, `visible`, `selected`, `view`, `sort`, `descending`, `filter` |

### Your own widgets

A custom widget names its kind with
`ui.interact(wid, x, y, w, h, sense, "my_kind")` and reports state with
`ui.inspect_bool`, `ui.inspect_int`, `ui.inspect_str` or `ui.inspect_list`.
`ui.interact(..., "my_kind", "Accessible name")` or `ui.inspect_label` names
a widget whose id has no readable label. Without a
kind a widget shows as `unknown`; `ui.area` shows as `custom`.

## Watching the actions (animated pointer)

`UiDebugDriver` (in `daomaiui.debug.driver`) applies the actions an MCP client posts (`click`, `scroll`,
`drag`, `type`, `key`) and shows them: a random cartoon animal runs to the widget, outlines it, squishes
as it presses and leaves a ripple, with a chip such as "Bấm: Save". It is opt-in and only paints; the
click itself is the same pointer event a mouse would send.

```
drv = UiDebugDriver(dbg, ["Run flash"])   # labels in the list are never clicked
drv.before_frame(ui, inp)                 # before ui.begin_frame
...widgets...
drv.draw(ui, inp)                         # before ui.end_frame
```

Use `drv.wait_ms(...)` for the window's poll timeout. For stress runs set `drv.animate = False` (or send
`"fx": false` in one action): actions then land within two frames and nothing is drawn.
## MCP (Windows)

Install `tigr_net` and `tigr_json`, build the stdio server and register it:

```sh
daomai build modules/tigr_daomaiui/daomaiui/debug/mcp/main.tg --release -o daomaiui-mcp.exe
```

```json
{"mcpServers": {"daomaiui": {"command": "daomaiui-mcp.exe", "args": ["8765", "my-token"]}}}
```

It offers the read-only tools `ui.inspect_tree`, its legacy `ui_snapshot` alias,
`ui.accessibility_tree` and `ui.screenshot` (bounded PPM text).
With the app's inspector token, it can also queue `ui.click`, `ui.key`,
`ui.type`, `ui.touch`, `ui.drag` and `ui.scroll`. Pass up to 32 action
objects with an `action` field in `ui.scenario` under `arguments.steps`.
The inspector accepts up to 192 bytes per encoded action. A successful MCP
reply means the host accepted the input into its queue. Inspect a later
frame to check the effect. The arguments are the port and token of the app.

API: [debug](api/debug.md).
