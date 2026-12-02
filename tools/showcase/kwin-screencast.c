// Asks KWin for a PipeWire stream of the first output and prints its node id.
// Keeps the stream open until SIGTERM/SIGINT. Used to record the hidden demo session.
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <wayland-client.h>
#include "zkde-screencast-unstable-v1-client-protocol.h"

static struct zkde_screencast_unstable_v1 *screencast;
static struct wl_output *output;
static volatile sig_atomic_t stop;

static void global(void *d, struct wl_registry *r, uint32_t name, const char *iface, uint32_t ver) {
    if (!strcmp(iface, zkde_screencast_unstable_v1_interface.name))
        screencast = wl_registry_bind(r, name, &zkde_screencast_unstable_v1_interface, ver < 5 ? ver : 5);
    else if (!strcmp(iface, wl_output_interface.name) && !output)
        output = wl_registry_bind(r, name, &wl_output_interface, 1);
}
static void global_remove(void *d, struct wl_registry *r, uint32_t name) {}
static const struct wl_registry_listener reg = { global, global_remove };

static void s_closed(void *d, struct zkde_screencast_stream_unstable_v1 *s) { fprintf(stderr, "closed\n"); stop = 1; }
static void s_created(void *d, struct zkde_screencast_stream_unstable_v1 *s, uint32_t node) { printf("%u\n", node); fflush(stdout); }
static void s_failed(void *d, struct zkde_screencast_stream_unstable_v1 *s, const char *e) { fprintf(stderr, "failed: %s\n", e); stop = 1; }
static void s_serial(void *d, struct zkde_screencast_stream_unstable_v1 *s, uint32_t hi, uint32_t lo) {}
static const struct zkde_screencast_stream_unstable_v1_listener sl = { s_closed, s_created, s_failed, s_serial };

static void on_sig(int s) { stop = 1; }

int main(int argc, char **argv) {
    unsigned pointer = argc > 1 ? (unsigned)atoi(argv[1]) : 1;
    struct wl_display *dpy = wl_display_connect(NULL);
    if (!dpy) { fprintf(stderr, "no wayland display\n"); return 1; }
    struct wl_registry *r = wl_display_get_registry(dpy);
    wl_registry_add_listener(r, &reg, NULL);
    wl_display_roundtrip(dpy);
    if (!screencast || !output) { fprintf(stderr, "screencast protocol or output missing\n"); return 1; }
    struct zkde_screencast_stream_unstable_v1 *st = zkde_screencast_unstable_v1_stream_output(screencast, output, pointer);
    zkde_screencast_stream_unstable_v1_add_listener(st, &sl, NULL);
    signal(SIGTERM, on_sig);
    signal(SIGINT, on_sig);
    while (!stop && wl_display_dispatch(dpy) != -1) {}
    zkde_screencast_stream_unstable_v1_close(st);
    wl_display_flush(dpy);
    wl_display_disconnect(dpy);
    return 0;
}
