#include "fourideas/native/NativeApp.hpp"

#include <X11/Xlib.h>

#include <cstring>
#include <string>

namespace fourideas::native {

int run_native_app(int argc, char** argv, const NativeAppConfig& config) {
    Display* display = XOpenDisplay(nullptr);
    if (!display) {
        return 1;
    }

    int screen = DefaultScreen(display);
    Window window = XCreateSimpleWindow(
        display,
        RootWindow(display, screen),
        80,
        80,
        static_cast<unsigned int>(config.width),
        static_cast<unsigned int>(config.height),
        1,
        BlackPixel(display, screen),
        WhitePixel(display, screen)
    );

    XStoreName(display, window, config.title.c_str());
    XSelectInput(display, window, ExposureMask | KeyPressMask | StructureNotifyMask);
    XMapWindow(display, window);

    const char* message =
        "fourIDEas native X11 shell - reusable windowing layer active. Full IDE surface starts on macOS.";

    bool running = true;
    while (running) {
        XEvent event;
        XNextEvent(display, &event);

        if (event.type == Expose) {
            XDrawString(display, window, DefaultGC(display, screen), 30, 50, message, static_cast<int>(std::strlen(message)));
        } else if (event.type == KeyPress || event.type == DestroyNotify) {
            running = false;
        }
    }

    XDestroyWindow(display, window);
    XCloseDisplay(display);
    return 0;
}

}  // namespace fourideas::native
