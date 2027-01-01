# Web server renderer

`daomaiui.web` is the zero-JS baseline for DaoMaiUI Web. It emits semantic HTML
and CSS; normal browser links and forms are the interaction path.

```tg
from daomaiui.web import WebDocument, WebStyle

page = WebDocument("Users")
button_style = WebStyle(".primary")
button_style.color = "#fff"
button_style.background = "#4f6bff"
button_style.radius_px = 8
page.style(".primary", button_style)
page.form_begin("/users", "post")
page.input("name", name, "text", True)
page.button("Save", True, "primary")
page.form_end()
html = page.render_html()
css = page.render_css()
# Or write `index.html` + `index.css` into an existing directory:
from daomaiui import web_write_assets
web_write_assets(page, "dist")
```

Asset emission also writes `<stem>.manifest.json` with schema
`tigr-web-manifest/1`, runtime identity, an explicit deployment `files` list,
selected mode, sibling file names, capability diagnostics and requested capabilities plus declared
icon/font assets. Use `page.icon(...)` and
`page.font_face(...)` so packaging and deployment can discover these resources
without parsing CSS or HTML. For a local flat file, use
`page.asset_file("app-icon.svg", source_path, "icon")`; emission copies it into
the bundle and records its byte count (and, with hashing enabled, its integrity).
Enhanced bundles also emit `<stem>.js.map` and a `source_map` manifest entry.
This is a deterministic file-level map to `daomaiui/web/enhance.tg`; it gives
browser tooling a stable runtime source identity without claiming widget-level
line mappings that the string emitter cannot provide. With `web-hash`, the map
receives its own SHA-256 integrity entry.
Cryptographic content hashes are left out by default; build with
`--features web-hash` and make `tigr_sha256` available to add SHA-256
integrity entries.

The manifest's `diagnostics` object contains `requested`, `enabled` and
`unavailable` capability arrays. A capability is `enabled` only when its
runtime is actually emitted; for example, `realtime` remains unavailable
until `page.realtime(...)` supplies an endpoint, and unknown names are never
silently emitted as JavaScript. This makes a bundle's enhancement contract
auditable without inspecting generated source.

For local development, run `daomai web-dev [DIRECTORY] [PORT] [--no-reload]`.
It is a Tigr-native loopback server for an emitted bundle (default port
`4173`), with bounded diagnostics at `/__tigr_dev/diagnostics.json` and a
version endpoint used by the optional polling reload hook. The hook is injected
only by this development server; production Web assets do not contain it and
Node is not required.

`WebDocument` defaults to `WEB_MODE_SERVER`; `enhance()` only records an
explicit capability when the document is created with `WEB_MODE_ENHANCED`.
`partial-navigation`, `animation`, `drag-drop`, `optimistic-update` and
endpoint-based `realtime` have small opt-in runtimes; unknown capabilities emit
no JavaScript. Every runtime preserves the HTML fallback. Use
`page.realtime("ws://host/events")` to provide the explicit WebSocket endpoint.
Partial navigation restores the previous scroll/focus context, handles browser
back/forward, and calls optional `window.__daomaiuiBeforeNavigate(url)` guards;
failed enhanced requests fall back to a normal browser navigation.
Enhanced partial, optimistic and virtual-list responses pass through a bounded
DOM fragment boundary before replacement: executable elements, event-handler
attributes and `javascript:` URLs are removed. The browser state runtime caps
keys, values, listeners and pending transactions, while realtime closes on
inbound messages larger than 64 KiB.
For zero-JS motion, use `page.keyframes(name, from_css, to_css)` and
`page.motion(selector, animation, transition)`. These emit ordinary CSS and a
`prefers-reduced-motion` fallback, so effects work with scripting disabled.
For debug-only browser control in a `ui-debug` build, use
`page.debug_inspector("ws://127.0.0.1:8765/debug")`. The runtime accepts the
shared `ui.inspect_tree`, `ui.pick`, `ui.click`, `ui.highlight`,
`ui.clear_highlight`, `ui.inspect_node`, `ui.type`, `ui.scroll`,
`ui.key`, `ui.touch`, `ui.drag`, `ui.wait`, `ui.scenario`, `ui.stress`, `ui.screenshot` and `ui.watch_events` command names and returns bounded JSON
including node bounds,
selected computed style tokens and redacted control state.
`ui.inspect_tree`, `ui.inspect_node` and `ui.screenshot` accept `profile`
values `minimal`, `debug`, `design` and `full`: `minimal` omits style/event
detail, `design` keeps bounds/style/state for visual comparison, and `debug`
or `full` retain the complete bounded dump.
It also exposes `ui.accessibility_tree`, returning bounded
`tigr-ui-accessibility/1` role/name/state records for keyboard and assistive
technology-oriented inspection.
`ui.scenario` accepts the shared bounded `steps` payload (`click`, `key`,
`type`, `touch`, `drag`, `wait`) with `seed`, `repeat` and `timeout_ms`.
`ui.stress` accepts the same payload for repeatable browser loads. The result
uses `tigr-ui-scenario/1` and includes the final tree, semantic screenshot and
event trace; virtual wait time never blocks the browser bridge.
If a selector is missing or an action cannot be applied, the result is
`ok:false` with `error`, `failed_run` and `failed_step`; stress runs must not
report false success.
Do not call this method in a production document.

The optional `daomaiui.web.bridge.WebMcpBridge` provides the native transport;
it enforces a 5-second per-command deadline, 64 KiB frame/response limit and
1000-command session limit. The stdio wrapper is started with
`daomai bridge-mcp-web [PORT] [TOKEN] [ORIGIN]`. A token is optional: when
present it is checked as a bearer query token and permits authenticated
non-browser MCP clients without an Origin header; when omitted the bridge
accepts only `http://localhost`, `http://127.0.0.1` or `[::1]` browser origins
with an optional numeric port. Supplying `ORIGIN`
enables an exact origin allowlist (for example `http://127.0.0.1:8080`). Use a
new WebSocket session after a browser disconnect; the bridge resets the
bounded request budget per session and accepts the next stdio command through
the reconnect path.
token for shared development machines and CI.
For least privilege, use a scoped policy such as
`inspect=tree-secret;capture=shot-secret;interact=input-secret;stress=load-secret`.
The query token selects one capability for that browser session; an inspect
token cannot inject input or run stress. A plain token keeps the legacy
all-capability debug behaviour.
The native transport stress fixture alternates DOM and accessibility snapshots
and supports extended WebSocket text frames within the bridge limit.

Interaction hooks are semantic: `page.animated_text(...)` uses the animation
runtime, `page.draggable(...)` and `page.drop_zone(...)` use HTML5 drag events,
and `page.optimistic_form_begin(...)` submits through fetch while falling back
to a normal form submit on failure. A realtime message is dispatched as the
`tigr:message` DOM event. JSON messages shaped as
`{\"type\":\"state\",\"key\":\"name\",\"value\":\"Ada\"}` or
`{\"type\":\"state\",\"values\":{...}}` are also applied to the opt-in
`window.__daomaiuiState` store and emit `tigr:state` updates. State metadata
and realtime patches carry a monotonic `revision`; stale patches are ignored.
The opt-in `window.__daomaiuiState` store also exposes revisioned
`begin/commit/rollback/conflict` transactions so client optimistic state can be
reconciled deterministically with server patches.

`page.popover(...)`, `page.menu(...)` and `page.toast(...)` provide accessible
zero-JS primitives. Popovers use native `<details>`, menus retain normal
links, and toasts remain ordinary live status regions; animation is only an
opt-in enhancement. `page.enhance("keyboard")` adds Arrow/Home/End traversal
for menu items without changing the server fallback. Dialogs include a native
`method="dialog"` close form; the opt-in `dialog` runtime adds Escape, focus
entry and Tab trapping. Text controls receive a fallback accessible name from
their field name; applications can still provide a visible label. Tabs can
receive a fourth `panels` list; this emits linked `tabpanel` regions, roving
`tabindex`, and opt-in Arrow/Home/End activation.
`page.loading(...)`, `page.empty(...)` and `page.error(...)` emit accessible
fallback panels. `page.enhance("network-status")` adds online/offline state
events without changing the server-rendered fallback.
Use `page.error_boundary(message, retry_href, node_id)` for an explicit alert
region. It remains a server-rendered error and ordinary retry link without
JavaScript. Add `page.enhance("error-boundary")` only when the browser should
surface uncaught errors and promise rejections; retry controls are disabled
while offline and re-enabled after reconnection.
`page.tooltip(label, message, node_id)` emits a keyboard-focusable tooltip with
`aria-describedby`; hover/focus CSS provides the lifecycle without JavaScript.
Use `page.skip_link(label, "#main")` at the start of a document and give the
main landmark that stable id; the link is visually hidden until keyboard focus.
The opt-in `virtual-list` runtime caches row markup and keeps only the visible
window plus an overscan range in the live DOM, while server mode retains every
row for copy/search/accessibility fallback.
`page.upload_form_begin(...)`, `page.file_input(...)`, `page.upload_status(...)`
and `page.download(...)` provide multipart upload and ordinary download
fallbacks. Add `page.enhance("upload")` for opt-in XHR progress/cancellation;
the application remains responsible for authorization, size limits and
resumable-chunk protocol.
Optimistic forms retain the normal form path, expose pending/commit/rollback
states, classify HTTP 409 as `conflict`, and can pair with
`page.optimistic_retry(...)` for an explicit retry control.
Draggable items and drop zones are keyboard-focusable and the drag runtime
maps Enter/Space and pointer/touch gestures to `tigr:dragstart`/`tigr:drop`
events.

All text, attributes and URLs go through context-appropriate escaping. CSS
values are restricted to declarative tokens and separators/markup are removed.
Call `page.set_csrf_token(token)` with an application-issued per-session token;
both normal and optimistic forms then include a hidden `_csrf` field. The
server must still validate the token and configure SameSite cookies. The
default `web_security_headers()` is compatible with inline CSS and therefore
allows inline styles. For a strict CSP, call `page.set_csp_nonce(nonce)`; the
inline CSS fallback receives that nonce and the generated policy omits
`unsafe-inline`. Applications still own the response lifecycle; use
`web_csp_header(nonce, connect_src, trusted_types=True)` or
`web_security_headers(..., trusted_types=True)` to add
`require-trusted-types-for 'script'` and the `tigr-daomaiui` policy name. The
enhancement runtime uses DOM fragment replacement rather than HTML sinks, so
this mode can be enabled after the application audits any custom scripts. Use
the helpers for a
baseline CSP, `nosniff`, `Referrer-Policy` and `Permissions-Policy` set.

## Serving a DuiApp

```tg
from daomaiui.run_web import run_web
run_web(MyApp(), 8080, "ws://127.0.0.1:9000/ws/preview")  # "" without video
```

Run with `daomai run --path . --path <tigr_net> main_web.tg` (Windows only for
now). The server also serves the library's fonts (`/dui-font.ttf`,
`/dui-font-bold.ttf`: Tigr Sans, the text face of native and WASM, and
`/lucide.ttf`), read from `modules/tigr_daomaiui/...` or `daomaiui/...` under
the working directory; without them the browser falls back to its system font.
For a picture of an image node, call `run_web_image("logo.png", "path/to/logo.png")`
before `run_web` (native: `view_native_load_image`). Each browser session gets `app.new_session()`; events are checked for
same origin and replayed into `app.update`. Scripts are sent only for the
interactions a page uses. A `ws://` video URL is relayed as `/video`.
`DuiEvent.node` carries the emitting node's `node_id`. A session's app gets
`close()` when it is evicted. MCP is off unless passed as the last argument
([mcp](mcp.md)).

## Shared native/Web view

For a small portable screen, build one semantic tree and choose the renderer:

```tg
from daomaiui import view_page, view_form, view_input, view_button, view_add
from daomaiui import view_render_web, view_render_native, WebDocument

page = view_page("Users")
form = view_form("/users", "post")
view_add(form, view_input("name", name, True))
view_add(form, view_button("Save", True))
view_add(page, form)

view_render_web(page, WebDocument("Users"))
# or, inside a native frame:
# view_render_native(page, ui)
```

The tree carries semantic identity, labels, links and form behavior. Backend
specific layout or interaction capabilities remain explicit gaps rather than
being silently changed.

`WebStateStore` provides deterministic, bounded string state with revisioned optimistic
begin/commit/rollback. `WebRouter` provides exact-path matching and bounded
back/forward history; both are backend-neutral and can be used by native or
server handlers before choosing a renderer.

Use `page.label("Name", "name-field")`, give the input the same stable id, and
use `page.live_region("Saved")` for accessible status updates. These remain
ordinary HTML when enhancement is disabled.

`WebStyle` includes typography, gap, display, width and height tokens;
`page.responsive(".panel", 768, wide_style)` emits a bounded media rule. The
renderer also emits a mobile viewport meta tag by default.
Use `page.layout(...)` for shared flex/grid declarations and
`page.container_query(...)` for bounded container-query breakpoints. Semantic
`date_input`, `time_input`, `list`, `image`, `canvas` and escaped `rich_text`
helpers retain usable zero-JS fallbacks; raw HTML remains application-owned.
Use `page.theme_token(...)` and `page.dark_theme_token(...)` for CSS custom
properties and no-JS dark-mode overrides.
Use `page.high_contrast_token(...)` for `prefers-contrast: more` overrides;
use `page.density_token(...)` and `page.font_token(...)` for shared names, and
`page.font_face(...)` for an application-owned font asset URL.
Call `page.set_scope("#app")` before component styles to scope subsequent style,
responsive, focus and motion selectors; the default remains unscoped for
backward compatibility. Component removal/lifecycle cleanup remains the
application's responsibility.
Use `page.set_locale("ar", True)` to emit safe `lang`/`dir` metadata and make
RTL layout explicit. Locale-specific plural and timezone formatting remains
application-owned until a shared formatter is added.

Call `page.enhance("tabs")` only when tab selection should update through the
small runtime; otherwise the tablist remains a semantic, server-controlled
HTML structure.

Use `view_set_id(node, "users-page")` and `view_set_role(node, "main")` for
stable native/Web identity. The Web renderer emits `data-tigr-id` and `role`,
which the opt-in debug inspector can report consistently with native nodes.
The shared constructors also cover `view_checkbox`, `view_textarea`,
`view_select`, `view_tabs`, `view_slider` and `view_progress`; native maps them to `Ui.checkbox`, `Ui.text_edit`,
`Ui.combo` and button tabs, while Web maps them to semantic controls.
