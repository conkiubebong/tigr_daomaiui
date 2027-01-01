#import "daomaiui_macos.h"

#import <Cocoa/Cocoa.h>
#import <CoreGraphics/CoreGraphics.h>
#include <stdlib.h>
#include <string.h>

typedef struct dm_macos_window dm_macos_window;

@interface DMView : NSView
@property(nonatomic, assign) dm_macos_window *state;
@end

@interface DMDelegate : NSObject <NSWindowDelegate>
@property(nonatomic, assign) dm_macos_window *state;
@end

struct dm_macos_window {
    NSWindow *window;
    DMView *view;
    DMDelegate *delegate;
    int32_t width;
    int32_t height;
    uint32_t *pixels;
    BOOL should_close;
};

static dm_macos_window *from_handle(uint64_t handle) {
    return (dm_macos_window *)(uintptr_t)handle;
}

static int32_t record_event(int32_t *events, int32_t capacity, int32_t count,
                            int32_t kind, int32_t a, int32_t b, int32_t c,
                            int32_t d) {
    if (events == NULL || count >= capacity) return count;
    int32_t *out = events + count * DM_MAC_EVENT_STRIDE;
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

static void point_for_event(dm_macos_window *state, NSEvent *event,
                            int32_t *x, int32_t *y) {
    NSPoint point = [state->view convertPoint:[event locationInWindow] fromView:nil];
    *x = (int32_t)point.x;
    *y = state->height - (int32_t)point.y;
}

@implementation DMView
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    dm_macos_window *state = self.state;
    if (state == NULL || state->pixels == NULL) return;
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGDataProviderRef provider = CGDataProviderCreateWithData(NULL, state->pixels,
                                                               (size_t)state->width * (size_t)state->height * 4, NULL);
    CGImageRef image = CGImageCreate((size_t)state->width, (size_t)state->height,
                                     8, 32, (size_t)state->width * 4, space,
                                     kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little,
                                     provider, NULL, false, kCGRenderingIntentDefault);
    CGContextRef context = [[NSGraphicsContext currentContext] CGContext];
    if (image != NULL && context != NULL) {
        CGContextDrawImage(context, CGRectMake(0, 0, state->width, state->height), image);
    }
    if (image != NULL) CGImageRelease(image);
    if (provider != NULL) CGDataProviderRelease(provider);
    if (space != NULL) CGColorSpaceRelease(space);
}
@end

@implementation DMDelegate
- (BOOL)windowShouldClose:(id)sender {
    (void)sender;
    if (self.state != NULL) self.state->should_close = YES;
    return NO;
}
- (void)windowDidResize:(NSNotification *)notification {
    (void)notification;
    if (self.state == NULL) return;
    NSRect frame = [self.state->view bounds];
    self.state->width = (int32_t)frame.size.width;
    self.state->height = (int32_t)frame.size.height;
}
@end

uint64_t dm_macos_open(const char *title, int32_t width, int32_t height) {
    if (width <= 0 || height <= 0) return 0;
    @autoreleasepool {
        NSApplication *application = [NSApplication sharedApplication];
        [application setActivationPolicy:NSApplicationActivationPolicyRegular];
        dm_macos_window *state = calloc(1, sizeof(*state));
        if (state == NULL) return 0;
        state->width = width;
        state->height = height;
        state->pixels = calloc((size_t)width * (size_t)height, 4);
        state->window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, width, height)
                                                    styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                                                               NSWindowStyleMaskResizable)
                                                      backing:NSBackingStoreBuffered defer:NO];
        state->view = [[DMView alloc] initWithFrame:NSMakeRect(0, 0, width, height)];
        state->delegate = [[DMDelegate alloc] init];
        state->view.state = state;
        state->delegate.state = state;
        [state->window setDelegate:state->delegate];
        [state->window setContentView:state->view];
        [state->window setTitle:title == NULL ? @"DaoMaiUI" : [NSString stringWithUTF8String:title]];
        [state->window makeKeyAndOrderFront:nil];
        [application activateIgnoringOtherApps:YES];
        if (state->pixels == NULL) {
            [state->window close];
            free(state);
            return 0;
        }
        return (uint64_t)(uintptr_t)state;
    }
}

void dm_macos_close(uint64_t handle) {
    dm_macos_window *state = from_handle(handle);
    if (state == NULL) return;
    [state->window close];
    free(state->pixels);
    free(state);
}

int32_t dm_macos_poll(uint64_t handle, int32_t timeout_ms, int32_t *events, int32_t capacity) {
    dm_macos_window *state = from_handle(handle);
    if (state == NULL || events == NULL || capacity <= 0) return -1;
    if (state->should_close) return record_event(events, capacity, 0, DM_MAC_CLOSE, 0, 0, 0, 0);
    NSApplication *application = [NSApplication sharedApplication];
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:(timeout_ms < 0 ? 0.05 : timeout_ms / 1000.0)];
    NSEvent *event = [application nextEventMatchingMask:NSEventMaskAny untilDate:until
                                                inMode:NSDefaultRunLoopMode dequeue:YES];
    int32_t count = 0;
    if (event == nil) return 0;
    if ([event window] == state->window) {
        NSEventType type = [event type];
        int32_t x = 0, y = 0;
        if (type == NSEventTypeMouseMoved || type == NSEventTypeLeftMouseDragged ||
            type == NSEventTypeRightMouseDragged || type == NSEventTypeOtherMouseDragged) {
            point_for_event(state, event, &x, &y);
            count = record_event(events, capacity, count, DM_MAC_POINTER_MOVE, x, y, 0, 0);
        } else if (type == NSEventTypeLeftMouseDown || type == NSEventTypeRightMouseDown || type == NSEventTypeOtherMouseDown ||
                   type == NSEventTypeLeftMouseUp || type == NSEventTypeRightMouseUp || type == NSEventTypeOtherMouseUp) {
            point_for_event(state, event, &x, &y);
            int32_t button = type == NSEventTypeLeftMouseDown || type == NSEventTypeLeftMouseUp ? 0 :
                             (type == NSEventTypeRightMouseDown || type == NSEventTypeRightMouseUp ? 1 : 2);
            BOOL down = type == NSEventTypeLeftMouseDown || type == NSEventTypeRightMouseDown || type == NSEventTypeOtherMouseDown;
            count = record_event(events, capacity, count, down ? DM_MAC_BUTTON_DOWN : DM_MAC_BUTTON_UP, button, x, y, 0);
        } else if (type == NSEventTypeScrollWheel) {
            count = record_event(events, capacity, count, DM_MAC_WHEEL, (int32_t)[event scrollingDeltaX], (int32_t)[event scrollingDeltaY], 0, 0);
        } else if (type == NSEventTypeKeyDown || type == NSEventTypeKeyUp) {
            count = record_event(events, capacity, count, type == NSEventTypeKeyDown ? DM_MAC_KEY_DOWN : DM_MAC_KEY_UP,
                                 (int32_t)[event keyCode], (int32_t)[event modifierFlags], 0, 0);
            NSString *characters = [event charactersIgnoringModifiers];
            if (type == NSEventTypeKeyDown && [characters length] > 0) {
                unichar character = [characters characterAtIndex:0];
                if (character >= 32 && character <= 126)
                    count = record_event(events, capacity, count, DM_MAC_TEXT, (int32_t)character, 0, 0, 0);
            }
        } else if (type == NSEventTypeAppKitDefined) {
            count = record_event(events, capacity, count, DM_MAC_FOCUS, 1, 0, 0, 0);
        }
    }
    [application sendEvent:event];
    [application updateWindows];
    return count;
}

int32_t dm_macos_present(uint64_t handle, const uint32_t *pixels, int32_t width, int32_t height) {
    dm_macos_window *state = from_handle(handle);
    if (state == NULL || pixels == NULL || width != state->width || height != state->height) return -1;
    memcpy(state->pixels, pixels, (size_t)width * (size_t)height * 4);
    [state->view setNeedsDisplay:YES];
    [state->view displayIfNeeded];
    return 0;
}

int32_t dm_macos_present64(uint64_t handle, const int64_t *pixels, int32_t width, int32_t height) {
    dm_macos_window *state = from_handle(handle);
    if (state == NULL || pixels == NULL || width != state->width || height != state->height) return -1;
    size_t count = (size_t)width * (size_t)height;
    for (size_t i = 0; i < count; i++) state->pixels[i] = (uint32_t)pixels[i];
    [state->view setNeedsDisplay:YES];
    [state->view displayIfNeeded];
    return 0;
}

int32_t dm_macos_set_title(uint64_t handle, const char *title) {
    dm_macos_window *state = from_handle(handle);
    if (state == NULL || title == NULL) return -1;
    [state->window setTitle:[NSString stringWithUTF8String:title]];
    return 0;
}

int32_t dm_macos_width(uint64_t handle) {
    dm_macos_window *state = from_handle(handle);
    return state == NULL ? 0 : state->width;
}

int32_t dm_macos_height(uint64_t handle) {
    dm_macos_window *state = from_handle(handle);
    return state == NULL ? 0 : state->height;
}
