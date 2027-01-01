#include "daomaiui_x11.h"

#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <errno.h>
#include <poll.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct {
    Display *display;
    Window window;
    GC gc;
    XImage *image;
    Atom wm_delete;
    int32_t width;
    int32_t height;
    unsigned char *pixels;
} dm_x11_window;

static dm_x11_window *from_handle(uint64_t handle) {
    return (dm_x11_window *)(uintptr_t)handle;
}

static int32_t record_event(int32_t *events, int32_t capacity, int32_t count,
                            int32_t kind, int32_t a, int32_t b, int32_t c,
                            int32_t d) {
    if (events == NULL || count >= capacity) return count;
    int32_t *out = events + count * DM_X11_EVENT_STRIDE;
    out[0] = kind;
    out[1] = a;
    out[2] = b;
    out[3] = c;
    out[4] = d;
    out[5] = 0;
    out[6] = 0;
    out[7] = 0;
    return count + 1;
}

uint64_t dm_x11_open(const char *title, int32_t width, int32_t height) {
    if (width <= 0 || height <= 0) return 0;
    Display *display = XOpenDisplay(NULL);
    if (display == NULL) return 0;
    int screen = DefaultScreen(display);
    int depth = DefaultDepth(display, screen);
    Visual *visual = DefaultVisual(display, screen);
    if (depth != 24 && depth != 32) {
        XCloseDisplay(display);
        return 0;
    }
    dm_x11_window *state = calloc(1, sizeof(*state));
    if (state == NULL) {
        XCloseDisplay(display);
        return 0;
    }
    state->display = display;
    state->width = width;
    state->height = height;
    state->window = XCreateSimpleWindow(display, RootWindow(display, screen),
                                        0, 0, (unsigned)width, (unsigned)height,
                                        0, BlackPixel(display, screen),
                                        WhitePixel(display, screen));
    if (state->window == 0) {
        free(state);
        XCloseDisplay(display);
        return 0;
    }
    long mask = ExposureMask | StructureNotifyMask | PointerMotionMask |
                ButtonPressMask | ButtonReleaseMask | KeyPressMask |
                KeyReleaseMask | FocusChangeMask;
    XSelectInput(display, state->window, mask);
    state->wm_delete = XInternAtom(display, "WM_DELETE_WINDOW", False);
    XSetWMProtocols(display, state->window, &state->wm_delete, 1);
    XStoreName(display, state->window, title == NULL ? "DaoMaiUI" : title);
    state->gc = XCreateGC(display, state->window, 0, NULL);
    state->pixels = calloc((size_t)width * (size_t)height, 4);
    if (state->gc == NULL || state->pixels == NULL) {
        if (state->pixels != NULL) free(state->pixels);
        if (state->gc != NULL) XFreeGC(display, state->gc);
        XDestroyWindow(display, state->window);
        free(state);
        XCloseDisplay(display);
        return 0;
    }
    /* The DaoMaiUI framebuffer is 0xAARRGGBB. Little-endian X11 ZPixmap
       consumes B,G,R,X for the common 24/32-bit visual. */
    state->image = XCreateImage(display, visual, (unsigned)depth, ZPixmap, 0,
                                (char *)state->pixels, (unsigned)width,
                                (unsigned)height, 32, width * 4);
    if (state->image == NULL) {
        free(state->pixels);
        XFreeGC(display, state->gc);
        XDestroyWindow(display, state->window);
        free(state);
        XCloseDisplay(display);
        return 0;
    }
    XMapWindow(display, state->window);
    XFlush(display);
    return (uint64_t)(uintptr_t)state;
}

void dm_x11_close(uint64_t handle) {
    dm_x11_window *state = from_handle(handle);
    if (state == NULL) return;
    if (state->image != NULL) {
        state->image->data = NULL;
        XDestroyImage(state->image);
    }
    if (state->pixels != NULL) free(state->pixels);
    if (state->gc != NULL) XFreeGC(state->display, state->gc);
    if (state->window != 0) XDestroyWindow(state->display, state->window);
    XCloseDisplay(state->display);
    free(state);
}

int32_t dm_x11_poll(uint64_t handle, int32_t timeout_ms, int32_t *events, int32_t capacity) {
    dm_x11_window *state = from_handle(handle);
    if (state == NULL || events == NULL || capacity <= 0) return -1;
    int fd = ConnectionNumber(state->display);
    if (XPending(state->display) == 0 && timeout_ms != 0) {
        struct pollfd pfd = {fd, POLLIN, 0};
        int wait_ms = timeout_ms < 0 ? -1 : timeout_ms;
        while (poll(&pfd, 1, wait_ms) < 0 && errno == EINTR) {}
    }
    int32_t count = 0;
    while (XPending(state->display) > 0 && count < capacity) {
        XEvent event;
        XNextEvent(state->display, &event);
        switch (event.type) {
            case ClientMessage:
                if ((Atom)event.xclient.data.l[0] == state->wm_delete)
                    count = record_event(events, capacity, count, DM_X11_CLOSE, 0, 0, 0, 0);
                break;
            case ConfigureNotify:
                state->width = event.xconfigure.width;
                state->height = event.xconfigure.height;
                count = record_event(events, capacity, count, DM_X11_RESIZE,
                                     state->width, state->height, 0, 0);
                break;
            case MotionNotify:
                count = record_event(events, capacity, count, DM_X11_POINTER_MOVE,
                                     event.xmotion.x, event.xmotion.y, 0, 0);
                break;
            case ButtonPress:
            case ButtonRelease: {
                int32_t kind = event.type == ButtonPress ? DM_X11_BUTTON_DOWN : DM_X11_BUTTON_UP;
                if (event.xbutton.button >= Button4 && event.xbutton.button <= 7) {
                    if (event.type == ButtonPress) {
                        int32_t dx = event.xbutton.button == 6 ? 1 : event.xbutton.button == 7 ? -1 : 0;
                        int32_t dy = event.xbutton.button == Button4 ? 1 : event.xbutton.button == Button5 ? -1 : 0;
                        count = record_event(events, capacity, count, DM_X11_WHEEL,
                                             dx, dy, event.xbutton.state, event.xbutton.x);
                        int32_t *out = events + (count - 1) * DM_X11_EVENT_STRIDE;
                        out[5] = event.xbutton.y;
                        out[6] = 1; /* positioned wheel record */
                    }
                } else {
                    int32_t button = event.xbutton.button == Button3 ? 1 :
                                     (event.xbutton.button == Button2 ? 2 : 0);
                    count = record_event(events, capacity, count, kind, button,
                                         event.xbutton.x, event.xbutton.y, 0);
                }
                break;
            }
            case KeyPress:
                {
                    KeySym sym = XLookupKeysym(&event.xkey, 0);
                    count = record_event(events, capacity, count, DM_X11_KEY_DOWN,
                                         (int32_t)sym, event.xkey.state, 0, 0);
                    char text[8] = {0};
                    int text_len = XLookupString(&event.xkey, text,
                                                 (int)sizeof(text) - 1, NULL, NULL);
                    if (text_len == 1 && (unsigned char)text[0] >= 32 &&
                        (unsigned char)text[0] <= 126)
                        count = record_event(events, capacity, count, DM_X11_TEXT,
                                             (unsigned char)text[0], 0, 0, 0);
                }
                break;
            case KeyRelease:
                {
                    KeySym sym = XLookupKeysym(&event.xkey, 0);
                    count = record_event(events, capacity, count, DM_X11_KEY_UP,
                                         (int32_t)sym, event.xkey.state, 0, 0);
                }
                break;
            case FocusIn:
                count = record_event(events, capacity, count, DM_X11_FOCUS, 1, 0, 0, 0);
                break;
            case FocusOut:
                count = record_event(events, capacity, count, DM_X11_FOCUS, 0, 0, 0, 0);
                break;
            default:
                break;
        }
    }
    return count;
}

int32_t dm_x11_present(uint64_t handle, const uint32_t *pixels, int32_t width, int32_t height) {
    dm_x11_window *state = from_handle(handle);
    if (state == NULL || pixels == NULL || width != state->width || height != state->height)
        return -1;
    memcpy(state->pixels, pixels, (size_t)width * (size_t)height * 4);
    XPutImage(state->display, state->window, state->gc, state->image,
              0, 0, 0, 0, (unsigned)width, (unsigned)height);
    XFlush(state->display);
    return 0;
}

int32_t dm_x11_present64(uint64_t handle, const int64_t *pixels, int32_t width, int32_t height) {
    dm_x11_window *state = from_handle(handle);
    if (state == NULL || pixels == NULL || width != state->width || height != state->height)
        return -1;
    uint32_t *out = (uint32_t *)state->pixels;
    size_t count = (size_t)width * (size_t)height;
    for (size_t i = 0; i < count; i++) out[i] = (uint32_t)pixels[i];
    XPutImage(state->display, state->window, state->gc, state->image,
              0, 0, 0, 0, (unsigned)width, (unsigned)height);
    XFlush(state->display);
    return 0;
}

int32_t dm_x11_set_title(uint64_t handle, const char *title) {
    dm_x11_window *state = from_handle(handle);
    if (state == NULL || title == NULL) return -1;
    XStoreName(state->display, state->window, title);
    XFlush(state->display);
    return 0;
}

int32_t dm_x11_width(uint64_t handle) {
    dm_x11_window *state = from_handle(handle);
    return state == NULL ? 0 : state->width;
}

int32_t dm_x11_height(uint64_t handle) {
    dm_x11_window *state = from_handle(handle);
    return state == NULL ? 0 : state->height;
}
