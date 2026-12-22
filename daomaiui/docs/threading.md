# Threads and DaoMaiUI

**One thread owns the UI. Every other thread talks to it through the command queue.**

DaoMaiUI is not thread-safe, and in Tigr it cannot be made so by locking a
few calls: lists, strings and class instances use plain (non-atomic)
reference counts (`docs/ffi.md`, "What is and is not thread-safe"), and the
library keeps process-wide state (`_DSS` the style-sheet engine, `_DFX` the
effects stack, `_DIN_STRS` line-edit text, the font and glyph caches,
`_DUI_W32` the window). A second thread that touches a `Ui`, a `UiInput`, a
`UiOutput`, a `WebStateStore`, a widget model or any of those globals can
corrupt the heap or crash. Measured: sharing a `UiInput` or `WebStateStore`
between threads crashed or corrupted in every run at 8, 32 and 128 threads;
even a private `Ui` per thread crashed once a styled widget was drawn,
because they share `_DSS`.

## What a worker thread may do

Workers hold two integers, never an object, and call one function:

```
from daomaiui.platform.win32 import UiWindow
from daomaiui.platform.win32_threads import dui_post_command, dui_post_repaint
from daomaiui.platform.cmd_queue import DUI_CMDQ_USER, DUI_CMDQ_TEXT_CP
from daomaiui.core.types import DUI_EV_KEY_DOWN

win = UiWindow()
win.open("app", 800, 600)
q = win.command_queue()          # UI thread: read both before starting workers
hwnd = win.hwnd()
# ... spawn workers that capture q and hwnd (plain integers) ...

# worker, any number of them, any time:
dui_post_command(q, hwnd, DUI_EV_KEY_DOWN, 65, 0, 0)    # an input event
dui_post_command(q, hwnd, DUI_CMDQ_TEXT_CP, 233, 0, 0)  # committed text, one code point
dui_post_command(q, hwnd, DUI_CMDQ_USER + 1, job, result, 0)  # your own command
dui_post_repaint(q, hwnd)                                # just run a frame
```

A command is four integers `(kind, a, b, c)`:

* `kind` below `DUI_CMDQ_USER` (1000): a contract event (`DUI_EV_*`, see
  `core/types_input.tg`) or `DUI_CMDQ_TEXT_CP` / `DUI_CMDQ_REPAINT`. `poll` moves it
  into the `UiInput` of the frame, in order, and returns so a frame runs.
* `kind` `DUI_CMDQ_USER` and above: yours. `poll` returns as soon as one is
  at the head of the queue and delivers nothing behind it until the UI thread
  took it with `win.take_command(out)` (`out` = `[kind, a, b, c]`). Call it in
  a loop once per frame. Put results in your own state on the UI thread; for
  anything bigger than three integers, keep the data in raw memory
  (`mem.alloc`) or a per-job table that the UI thread owns, and send its index.

```
while win.poll(inp, ui.out.repaint_after_ms):
    cmd: list[int] = []
    while win.take_command(cmd):
        apply_result(cmd[1], cmd[2], cmd[3])      # UI thread: free to touch anything
    ui.begin_frame(inp)
    ...
```

Guarantees (tests: `tests/test_win32_cmd_queue.tg`, `tests/stress/s8_window_workers.tg`):

* Many producers, one consumer. Every accepted command is delivered exactly
  once and in per-producer order. 20 runs each of 8, 32 and 128 workers sending
  1000, 1000 and 500 commands: 8000, 32000 and 64000 commands, all delivered
  correctly, no hang.
* `dui_post_command` never blocks. It returns `False` when the queue (4096
  commands) is full or the window is closed; the command was not queued, so
  retry, drop or back off.
* One wake-up message covers a burst, so many workers do not flood the OS
  message queue (a raw `PostMessageW` per command did: it stopped delivering
  after about 10000 queued messages and, in a test with 24 workers, trapped).
* After `win.close()` every push returns `False` but the queue memory stays
  valid. Join the workers, then call `win.release_queue()`.

## What stays on the UI thread

Everything else. In particular `UiWindow.post`, `post_mouse`, `post_wheel`
and `post_after` (they build managed lists or use a single unlocked slot;
`post_after` keeps one pending message), `Ui`, `UiInput`, `UiOutput`,
`WebStateStore`, `WebMcpBridge`, `UiDebugServer`, widget models and the
effects, style-sheet and font globals.

`dui_post_raw(hwnd, msg, wp, lp)` posts a raw Win32 message from any thread;
the OS queue (about 10000 messages shared with the user's input) is the only
buffer and a full queue drops silently: prefer `dui_post_command`.

## Servers

* `UiDebugServer` is polled from the UI thread (bounded work per frame, at
  most 8 clients). It has no cross-thread state; keep it that way.
* `WebMcpBridge.serve_once` blocks in `accept()` and in the handshake (5 s
  deadline per client), so it must not run on the UI thread. Run the bridge,
  and its own `WebStateStore`, on one dedicated thread that owns them, and
  hand requests to the UI thread with `dui_post_command`.

## Limits and what is not covered

* Windows x64 only (Tigr threads and atomics are native there). The queue is
  plain `mem.atomic_*` and portable in principle; the window wake-up is
  Win32.
* One UI thread per process: `_DSS`, `_DFX`, `_DIN_STRS`, `_DK_CARDS`,
  `_DDL_STACK`, the font and glyph caches and `UiWindow` are process-wide.
  Running a separate `Ui` on a second thread is not supported until that
  state moves into the `Ui`.
* Text is sent one code point per command.