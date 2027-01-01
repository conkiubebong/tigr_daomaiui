#ifndef DAOMAIUI_MACOS_H
#define DAOMAIUI_MACOS_H

#include <stdint.h>

#define DM_MAC_EVENT_STRIDE 8
enum {
    DM_MAC_CLOSE = 1,
    DM_MAC_RESIZE = 2,
    DM_MAC_POINTER_MOVE = 3,
    DM_MAC_BUTTON_DOWN = 4,
    DM_MAC_BUTTON_UP = 5,
    DM_MAC_WHEEL = 6,
    DM_MAC_KEY_DOWN = 7,
    DM_MAC_KEY_UP = 8,
    DM_MAC_FOCUS = 9,
    DM_MAC_TEXT = 10
};

uint64_t dm_macos_open(const char *title, int32_t width, int32_t height);
void dm_macos_close(uint64_t handle);
int32_t dm_macos_poll(uint64_t handle, int32_t timeout_ms, int32_t *events, int32_t capacity);
int32_t dm_macos_present(uint64_t handle, const uint32_t *pixels, int32_t width, int32_t height);
int32_t dm_macos_present64(uint64_t handle, const int64_t *pixels, int32_t width, int32_t height);
int32_t dm_macos_set_title(uint64_t handle, const char *title);
int32_t dm_macos_width(uint64_t handle);
int32_t dm_macos_height(uint64_t handle);

#endif
