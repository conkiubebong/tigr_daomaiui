# DaoMaiUI bundled fonts and drop-in slots

DaoMaiUI owns the multi-font **mechanism** (named families + per-code-point
fallback chain, see `daomaiui/text/font_registry.tg`). It bundles the small
scripts; large scripts (CJK) are separate installable font modules. Keep each
font's license file beside it.

## Bundled now

| File | Script coverage | License |
| --- | --- | --- |
| `TigrUI-Regular.ttf` | Default native UI text face: Tigr Sans Regular from `tigr_fonts` | MIT (`LICENSE-TigrUI.txt`) |
| `TigrUI-Semibold.ttf` | Default semibold text: Tigr Sans Semibold | MIT (`LICENSE-TigrUI.txt`) |
| `../lucide.ttf` | Lucide icon glyphs (PUA U+E0xx..U+E5xx) | ISC (`../LICENSE-lucide`) |

In a native program (a window back end, or `daomaiui.text.font_default_file`
imported) a new `UiStyle` registers both faces: Regular for text, Semibold for
semibold text. Once an app picks another text face, that face is used for both;
`set_fonts_px(regular, semibold, size)` picks an explicit pair.
If the file is missing or cannot be loaded, text uses the built-in bitmap font.
An app can override the face with `ui.style.set_font(font_id, size_pt)` after
loading `font_id` with `dui_fonts_load_file(path)`; passing id `0` selects the
bitmap font. The optional drop-ins below are for explicit font families or
other faces; they are not required for the default native style.

### Hinting

Small text is grid-fitted. The default Tigr Sans faces, loaded by
`font_default_file`, keep the shape of their accents (an accent only moves to a
whole pixel row). Every other face, including one an app loads itself, has its
accents fitted together with the letter.

### Pixel faces

A face drawn for one pixel size stands in for the default face at exactly that
size, counted in physical pixels after DPI scaling.

| File in this directory | Replaces | Size |
| --- | --- | --- |
| `TigrSans-12.ttf`, `TigrSans-13.ttf`, `TigrSans-14.ttf` | Regular | 12, 13, 14 px |
| `TigrSansSemibold-13.ttf`, `TigrSansSemibold-14.ttf` | Semibold | 13, 14 px |

Semibold 12 px stays with the vector face: its pixel drawing is 14% wider. The
files come from `TigrFontsEdit` (MIT, `LICENSE-TigrUI.txt`; 100 units per
pixel, whole-pixel advances). A default pixel face is read the first time its
size is measured or drawn, so an app that sets its own font never loads it.
`dui_default_pixel_faces_set(False)` from `daomaiui.text.font_registry`, called
before the first frame, switches them off. A `TigrSansSemibold-12.ttf` added
beside them is picked up too.

Each file is optional. A code point the pixel face lacks is drawn
with the vector face, other sizes (13.5 px included) always use the vector face,
line metrics stay those of the vector face, and pixel faces are not
grid-fitted. Any other face gets the same treatment through
`dui_font_pixel_face_load_file(font_id, size_px, path)` (or `_load_bytes`)
from `daomaiui.text.font_pixel`.

Keep the `TigrUI-*.ttf` files, the `TigrSans*-<px>.ttf` files and
`LICENSE-TigrUI.txt` together when packaging.
The native loader checks these font locations relative to the working
directory:

| App layout | Font path |
| --- | --- |
| Installed module | `modules/tigr_daomaiui/daomaiui/resources/fonts/TigrUI-Regular.ttf` |
| Source checkout or standalone app | `daomaiui/resources/fonts/TigrUI-Regular.ttf` |

A WASM host passes its own fonts to the page; copy these two there to get the
same default.

Copy the fonts into one of these layouts in a distributed native app so the
default remains available after leaving the source tree.

## Drop-in slots (coordinator to supply the .ttf — do NOT fake these)

Place a file here with its license, then add it explicitly with
`dui_font_family_add_file(DUI_FAMILY_PROPORTIONAL, path)` (missing files are
skipped).

| Expected file | Script(s) | Where it plugs in | Source (OFL) |
| --- | --- | --- | --- |
| `be-vietnam-pro-regular.ttf` (or `noto-sans-regular.ttf`) | Latin + Vietnamese + Portuguese (Latin Extended) | Optional Proportional face | Be Vietnam Pro / Noto Sans |
| `be-vietnam-pro-semibold.ttf` | Latin/vi/pt semibold | register as a separate face for `style.font_bold_id` / a "ProportionalBold" family | Be Vietnam Pro |
| `noto-sans-thai-regular.ttf` | Thai | Proportional fallback (after Latin) | Noto Sans Thai |
| `noto-emoji-regular.ttf` (or an emoji subset) | Emoji | Proportional fallback (after Thai) | Noto Emoji |
| `noto-sans-mono-regular.ttf` | Latin monospace | Monospace[0] | Noto Sans Mono |

The Lucide icon font is appended to the Proportional chain automatically by
`dui_icon_font_load`, so icon code points mixed into a text run resolve even
without the other drop-ins.

## CJK is a SEPARATE module (do not bundle here)

Noto Sans CJK is ~10-16 MB per weight; bundling it would bloat the core kit.
Ship it as an add-on font module (e.g. `tigr_fonts_noto_cjk`) that an app
installs only when it needs Chinese / Japanese / Korean. The add-on registers
its face into a DaoMaiUI family **at runtime through the public API**, so the
fallback chain behaves identically whether a face lives in the core kit or in an
add-on:

```tigr
from daomaiui.text.font_registry import dui_font_family, dui_font_family_add_bytes
# the add-on module exposes its font bytes:
from noto_cjk import noto_sans_cjk_bytes

fam = dui_font_family("Proportional")
dui_font_family_add_bytes(fam, noto_sans_cjk_bytes())   # appended as a fallback
```

## Building an optional Proportional chain in an app

```tigr
from daomaiui.text.font_registry import dui_font_family, dui_font_family_add_file
from daomaiui.kit.icon_font import dui_icon_font_load

res = "modules/tigr_daomaiui/daomaiui/resources/"
prop = dui_font_family("Proportional")
dui_font_family_add_file(prop, res + "fonts/be-vietnam-pro-regular.ttf")  # Latin+vi+pt
dui_font_family_add_file(prop, res + "fonts/noto-sans-thai-regular.ttf")  # Thai
dui_font_family_add_file(prop, res + "fonts/noto-emoji-regular.ttf")      # emoji
dui_icon_font_load(res + "lucide.ttf")                                    # icons (also joins Proportional)
# CJK (optional add-on): dui_font_family_add_bytes(prop, noto_sans_cjk_bytes())
```

Each `..._add_file` that finds no file returns 0 and is skipped, so an app ships
only the scripts it needs.
