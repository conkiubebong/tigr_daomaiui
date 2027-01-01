# DaoMaiUI Linux X11 shim

This is the first native Linux window slice. It deliberately keeps the Tigr
boundary scalar-only: X11 handles are opaque `uint64_t` values, input is a
bounded fixed-width integer event buffer, and the framebuffer is passed as the
existing `0xAARRGGBB` pixel array: a Tigr `list[int]`, so 64 bits per pixel
(`dm_x11_present64`; `dm_x11_present` is for C callers with 32-bit pixels).

The shim does not claim Wayland, clipboard, IME or accessibility support yet.
It forwards bounded X11 key symbols and printable ASCII text; full compose and
IME handling remain outside this first backend.
Callers must fall back to the headless framebuffer when `DISPLAY` is absent or
`libX11.so.6` cannot open a display.

Build on Linux:

```sh
cc -std=c11 -Wall -Wextra -Werror -fPIC -shared \
  -I native/linux-x11 native/linux-x11/daomaiui_x11.c \
  -lX11 -o libdaomaiui_x11.so
```

The Tigr wrapper and DaoMaiVM Linux Manager integration are intentionally a
separate wave after this ABI/ownership slice is validated.
