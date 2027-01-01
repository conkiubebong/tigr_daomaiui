#ifndef DAOMAIUI_X11_H
#define DAOMAIUI_X11_H

#include <stdint.h>

/* Fixed event records keep the Tigr boundary scalar-only. */
#define DM_X11_EVENT_STRIDE 8
enum {
    DM_X11_CLOSE = 1,
    DM_X11_RESIZE = 2,
    DM_X11_POINTER_MOVE = 3,
    DM_X11_BUTTON_DOWN = 4,
    DM_X11_BUTTON_UP = 5,
    DM_X11_WHEEL = 6,
    DM_X11_KEY_DOWN = 7,
    DM_X11_KEY_UP = 8,
    DM_X11_FOCUS = 9,
    DM_X11_TEXT = 10
};

/* Return an opaque scalar handle, or 0 when DISPLAY/X11 is unavailable. */
uint64_t dm_x11_open(const char *title, int32_t width, int32_t height);
void dm_x11_close(uint64_t handle);
int32_t dm_x11_poll(uint64_t handle, int32_t timeout_ms, int32_t *events, int32_t capacity);
int32_t dm_x11_present(uint64_t handle, const uint32_t *pixels, int32_t width, int32_t height);
int32_t dm_x11_present64(uint64_t handle, const int64_t *pixels, int32_t width, int32_t height);
int32_t dm_x11_set_title(uint64_t handle, const char *title);
int32_t dm_x11_width(uint64_t handle);
int32_t dm_x11_height(uint64_t handle);

#endif
