# Box trees

A tree whose root is `view_box` is positioned by the application: every node
states its rectangle, so native, Web, WASM and the view MCP agree to the pixel.

```
root = view_box("background:#f7eeec")
root.width = self.width; root.height = self.height        # viewport the app assumed
card = view_box("left:14px;top:14px;width:128px;height:270px", "open", device_id)
view_add(card, view_css(view_text("02"), "left:0;top:11px;width:128px;text-align:center"))
view_add(card, view_icon("unlink", "left:38px;top:93px;width:51px;height:51px;color:#f97316"))
```

Nodes: `box`, `text`, `icon` (Lucide name), `image`, `video`, `input`.
`on` of a box is emitted with `value`; `x`, `y` are the point inside the box.
Inputs emit `on` (or `name`) with the text, and `href` on Enter;
`input_type = "password"` hides it. `tip` is the Web title.

## Canvas

`view_canvas(width, height, css, label)` (`daomaiui.view_canvas`) is a node
for charts and other vector drawing; it works in box trees and in ordinary
pages, and looks the same on native, WASM (the software rasterizer) and Web
(inline SVG). Shapes are added with `view_canvas_line`, `_polyline`,
`_polygon`, `_curve` (cubic), `_circle` and `_rect`; coordinates are CSS
pixels from its top left, colours `#rrggbb` or `#rrggbbaa`, and drawing is
clipped to its size. `view_overlay_add` remains native and WASM only.

## Viewport

While the root's `width`/`height` differ from the real viewport the renderer
sends `view.resize` (`x`, `y` = CSS pixels). Store them and lay out again.

## Video padding

A `video` node with `--crop-bars:1` in its CSS is drawn without the black
padding of its stream on the Web: a pixel is black up to level 6, top and bottom
match (at most 5 % each), two equal side bars may take 12 % each, the smallest
padding seen since a size change wins. The renderer then sends `video-bars`
(`value` = stream id + `wide` or `tall`, `x`/`y` = the cut in 1/10000 of the
width and height) so the application can give the node the picture's shape.
Pointer events on a video are reported in the node's `width`/`height`. Native
and WASM draw what the application hands them: crop there before the pixels are
set.

## Press feedback

Every real press leaves a short ripple under the pointer, the same on native,
WASM and the Web; the Web skips it under `prefers-reduced-motion`. It is not the
view MCP's animal pointer, which only automated actions show.

## CSS subset

`left top width height` (px, relative to the parent; no width/height = the rest
of the parent), `background` (colour or `linear-gradient(Ndeg,#a,#b)`), `color`,
`border`, `border-top|right|bottom|left` (`1px solid #rrggbb`), `border-color`,
`border-radius` (one or four values), `box-shadow` (`x y blur spread colour`,
comma separated), `font-size`, `font-weight`, `font-family`
(`body|display|mono`), `line-height`, `text-align`, `white-space` (`normal`
wraps), `text-overflow:ellipsis`, `overflow` (`hidden`, `auto` scrolls),
`opacity`, `text-shadow` (`x y blur colour`; natively without blur), `--focus-border`/`--focus-shadow` (on a box: its one frame while a field inside has focus; fields draw none), `--autofocus:1` (on a field), `cursor:default` (swallow clicks, for overlays). Colours are `#rgb`,
`#rrggbb` or `#rrggbbaa`. `hover_css` changes background, color, box-shadow and
border-color.

## Fonts

- Icons: Lucide (`resources/lucide.ttf`). Native: `dui_icon_font_load(path)`.
  Web: `view_box_web_fonts(url, faces)` (default `/lucide.ttf`, served by
  `run_web`). WASM: the host option `faces: [icons, display, mono]`;
  `wasm_host/index.html` loads `lucide.ttf` from its own folder.
- Same look on every target: the Web page loads Tigr Sans from `/dui-font.ttf`
  and `/dui-font-bold.ttf`; for WASM copy `resources/fonts/TigrUI-Regular.ttf`
  to `font.ttf` and `TigrUI-Semibold.ttf` to `font-bold.ttf`. WASM then draws
  the same pixels as native; a browser rasterizes Web text itself.
- `display`, `mono`, `body`: native `view_box_set_font(family, regular, bold)`;
  otherwise the style's face.
