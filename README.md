# DaoMaiUI

Build native interfaces using Tigr widgets, layout and rendering. DaoMaiUI is
immediate mode: your program calls the widgets every frame, and each call lays
out, handles input and draws.

## Features

- Widgets and inputs: buttons, check boxes, sliders, line edits, spin boxes, text areas, dates and more.
- Layout containers: rows, columns, grids, splitters, tabs, docks, menus, tool bars.
- Dialogs and item views: message boxes, file and colour pickers, tables, trees, lists.
- Style sheets, effects and animation.
- Animated light/dark appearance switch for native and Web, with a reduced-motion
  option and a script-free Web baseline. See [styling and rendering](daomaiui/docs/styling-and-rendering.md).
- Zero-JS CSS keyframes/transitions with reduced-motion fallback through
  `WebDocument.keyframes(...)` and `WebDocument.motion(...)`.
- Own text engine with multi-font fallback, bundled TigrUI Regular for native
  text and the Lucide icon font.
- A software renderer (headless), Win32 window back end, Linux X11 adapter and
  macOS Cocoa adapter.
- An opt-in [debug inspector](daomaiui/docs/debug-inspector.md) that lets outside tools read the screen.
- Native and Web MCP replay tools for bounded inspect, accessibility, keyboard,
  touch, drag, wait, deterministic scenario replay and stress testing; all
  debug transport is opt-in.
- A Web renderer with zero-JS HTML fallback, shared native/Web view nodes,
  accessible popover/menu/toast primitives, opt-in realtime state sync and the
  `daomai bridge-mcp-web` browser-debug bridge.
- Semantic Web primitives for date/time, lists, images, canvas fallbacks and
  escaped rich text, plus shared flex/grid/container-query style helpers.
- Shared semantic views can carry portable colour, background, radius, border,
  padding and typography tokens through `view_style(...)`; the same node tree
  renders on native and Web.
- Explicit density/typography theme tokens and application-owned `@font-face`
  declarations remain available without JavaScript.
- A runnable end-to-end example is in
  [`examples/web_mcp_project`](examples/web_mcp_project/README.md); it uses
  `daomai web-dev` and `daomai bridge-mcp-web` without Node.js.

## Install

Run from your project's directory.

```sh
daomai install tigr_daomaiui
```

The import name is `daomaiui`. The core needs no other Tigr package; three
optional parts do:

| You import | Also needs |
| --- | --- |
| `daomaiui.render.images_png`, the native window `daomaiui.view_native` | `tigr_image`, `tigr_deflate` |
| the browser view MCP `daomaiui/debug/mcp/browser_main.tg` | `tigr_net`, `tigr_json`, `tigr_image`, `tigr_deflate`, `tigr_sha256`, `tigr_base64` |
| `daomaiui.debug.server` | `tigr_net` |
| the MCP server `daomaiui/debug/mcp/main.tg` | `tigr_net`, `tigr_json` |
| the Web MCP bridge `daomaiui/debug/mcp/web_bridge.tg` | `tigr_net`, `tigr_sha256`, `tigr_base64`, `tigr_json` |

The Web MCP bridge is Tigr-native; Node.js is not required. The CLI resolves
the installed `tigr_daomaiui` and its optional transport dependencies through
the normal module roots, so it also works outside a source checkout. It accepts an
optional bearer token. Without one it remains loopback-only and accepts only
localhost/127.0.0.1/[::1] browser Origins; pass an exact `ORIGIN` allowlist with
`daomai bridge-mcp-web [PORT] [TOKEN] [ORIGIN]`. Node-based fixtures, when
present, are interoperability tests only. Web pages can use
`error_boundary(...)` with `enhance("error-boundary")` to retain an alert and
ordinary retry link without JavaScript while reporting uncaught browser errors
and offline retry state when enhancement is enabled.

For least-privilege debug sessions, `TOKEN` may be a scoped policy such as
`inspect=tree-secret;capture=shot-secret;interact=input-secret;stress=load-secret`.
The token in the browser URL selects exactly one scope; inspect-only sessions
cannot click, type or stress the page. A plain token preserves the legacy
all-capability local-debug behaviour, while production builds still omit the
entire bridge.

Web bundles can include local flat assets with `page.asset_file(...)`. The
manifest records deployment files, capability diagnostics, byte sizes and optional SHA-256 integrity;
external icon/font URLs remain application-owned and are never copied blindly.
Enhanced bundles additionally include a deterministic `*.js.map` runtime source
identity and list it in the manifest; `web-hash` covers that map too.

For local iteration, `daomai web-dev [DIRECTORY] [PORT] [--no-reload]` starts
the Tigr-native loopback server (default port `4173`). It serves emitted Web
assets, exposes bounded `/__tigr_dev/diagnostics.json` and `/__tigr_dev/version`
endpoints, and injects a polling reload hook only when reload is enabled. This
development command is not imported by production asset emission and requires
no Node runtime.
The native read-only MCP server exposes standard `ui.inspect_tree` (with the
legacy `ui_snapshot` alias) and `ui.accessibility_tree` through
`/snapshot` and `/accessibility-tree`, using the same contracts as the Web
inspector.

Native accessibility snapshots identify combo boxes, lists of options and
individual options as `combobox`, `listbox` and `option`. When a widget
reports the corresponding inspect properties, the snapshot includes the
combo's `expanded` and `value` fields and each option's `selected` state.

## Quick start

```tigr
from daomaiui import Ui, UiInput, dcl_push_button

ui = Ui()
frame = UiInput()
frame.screen_w = 320
frame.screen_h = 240
ui.begin_frame(frame)
print(dcl_push_button(ui, "Save", 0, False))
ui.end_frame()
```

Save this as `app.tg` and run `daomai run app.tg`. It prints `0`: the button
was laid out and drawn, and nothing clicked it. To show it in a window, follow
the [quick start guide](daomaiui/docs/quick-start.md).

Native programs use the bundled `TigrUI-Regular.ttf` from `tigr_fonts` by
default, so ordinary text needs no system font. The window back ends install it;
a headless native program imports `daomaiui.text.font_default_file` first. A
WASM page registers the fonts its host fetches. Register another TrueType face
with `dui_fonts_load_file(path)` and call `ui.style.set_font(font_id, size_pt)`
to override it; `set_font(0, size_pt)` selects the built-in bitmap font. Keep
`daomaiui/resources/fonts/TigrUI-Regular.ttf` in deployed native assets. The
installed module path and standalone app layout are described in
[fonts, icons and images](daomaiui/docs/fonts-icons-images.md).

## Platforms

`windows-x64` (headless core, Win32 window), `linux-x64` (X11 window) and
`macos-arm64`/`macos-x64` (Cocoa window). Details: [Windows](daomaiui/docs/platforms/windows.md),
[Linux](daomaiui/docs/platforms/linux.md), [macOS](daomaiui/docs/platforms/macos.md).

## Documentation

- [Documentation index](daomaiui/docs/README.md)
- [API reference](daomaiui/docs/api/README.md)
- [Troubleshooting](daomaiui/docs/troubleshooting.md)
- [Module map](daomaiui/MODULE_MAP.md)

## License

[LICENSE](daomaiui/LICENSE). The bundled Lucide icon font is
[ISC licensed](daomaiui/resources/LICENSE-lucide); TigrUI Regular is
[MIT licensed](daomaiui/resources/fonts/LICENSE-TigrUI.txt).
[update.json](update.json) records the release ZIPs and their SHA-256.

### Deterministic release preparation

Release archives are created directly from annotated/lightweight Git tags with
`git archive`; Node.js is not involved. Validate or prepare module releases
with PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File tools/prepare-release.ps1 `
  -EntriesPath releases/update-entries.v0.3.14-v0.3.20.json
```

The command validates `v0.3.14` through `v0.3.20`, checks that every ZIP file
matches its tag tree and SHA-256, and writes only a `versions` fragment for
manual review. The seven releases are published at GitHub and `update.json`
currently points `latest` to the newest verified release; rerun the same checks before future
uploads. Existing archives that differ fail closed; use `-Force` only after
reviewing the replacement. Do not add a generated URL to `update.json` until
the matching GitHub asset exists and its downloaded SHA-256 has been checked.

## One UI for native, web and WASM (since v0.4.0)

Describe the screen once with the view API in `daomaiui/view_model.tg` (`DuiApp`: `view()` and `update()`), then run it with `run_native`, `run_web`, `run_wasm` or serve it from a gateway (`daomaiui/docs/remote.md`). Box trees: `daomaiui/docs/box.md`. The same MCP tools test every target: `daomaiui/docs/mcp.md`. Example: `examples/portable_app/`.
