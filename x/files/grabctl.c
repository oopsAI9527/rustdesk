// makes every X connection of the process immune to other clients' server grabs, which is what XTestGrabControl is for
#define _GNU_SOURCE
#include <dlfcn.h>
#include <X11/Xlib.h>
#include <X11/extensions/XTest.h>
Display *XOpenDisplay(const char *n) { static Display *(*f)(const char *); if (!f) f = dlsym(RTLD_NEXT, "XOpenDisplay"); Display *d = f(n); int a, b, c, e; if (d && XTestQueryExtension(d, &a, &b, &c, &e)) XTestGrabControl(d, True); return d; }
