# `daomaiui.text` API

Each heading is a dotted import path. Import a top-level function with `from <path> import <function>`. Entries written as `Class.method` use an instance of that class. [All packages](README.md)

## `daomaiui.text.edit_buffer`

- `dui_te_clean(s: str) -> str` — Text as a single-line field accepts it: line breaks and tabs become a space, other control characters (below 32, and 127) are dropped.
- `dui_te_is_word_cp(cp: int) -> bool` — True for code points that belong to a word for Ctrl+Left/Right: ASCII letters, digits and '_', and everything outside ASCII (so accented Vietnamese letters never split a word).
- `dui_te_prev_word(text: str, i: int) -> int` — Caret stop at the start of the word before position `i`.
- `dui_te_next_word(text: str, i: int) -> int` — Caret stop at the end of the word after position `i`.
- `UiTextEdit.focus(owner: int, text: str, select_all: bool)` — Start editing `text` for widget `owner`. The caret goes to the end; `select_all` selects everything (keyboard focus), else nothing.
- `UiTextEdit.blur()` — Stop editing (the field lost focus).
- `UiTextEdit.sync(text: str)` — The application passed `text` as the field's value this frame. If it differs from what the editor holds (the application changed it), adopt it, keep the caret in range and drop the undo history.
- `UiTextEdit.begin_batch()` — Clear the output flags before feeding one frame's events.
- `UiTextEdit.has_selection() -> bool` — Return whether cursor and selection anchor differ.
- `UiTextEdit.sel_start() -> int` — Return the lower selection offset.
- `UiTextEdit.sel_end() -> int` — Return the upper selection offset.
- `UiTextEdit.selected_text() -> str` — Return the selected text.
- `UiTextEdit.set_cursor(pos: int, extend: bool)` — Move the caret to `pos` (clamped). `extend` keeps the anchor, so the selection grows or shrinks (Shift+arrow, mouse drag).
- `UiTextEdit.select_all()` — Select the entire buffer.
- `UiTextEdit.select_word(pos: int)` — Select the word at caret stop `pos` (a double click): the run of word code points (`dui_te_is_word_cp`) that contains the code point after `pos`, else the one that ends at `pos`; when neither side is a word, the single code point after `pos` (before it at the end). The anchor goes to the start, the caret to the end.
- `UiTextEdit.keep_visible(caret_px: int, total_px: int, view_px: int)` — Adjust `scroll_px` so the caret (at `caret_px` from the start of the text, whose full advance is `total_px`) lies inside a view `view_px` wide, without leaving empty space after the text.
- `UiTextEdit.insert(s: str)` — Insert `s` at the caret, replacing the selection. `s` is cleaned with `dui_te_clean`; with `max_len` set, the part that does not fit is dropped.
- `UiTextEdit.text_input(s: str)` — Committed text from the keyboard, an IME or a paste.
- `UiTextEdit.delete_selection() -> bool` — Delete the selected text. Returns False if nothing was selected.
- `UiTextEdit.backspace(word: bool)` — Delete the selection, else the code point (or word) before the caret.
- `UiTextEdit.delete_forward(word: bool)` — Delete the selection, else the code point (or word) after the caret.
- `UiTextEdit.copy()` — Request a clipboard copy of the selection (nothing if empty).
- `UiTextEdit.cut()` — Copy and delete the selection if present.
- `UiTextEdit.paste()` — Ask for the clipboard; the back end delivers it as text input.
- `UiTextEdit.undo()` — Restore the previous editing state.
- `UiTextEdit.redo()` — Reapply the most recent undone edit.
- `UiTextEdit.checkpoint()` — Save the current text, selection and undo position for rollback.
- `UiTextEdit.rollback()` — Restore the saved checkpoint and discard later undo records.
- `UiTextEdit.set_text_undoable(text: str, cursor: int)` — Replace the whole text as one undo step (masked fields edit position by position, outside `insert`). Caret at `cursor`, no selection.
- `UiTextEdit.set_selection(anchor: int, cursor: int)` — Select [anchor, cursor) (clamped); the caret is at `cursor` (inline completion selects the completed suffix).
- `UiTextEdit.key(key: int, mods: int) -> bool` — Apply one key-down event (`DUI_KEY_*` or an upper-case ASCII letter, with `DUI_MOD_*` bits). Returns True if the key was used. Left/Right (Ctrl: by word), Home/End (also Up/Down), Shift extends the selection, Backspace/Delete (Ctrl: by word), Ctrl+A/C/X/V/Z/Y, Shift+Ctrl+Z = redo, Shift+Delete = cut, Enter = submit, Escape = cancel. Cmd counts as Ctrl.

## `daomaiui.text.font_bitmap`

- `dui_font5x7_columns() -> list[int]` — Return the column masks for the built-in 5×7 bitmap font.

## `daomaiui.text.font_pixel`

- `dui_font_pixel_face_load_file(font_id: int, size_px: int, path: str) -> bool` - Draw face `font_id` with the .ttf at `path` whenever its size is exactly `size_px` physical pixels; code points it lacks stay with the base face.
- `dui_font_pixel_face_load_bytes(font_id: int, size_px: int, data: list[int]) -> bool` - The same from font bytes.
- `dui_font_pixel_face_has(font_id: int, size_px: int) -> bool` - Whether that face has a pixel face for that size.

## `daomaiui.text.font_registry`

- `dui_fonts_load_file(path: str) -> int` — Load a .ttf file and register it. Returns its font id (1..), or 0 when the file is missing, is not a usable TrueType font, or the registry is full. Loading the same path again returns the id it already has.
- `dui_fonts_load_bytes(data: list[int]) -> int` — Register a face from font bytes (copied). Returns its font id or 0.
- `dui_fonts_count() -> int` — Number of registered faces; valid font ids are 1..count.
- `dui_fonts_has(font_id: int) -> bool` — Return whether a font ID is in the current registry.
- `dui_fonts_size_px(font_pt: int, scale_permille: int) -> int` — Pixels per em for a text size in typographic points (1/72 inch) at the given DPI scale (1000 = 96 dpi): pt * scale * 96 / (72 * 1000), rounded, at least 1.
- `dui_fonts_handle(font_id: int, font_pt: int, scale_permille: int) -> int` — Font handle `(font_id << 16) | size_px` for a registered face.
- `dui_default_pixel_faces_set(on: bool) -> None` — Use or skip the pixel faces that come with the default font (used unless switched off). Call before the first frame.
- `dui_fonts_text_advance(s: str, font: int) -> int` — Advance of a single-line run in whole pixels: the caret position after `s`, and the width the run occupies.
- `dui_fonts_text_advance_64(s: str, font: int) -> int` — Advance in units of 1/64 physical pixel. Use this to align a TrueType text run before rounding its position. Families retain their whole-pixel measurement behavior.
- `dui_fonts_ascent(font: int) -> int` — Pixels from the top of a line box to the baseline.
- `dui_fonts_descent(font: int) -> int` — Pixels from the baseline to the bottom of a line box (positive).
- `dui_fonts_center_offset_fx(font: int) -> int` — Offset in 24.8 pixels from a registered face's typographic center to its draw origin.
- `dui_fonts_text_height(font: int) -> int` — Height of a one-line run's box: ascent + descent.
- `dui_fonts_line_height(font: int) -> int` — Baseline-to-baseline distance: ascent + descent + line gap.
- `dui_fonts_text_index_at(s: str, font: int, x: int) -> int` — Caret stop (code-point index, 0..len(s)) nearest to pixel offset `x` from the start of the run.
- `dui_fonts_text_fit(s: str, font: int, max_w: int) -> int` — How many leading code points of `s` fit in `max_w` pixels.
- `dui_fonts_draw_text(pix: list[int], pw: int, ph: int, cx0: int, cy0: int, cx1: int, cy1: int, x: int, y: int, s: str, font: int, color: int) -> int` — Draw a single-line run whose line box has its top-left at (x, y) into a `pw` x `ph` pixel buffer (0xAARRGGBB, row-major), clipped to [cx0, cx1) x [cy0, cy1). Returns the advance in pixels, or -1 when the handle's font id is not registered (nothing is drawn).

## `daomaiui.text.glyph_cache`

- `dui_face_load_file(path: str) -> DuiFace` — Load a .ttf file as a face. Check `dui_face_ok` / `.font.err`.
- `dui_face_load(data: list[int]) -> DuiFace` — Load a face from font bytes (copied). Check `dui_face_ok`.
- `dui_face_ok(fc: DuiFace) -> bool` — Return whether the face’s font loaded successfully.
- `dui_face_ascent(fc: DuiFace, px: int) -> int` — Pixels from the top of a line to the baseline at size `px` (pixels per em), rounded up.
- `dui_face_descent(fc: DuiFace, px: int) -> int` — Pixels from the baseline to the bottom of a line (positive).
- `dui_face_line_height(fc: DuiFace, px: int) -> int` — Baseline-to-baseline distance: ascent + descent + line gap.
- `dui_glyph_get(fc: DuiFace, gid: int, px: int) -> int` — Cache entry index for glyph `gid` at `px` pixels per em, rasterizing it on a miss. The index is valid until the next call that misses (a miss may drop the whole cache); read the entry through the `dui_glyph_*` accessors or the `e_*` columns of the face. Returns -1 when the face is in an error state.
- `dui_glyph_width(fc: DuiFace, e: int) -> int` — Return the cached glyph width.
- `dui_glyph_height(fc: DuiFace, e: int) -> int` — Return the cached glyph height.
- `dui_glyph_left(fc: DuiFace, e: int) -> int` — Return the cached glyph’s left bearing.
- `dui_glyph_top(fc: DuiFace, e: int) -> int` — Return the cached glyph’s top bearing.
- `dui_glyph_advance_fx(fc: DuiFace, e: int) -> int` — Return the cached glyph’s fixed-point advance.
- `dui_glyph_coverage(fc: DuiFace, e: int, x: int, y: int) -> int` — Coverage 0..255 of pixel (x, y) of a cached bitmap; 0 outside it.
- `dui_glyph_coverage_sum(fc: DuiFace, e: int) -> int` — Sum the glyph’s cached coverage samples.
- `dui_glyph_measure_text_fx(fc: DuiFace, s: str, px: int) -> int` — Advance of a single-line run in 26.6 pixels: glyph advances plus pair kerning. Reads only hmtx/kern; it never rasterizes.
- `dui_glyph_measure_text(fc: DuiFace, s: str, px: int) -> int` — Advance width of a single-line run in whole pixels (rounded). This is the value `dui_glyph_draw_text` returns for the same arguments.
- `dui_glyph_draw_text(fc: DuiFace, pix: list[int], pw: int, ph: int, cx0: int, cy0: int, cx1: int, cy1: int, x: int, baseline: int, s: str, px: int, color: int) -> int` — Draw a single-line run into a framebuffer and return its advance in pixels. `pix` is `pw` x `ph` pixels, one int each, 0xAARRGGBB, row-major (the layout of `UiFramebuffer.pix`). [cx0, cx1) x [cy0, cy1) is the clip rectangle. The pen starts at x; `baseline` is the y of the baseline, which lies on the boundary between pixel rows `baseline - 1` and `baseline` (a flat-bottomed letter's last inked row is `baseline - 1`). A line whose top is at `y` uses `baseline = y + dui_face_ascent(fc, px)`. `px` is pixels per em; `color` is 0xAARRGGBB, its alpha scales the coverage. One glyph per code point in string order, pair kerning from `kern`, code points without a glyph draw the font's .notdef box.

## `daomaiui.text.font_size`

- `dui_font_resize_64(font: int, size_64: int) -> int` — Resize an existing face or family handle in units of 1/64 physical pixel. Face and family sizes are clamped to 1–1024 pixels. Whole sizes keep their existing handles.
- `dui_font_size_64(font: int) -> int` — Read the size of a font handle in units of 1/64 physical pixel.

## `daomaiui.text.labels`

- `dui_hash_str(seed: int, s: str) -> int` — 32-bit FNV-1a of the code points of `s`, chained on `seed` (the parent scope's id). Never returns 0.
- `dui_hash_int(seed: int, n: int) -> int` — Hash an integer into a widget ID using the supplied seed.
- `dui_label_text(label: str) -> str` — The visible part of a label: everything before the first `##`.
- `dui_label_id_part(label: str) -> str` — The part of a label that is hashed into the widget id. "Save" -> "Save" (text is the id) "Save##row3" -> "Save##row3" (same text, different id) "Count 7###cnt" -> "cnt" (text may change, id stays)
- `dui_font_handle(font_id: int, size_px: int) -> int` — Pack the font ID and pixel size into a font handle.
- `dui_font_id(font: int) -> int` — Extract the font ID from a handle.
- `dui_font_size_px(font: int) -> int` — Extract the integer portion of the pixel size from a handle.
- `dui_builtin_scale(font: int) -> int` — Integer pixel scale k of a built-in font handle (size_px = 8 k).
- `dui_builtin_font(font_pt: int, scale_permille: int) -> int` — Built-in font handle nearest to `font_pt` points at the given scale.
- `dui_font_select(font_id: int, font_pt: int, scale_permille: int) -> int` — Font handle for widget text: font `font_id` at `font_pt` points and the given DPI scale. Id 0, or an id that is not registered, gives the built-in bitmap font (whose size is the nearest multiple of 8 px to `font_pt` PIXELS at 100 %). A TrueType face takes `font_pt` as typographic points: size_px = font_pt * scale * 96 / (72 * 1000).
- `dui_text_width(s: str, font: int) -> int` — Width in pixels of a single-line run. Built-in font: every code point is one cell, without the gap after the last glyph. TrueType: the run's advance (no shaping, no combining marks).
- `dui_text_height(font: int) -> int` — Height of a one-line run's box. Built-in font: the glyph height. TrueType: ascent + descent; the baseline is `ascent` below the top.
- `dui_text_line_height(font: int) -> int` — Distance from the top of one line of a multi-line block to the top of the next.
- `dui_text_advance(s: str, font: int) -> int` — Pen advance of a single-line run: where the next glyph would start, relative to the start of the run. This is the caret position after `s` (for the built-in font, unlike `dui_text_width`, it includes the gap after the last glyph).
- `dui_text_index_at(s: str, font: int, x: int) -> int` — Caret stop (code-point index, 0..len(s)) nearest to pixel offset `x` from the start of the run. Used to place the caret with the pointer.
- `dui_text_fit(s: str, font: int, max_w: int) -> int` — How many leading code points of `s` fit in `max_w` pixels (`dui_text_width(s[0:n], font) <= max_w` for the n returned).

## `daomaiui.text.layout`

- `dui_text_align_x(x: int, box_w: int, line_w: int, align: int) -> int` — Left edge of a line `line_w` wide placed in a box `box_w` wide that starts at `x`, for `DUI_ALIGN_LEFT / CENTER / RIGHT`. A line wider than the box is always left-aligned (its start stays visible).
- `dui_text_split_lines(s: str) -> list[str]` — `s` split at "\n" ("\r" dropped). Always at least one element.
- `dui_text_wrap(s: str, font: int, max_w: int) -> list[str]` — `s` broken into lines no wider than `max_w` pixels in `font` (see the rules at the top of this file). Always at least one line. A line can be wider than `max_w` only when a single code point is.
- `dui_text_block_width(lines: list[str], font: int) -> int` — Width of the widest line.
- `dui_text_ellipsis(s: str, font: int, max_w: int) -> str` — `s` if it fits in `max_w` pixels, else its longest prefix (trailing spaces removed) followed by "..." that does. When not even the dots fit, as many dots as do (possibly none).

## `daomaiui.text.true_type`

- `dui_ttf_load(data: list[int]) -> TtfFont` — Parse a font from bytes (one int 0..255 per byte). The bytes are copied; the caller keeps `data`. Check `.err` on the result.
- `dui_ttf_load_file(path: str) -> TtfFont` — Read and parse a .ttf file. A missing file gives err TTF_ERR_NO_FILE (no trap). The bytes are not copied.
- `dui_ttf_error_text(err: int) -> str` — Convert a TrueType error code to diagnostic text.
- `dui_ttf_glyph_index(f: TtfFont, cp: int) -> int` — Glyph index for a Unicode code point; 0 (.notdef) when the font has no glyph for it or the font is in an error state.
- `dui_ttf_advance(f: TtfFont, gid: int) -> int` — Advance width of a glyph in font units.
- `dui_ttf_left_bearing(f: TtfFont, gid: int) -> int` — Left side bearing of a glyph in font units.
- `dui_ttf_kern(f: TtfFont, left: int, right: int) -> int` — Kerning adjustment in font units between two glyph indices (usually negative or 0), from the `kern` table. 0 when the font has none.
- `dui_ttf_text_advance(f: TtfFont, s: str) -> int` — Advance of a single-line run in font units: the sum of the glyph advances plus pair kerning. One glyph per code point (no shaping).
- `dui_ttf_outline(f: TtfFont, gid: int, out: TtfOutline) -> bool` — Replace `out` with the outline of glyph `gid` in font units. Returns True on success; an empty glyph (space) succeeds with zero points. Returns False, leaving `out` empty, when the font is in an error state, `gid` is out of range, or the glyph data is malformed.
- `dui_ttf_contour_count(out: TtfOutline) -> int` — Return how many contours the outline contains.
- `dui_ttf_point_count(out: TtfOutline) -> int` — Return how many points the outline contains.

## `daomaiui.text.font_registry` (multi-font families)

- `dui_fonts_load_file(path: str) -> int` / `dui_fonts_load_bytes(data: list[int]) -> int` — register a TrueType face; returns its face id (1..`DUI_FONTS_MAX`, currently 192) or 0 when loading fails or the registry is full. Loading the same file path again reuses its id.
- `dui_font_family(name: str) -> int` — family id for `name` (created empty if new). Predefined: `DUI_FAMILY_PROPORTIONAL`, `DUI_FAMILY_MONOSPACE`, `DUI_FAMILY_ICON`.
- `dui_font_family_add(family_id: int, font_id: int) -> bool` — append a face to a family's fallback chain (priority order).
- `dui_font_family_add_file(family_id: int, path: str) -> int` — load and append in one call (missing file → 0, skipped).
- `dui_font_family_add_bytes(family_id: int, data: list[int]) -> int` — register bytes and append (how an add-on font module joins a family).
- `dui_font_family_pick(family_id: int, cp: int) -> int` — the face chosen for a code point.
- `dui_font_family_handle(family_id: int, size_px: int) -> int` / `dui_font_family_select(family_id: int, font_pt: int, scale_permille: int) -> int` — a text handle selecting a family; accepted by every `dui_text_*` metric and `paint_text`, resolving fallback per code point.
- `dui_font_family_len`, `dui_font_family_at`, `dui_font_family_by_name`, `dui_font_family_name`, `dui_font_family_count`, `dui_font_is_family` — inspection.
