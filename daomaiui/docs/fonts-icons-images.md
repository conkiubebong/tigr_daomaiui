# Fonts, icons and images

## Fonts

Native programs use the bundled `TigrUI-Regular.ttf` from `tigr_fonts`: the
window back ends install it, and every `UiStyle` created afterwards selects it,
so `run_native` needs no font setup. A headless native program imports
`daomaiui.text.font_default_file` before it creates a `Ui`. A WASM page has no
file system and registers the fonts its host fetches. If the file cannot be loaded, the
style falls back to the built-in bitmap font (font id `0`). The default face
does not replace the named fallback families described below.

A face may carry pixel faces that replace it at one exact pixel size; the
default faces come with them for 12, 13 and 14 px (Semibold: 13 and 14), read
on first use; `dui_default_pixel_faces_set(False)` switches them off (see the
[bundled fonts](../resources/fonts/README.md#pixel-faces)).

To use a different face, register its TrueType file and set the style before
the next frame:

```tigr
from daomaiui.text.font_registry_faces import dui_fonts_load_file

custom_id = dui_fonts_load_file("assets/MyFont-Regular.ttf")
if custom_id > 0:
    ui.style.set_font(custom_id, 16)  # size in typographic points
```

`ui.style.set_font(0, 16)` explicitly selects the built-in bitmap font.
`set_fonts_px(regular_id, bold_id, body_pt)` is available when the kit look
needs separate regular and semibold faces.

The font file is `daomaiui/resources/fonts/TigrUI-Regular.ttf` inside the
module. Native loading looks for it relative to the working directory at
`modules/tigr_daomaiui/daomaiui/resources/fonts/TigrUI-Regular.ttf` (installed
module), then `daomaiui/resources/fonts/TigrUI-Regular.ttf` (source checkout or
standalone app). Include one of these paths, with the same directory structure,
when packaging and launching a native app. See the
[bundled fonts and drop-in slots](../resources/fonts/README.md).

## Font families

Fonts are organized into named **families** (`Proportional`, `Monospace`,
`Icon`, plus custom names), each an ordered fallback chain. When text is
measured or drawn through a family handle, every code point uses the first face
in the chain that has a glyph for it, so one run can mix several scripts and
icons.

```tigr
from daomaiui.text.font_registry import dui_font_family, dui_font_family_add_file
from daomaiui.kit.icon_font import dui_icon_font_load

res = "modules/tigr_daomaiui/daomaiui/resources/"
prop = dui_font_family("Proportional")
dui_font_family_add_file(prop, res + "fonts/be-vietnam-pro-regular.ttf")
dui_icon_font_load(res + "lucide.ttf")
```

TigrUI Regular supplies the default native text face; the example above is for
an explicitly configured family. Other text fonts remain optional **drop-in
slots**: add the files yourself, and a missing file is skipped (the call returns
`0`). Lucide (`resources/lucide.ttf`, ISC) is bundled for icons. Large CJK fonts
belong in a separate font module that registers its bytes with
`dui_font_family_add_bytes`.

## Font collections (.ttc)

A .ttc file (Microsoft YaHei, SimSun, ...) loads through dui_fonts_load_file like a .ttf: its first face is used. Faces with PostScript (CFF) outlines are still refused. Such fonts are large (YaHei is about 20 MB and takes about 160 MB of memory once loaded), so load one only when the text needs it and put it behind a Latin face in a family (dui_font_family, dui_font_family_add) as the fallback.

## Fractional TrueType sizes

Use sizes in units of 1/64 physical pixel when a label follows a proportional
layout. The TrueType renderer scales the outline to that size. Measure the
advance of a single-face run in the same units and round the final position.

```tigr
from daomaiui import dui_font_resize_64, dui_fonts_text_advance_64
from daomaiui.text.font_registry import dui_fonts_load_file
from daomaiui.text.labels import dui_font_handle

face = dui_fonts_load_file("C:\\Windows\\Fonts\\segoeui.ttf")
if face > 0:
    font = dui_font_resize_64(dui_font_handle(face, 10), 10 * 64 + 32)
    title = "Connected"
    # Center in a 200-pixel panel, then round the drawing origin.
    x = (200 * 64 - dui_fonts_text_advance_64(title, font) + 64) // 128
```

Pass the resulting `font` and `x` to `Ui.paint_text` during a frame.
Whole-pixel sizes use the existing font handles. Family measurement keeps
its whole-pixel fallback behavior.

For custom line layout, `dui_fonts_typographic_metrics(font)` returns the
single face's units per em, ascent, positive descent, and signed line gap.
Scale these design units at the chosen layout precision. Bitmap, family, and
unregistered handles return an empty list. `Ui.paint_text` still takes the
top of its line box in pixels. To paint at an explicit baseline, subtract
`dui_fonts_ascent(font)` from that baseline.

Set `UiStyle.text_coverage_boost` to increase the opacity of partially covered
TrueType glyph pixels on dark surfaces. The ViewPhone dark theme enables it.
The renderer uses the same font metrics and glyph cache for both settings.

Text up to 32 px (Latin, Greek and Cyrillic code points, in faces that have `x`
and `H`) is grid-fitted: the baseline, x-height, cap height and horizontal
strokes sit on whole pixel rows and vertical stems on pixel columns. Icon glyphs
(U+E000-U+F8FF of a face without `x` and `H`) are fitted the same way. Up to
12 px, faces lighter than semibold are also slightly darkened on light surfaces.
Advances and the quarter-pixel pen position do not change, so measured widths
are unaffected.

## Thai

There is no GPOS or GSUB shaping. A face that carries the Windows Thai variants
at U+F700-U+F71A has its marks substituted when text is measured and drawn: tone
marks sit low on a consonant and high above a vowel, marks move left of tall
ascenders and sara am splits around a tone. Add such a face (for example Tigr
Thai) to the font family; other faces draw the marks as they are.

## Icons

After `dui_icon_font_load`, draw an icon by its Lucide name with
`dui_icon_name(ui, "crown", cx, cy, 20, color)`, or pass a `DUI_LIC_*` or
`DK_ICON_*` id where a widget takes an icon.

## PNG images

This needs the `tigr_image` package (`daomai install tigr_image`).

```tigr
import fs
from daomaiui.core.context import Ui
from daomaiui.core.types import UiInput
from daomaiui.render.images import UiImages
from daomaiui.render.images_png import dui_image_load_png

ui = Ui()
inp = UiInput()
images = UiImages()
logo = 0
if fs.exists("logo.png"):
    logo = dui_image_load_png(images, "logo.png")   # id >= 1, or 0 if it cannot be decoded

ui.begin_frame(inp)
if logo != 0:
    ui.paint_image(logo, 0, 0, 64 * 256, 64 * 256, 0, 0xFFFFFFFF, 1)
ui.end_frame()
```

`dui_image_load_png` stops the program when the file cannot be opened, so check
that it exists first.

Draw lists with images need `dui_render_images`, or
`UiWindow.render_images_and_present` in a window.
