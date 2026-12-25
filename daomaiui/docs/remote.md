# Remote UI

The application runs in a gateway. A client renders the tree the gateway sends
and returns events. Application code is only `DuiApp.view()` / `update(event)`.

| File | Role |
|---|---|
| `daomaiui/view_codec.tg` | tree and event bytes (pure Tigr) |
| `daomaiui/remote/server.tg` | `serve_app`, `DuiRemoteServer` |
| `daomaiui/remote/client.tg` | `DuiRemoteClient`, a `DuiApp` with no window |
| `daomaiui/remote/client_native.tg` | `run_remote_native` (Win32) |
| `daomaiui/run_wasm_remote.tg` | `run_wasm_remote`: the browser (WASM) client |
| `daomaiui/remote/mirror.tg`, `protocol.tg` | the client logic and message types, without a transport |

Browser client, one build for any gateway (two TrueType files as for any WASM app):

```
daomai build daomaiui/web/wasm_host/remote_client.tg --wasm --path . -o dist/app.wasm
index.html?remote=ws://127.0.0.1:8770#token=SECRET
```

A gateway without a token accepts that page only from a loopback origin (or one
in `server.allowed_origins`). For server-rendered HTML instead, the same app
runs under `run_web`.

Each connection's app gets `close()` when the connection ends.

Put `tigr_net` on the module path (`--path modules/tigr_net`).

```
serve_app(MyApp(), "127.0.0.1:8770", token)          # blocks

server = DuiRemoteServer(MyApp(), address, token)    # or embed; check server.ok
server.poll(0)                                       # in the host's loop

run_remote_native("ws://127.0.0.1:8770", token, "Title", 420, 800)
```

The server re-reads `view()` after each event and every `refresh_ms` (100), and
sends a tree only when its bytes changed. `invalidate()` forces the next read.

## Security

- Without a token only `127.*`, `localhost` and `::1` can be bound.
- Without a token, a request carrying a non-loopback `Origin` header gets 403,
  unless it is listed in `server.allowed_origins`.
- There is no TLS. Beyond loopback, use a tunnel or a TLS proxy: the token and
  the screen contents are otherwise readable on the network.
- A server holds at most `max_clients` (8) connections, drops one that has not
  authenticated within 5 s, or that takes no output for 10 s.

## Transport

WebSocket (RFC 6455), so a browser can connect with `new WebSocket(url)`, then
`binaryType = "arraybuffer"`. Any request path is accepted. No subprotocol, no
extensions. Each protocol message is one binary WebSocket message. Client frames
must be masked (browsers do this). Client messages are limited to 65552 bytes,
server messages to 1 MiB + 16.

## Primitive types

| Type | Encoding |
|---|---|
| `u8` | one byte |
| `uint` | unsigned LEB128, at most 32 bits (5 bytes) |
| `sint` | signed 32-bit, zigzag (`n>=0 ? 2n : -2n-1`), then `uint` |
| `text` | `uint` byte length, then UTF-8. NUL and invalid UTF-8 are refused |

In JavaScript do the varint and zigzag arithmetic with multiplication or
`>>>`, not signed shifts.

## Messages

The first byte is the message type.

| Type | Name | Direction | Body |
|---|---|---|---|
| 1 | HELLO | client | `u8` protocol (1), `text` token ("" if none) |
| 2 | WELCOME | server | `u8` protocol (1) |
| 3 | TREE | server | `uint` ack, tree (rest of the message) |
| 4 | EVENT | client | `uint` seq, event (rest of the message) |
| 5 | ACK | server | `uint` ack |

1. The client connects and sends HELLO first. A wrong token closes the socket.
2. The server replies WELCOME, then TREE.
3. The client numbers events 1, 2, 3, ... in `seq`.
4. `ack` is the highest `seq` the server has applied. After applying events it
   sends TREE if the tree changed, otherwise ACK.

A malformed message, an unknown type, or an exception in `update`/`view` closes
that connection. WebSocket ping and close are supported.

## Tree

`tree` = `u8` codec version (1), then the root node. A node is, in order:

| Field | Type |
|---|---|
| kind | `u8`, 1..19 (`VIEW_*` in view_model.tg) |
| flags | `u8`: 1 required, 2 submit, 4 checked, 8 is_open |
| node_id, role, label, name, value | `text` x5 |
| number_value | `sint` |
| href, action, method | `text` x3 |
| options | `uint` count, then `text` each |
| selected, minimum, maximum, total | `sint` x4 |
| style | see below |
| on | `text` |
| gap, columns | `sint` x2 |
| src | `text` |
| width, height | `sint` x2 |
| children | `uint` count, then each node |

`style` is `u8` 0 (all defaults), or `u8` 1 followed by: color, background
(`text`); radius_px, border_px, padding_px (`sint`); transition, animation,
transform, opacity (`text`); font_size_px, font_weight, gap_px (`sint`);
display, width, height, class_name (`text`).

Limits: 1 MiB per tree, 5000 nodes, depth 32 (root is 1), 1000 options per
node. Trailing bytes are an error.

## Event

`event` = `u8` codec version (1), `text` action, `text` value, `sint` x,
`sint` y, `sint` phase (0 click, 1 down, 2 move, 3 up, 4 key), `text` node (the
`node_id` of the node that emitted it, "" if none). At most 64 KiB.

A client must send what the native renderer (`view_native.tg`) emits. The action
is `node.on`, or `node.name` when `on` is empty; nothing is sent when both are.

| Node | value | x, y | phase |
|---|---|---|---|
| input, textarea (each change) | new text | 0 | 0 |
| input Enter inside a form | text (action = form `on`, else `action`) | 0 | 0 |
| button | `node.value` (action: `on`, else the form if `submit`, else `name`) | 0 | 0 |
| checkbox | "true" / "false" | x = 1 / 0 | 0 |
| select, tabs | chosen option | x = index | 0 |
| slider | number as text | x = number | 0 |
| link | `href` | 0 | 0 |
| dialog dismissed | "" (action = `on`) | 0 | 0 |
| image, video pointer | `src` | source pixels | 1, 2, 3, and 0 after a click |
| image, video key | key text or browser key name, `Ctrl+c` | 0 | 4 |

## Local echo

A client must not let an older tree undo what the user just did. For each
editable node (input, textarea, checkbox, select, tabs, slider):

- Key it by `node_id`, else by (kind, name, on), plus an occurrence number.
- After a local change, remember the state with the `seq` of the event sent.
- On TREE or ACK, forget states with `seq <= ack`; lay the rest over the tree.
- On ACK, if anything was forgotten, rebuild from the last TREE, so an edit the
  server rejected goes back to the server's value.

## Video

Pictures do not travel in this protocol. A video node only names a stream
(`src`). Natively, subclass `DuiVideoHook`, override `frame(stream_id)` and call
`view_native_set_frame(stream_id, width, height, rgba)`. A browser client feeds
its own decoder by the same id.
